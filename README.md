<p align="center">
  <img src="docs/brand/banner.jpg" width="100%" alt="rattle-axum: Routes, WebSockets, and a server. Unguarded routes do not compile. The picture is of Emberheart, a dark rattlesnake by a campfire.">
</p>

<h1 align="center">rattle-axum</h1>

<p align="center">
  <b>Axum-style routes, extractors, and WebSockets for <a href="https://github.com/anthropics/rattle">Rattle</a>, where mistakes in the routes do not compile.</b>
</p>

<p align="center">
  <a href="https://github.com/jtrefry/rattle-axum/actions/workflows/test.yml"><img src="https://github.com/jtrefry/rattle-axum/actions/workflows/test.yml/badge.svg?branch=main" alt="Tests"></a>
  <img src="https://img.shields.io/badge/never_panics-proved-12a071" alt="Never panics: proved">
  <img src="https://img.shields.io/badge/status-research_preview-orange" alt="Status: research preview">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

An HTTP server library for people and AI agents who want the compiler to catch what a review might miss. A route that nobody guards, a route that can never run, and a handler that could panic each [stop the build](#what-the-build-refuses).

**Building something?** Start one level up, where more is done for you: [rattle-web](https://github.com/jtrefry/rattle-web) for websites and web apps, or [rattle-tiny-api](https://github.com/jtrefry/rattle-tiny-api) for JSON APIs. Use this library directly for a server or a framework of your own.

The names follow the Rust [`axum`](https://docs.rs/axum) crate where the two do the same thing. Routes differ: they are one table that the compiler checks. This is an independent project, not affiliated with Anthropic, or with the makers of `axum`. Rattle is a research preview that Anthropic says not to use in production, and that goes for this library too.

## An app

```rust
#![dialect(Rust)]
#![never_panics]

/// The app's state.
struct App {
    tasks: Tasks,
}

#[derive(FromJson, ToJson, Schema)]
struct Task {
    /// What to do.
    title: String,
    done: bool,
}

fn health() -> &'static str {
    "ok"
}

fn update(
    SignedIn(me): SignedIn,
    Path(id): Path<String>,
    State(app): State<App>,
    Json(task): Json<Task>,
) -> Result<Json<Task>, HttpError> {
    app.tasks.save(&me, &id, task).map(Json).ok_or_else(|| HttpError::not_found("no such task"))
}

routes! { App {
    /// Whether the process answers
    GET "/health" public => health,
    /// Change a task
    PUT "/tasks/{id}" => update,
} }

fn main() -> ExitCode {
    axum::exit(axum::run(App::new(), address, ServeConfig::new()))
}
```

`State<App>` needs `App: Clone`, so keep shared data in an `Arc`.

## What the build refuses

- **A route that nobody guards.** Unless a route says `public`, its handler's first argument must be a `Caller`, an extractor that signs the caller in. `SignedIn` from [`rattle-web`](https://github.com/jtrefry/rattle-web) is one. To write your own, implement `FromRequest` and `Caller`. The error says that the arguments don't implement `StartsWithCaller`.
- **A route that can never run**, since an earlier one takes all its requests. The error names `an_earlier_route_takes_its_requests`.
- **A handler that takes more from the path than the route captures**, such as a `Path` of two values on `/notes/{id}`. The error names `the_path_captures_too_little_for_its_handler`.
- **A handler that could crash the server.** `#![never_panics]` at the top of the app covers every function in it, and this library is proved the same way. An index that may be out of range, a sum that may overflow, or an `unwrap` stops the build at its line. Write `get`, `saturating_add`, or `?`. Copy `proofs/Lib.antt` from this repo into the app, which lets the compiler prove ordinary code by itself.

`refused/` has a small app for each, and `refused/check.sh` checks that the build refuses them.

## What needs no code

- A request that can change something, from a page on another site, gets `403`. A WebSocket from another site does too.
- Every error is JSON: `{"error":"not found"}`.
- Header and body sizes, the time to send a request, and the number of connections are capped. `ServeConfig` changes the caps.
- Each request has an ID, in the `x-request-id` header and in the log.
- `run` stops cleanly on `SIGINT` or `SIGTERM`: it finishes the requests it has. A program with threads of its own calls `Stop::on_signals` first in `main`, then `run_until`.
- `axum::api::<App>()` lists the routes and their types, and `axum::openapi(&api, title, version)` makes an OpenAPI 3.1 document of them. Nothing lists the routes a second time.

## Handlers

A handler is a function of up to six extractors. They run in order, and the first that fails answers.

| Take | To get |
|---|---|
| `State<App>` | A clone of the app's state |
| `Path<T>` | What the path's `{names}` hold: a string, a number, or a tuple of up to three. Values arrive decoded. One that does not fit, or that hides a `/` or `..`, gets `404`. |
| `Query<T>`, `Form<T>` | A struct that derives `FromForm`, with fields that are text, numbers, `bool`, `Option`, or `Vec<String>`. `422` names a field that is missing or does not fit |
| `Json<T>` | A type that derives `FromJson` and `Schema`. `415` without `Content-Type: application/json`, `400` for text that is not JSON, `422` with the failing path, such as `$.done: expected a bool` |
| `Cookies`, `HeaderMap`, `Method`, `Uri` | Those parts of the request |
| `Stream` | A body sent in parts |
| `WebSocketUpgrade<Takes, Sends>` | A WebSocket |

It returns text, `Json<T>`, a status, `(status, reply)`, a `Response`, or a `Result` of one with an `HttpError`, such as `HttpError::conflict("a title is needed")`. `with(reply).header(name, value).cookie(cookie)` adds to a reply.

### Bodies in parts

```rust
fn report(State(app): State<App>, stream: Stream) -> Result<Answered, HttpError> {
    let mut parts = stream.start(Response::new(StatusCode::OK, Vec::new()))?;
    for row in app.rows() {
        parts.send(row.as_bytes())?;
    }
    parts.finish()
}
```

The connection closes after. If the handler stops early, the body is left unfinished, so the caller cannot mistake it for a whole one.

### WebSockets

```rust
fn live(SignedIn(me): SignedIn, State(app): State<App>, upgrade: WebSocketUpgrade<Move, View>) -> Result<Answered, HttpError> {
    if !app.has_room() {
        return Err(HttpError::unavailable("the game is full"));
    }
    let mut socket = upgrade.accept()?;
    app.join(&me, socket.sender());
    while let Some(wanted) = socket.receive() {
        app.play(&me, wanted);
    }
    Ok(Answered)
}
```

- The handler may refuse until it calls `accept`. A plain request gets `426`.
- `socket.sender()` can be cloned and used from any thread.
- `receive` and `send_json` use the types that the route is documented with. `recv` and `send` use text and bytes.
- A message over 64 KiB closes the socket. `max_message_size` changes that.
- A peer may send 50 frames a second on average, with bursts of 100. `rate_limit` changes that.
- `upgrade.compress()` before `accept` compresses messages, for every browser and any client that offers `permessage-deflate`. Each message is compressed with help from the ones before it, so live updates that repeat most of the last one shrink to a few percent. It is off until you ask, because sizes can leak: leave it off when one socket carries a secret along with text that a stranger chose. It takes about 450 KB for each socket.
- A socket that sends nothing for `ServeConfig::websocket_idle` (60 seconds by default) is closed, so clients should send a heartbeat more often than that.
- Each open socket holds a thread and counts toward `max_connections`. Stopping the server does not wait for open sockets.

## Call another API

`Remote::new(url, key)` is a client for another JSON API. `api.get::<Note>("/notes/7")?` gives a checked value, or an `HttpError` that is ready to return: a refusal keeps its own words, and an API that is down is a `503`. It speaks plain HTTP, so call only this machine or a private network.

## In place of the standard library

These standard items may panic, so an app with `#![never_panics]` cannot use them:

| Instead of | Use |
|---|---|
| `Mutex` | `axum::Mutex`, whose `lock()` returns the guard itself |
| `Condvar`, `mpsc::channel` | `axum::Watched` |
| `thread::spawn` | `axum::spawn` |
| `env::args` | `axum::argument(1)` |
| `println!`, `eprintln!` | `axum::print`, `axum::log` |
| `Instant`, `SystemTime::now` | `axum::Moment`, `axum::unix_time` |
| `thread::sleep` | `axum::pause` |
| `HashMap`, `BTreeMap` | `axum::Dict` |
| Reading `/dev/urandom` | `axum::random_bytes::<32>()` |

## Checks before every call

```rust
routes! { App, [axum::refuse_cross_site, refuse_banned] {
    GET "/notes/{id}" => note,
} }

fn refuse_banned(app: &App, call: &mut Call) -> Option<Response> {
    let name = call.headers().get("x-name")?;
    app.is_banned(name).then(|| HttpError::unavailable("come back later").into())
}
```

The checks run in order, and the first refusal is the answer. A check can also call `call.lock()` to let only public routes answer, `call.hide_routes()` to give strangers `401` for a route that does not exist, or `call.always(name, value)` to add a header to every response. `call.peer()` is the address of whoever opened the connection, which is your proxy if you have one. Without a list, `refuse_cross_site` runs alone. Keep it in a list of your own, or another site's page can change things for a visitor who is signed in with a cookie.

## Tests

`axum::call(&app, &request)` answers a request without a network.

## For a library that adds something

Build it on `axum-core`, in `core/`, and not on `axum`. It has the extractors, `Caller`, `Call`, responses, and the list of routes, and nothing about running a server, so an add-on brings none of that along. Depend on `@rattle_axum//core:axum_core`. An app needs only `axum`, which has the same names.

An extractor that holds a `Path` sets `CAPTURES` to that one's number, so the build can still check the route.

## For a framework

`service!` is `routes!` with a choice of who may call a route that is not public (`signed_in`, or `keyed` for one key for the whole service). It takes the checks too. [`rattle-web`](https://github.com/jtrefry/rattle-web) and [`rattle-tiny-api`](https://github.com/jtrefry/rattle-tiny-api) are built on it. Keys are compared as SHA-256 digests in constant time with `token_allowed`.

## See it in a live game

[![A hiker on a forest path at a coiled golden rattlesnake, with a red ring that shows how far it can bite.](https://raw.githubusercontent.com/jtrefry/rattle-trail/main/docs/images/trail.jpg)](https://rattletrail.com)

**[Play Rattle Trail now](https://rattletrail.com)**, free in your browser. It is a multiplayer 3D game, and the showcase for the whole family. Its pages, its records API, and its live WebSocket world all run on this library. The [game's code](https://github.com/jtrefry/rattle-trail) is open too.

## Clone

Develop on x86-64 Linux. Sibling clones under one parent folder are the local Bazel layout:

```
git clone https://github.com/anthropics/rattle.git
git clone https://github.com/jtrefry/rattle-base.git
git clone https://github.com/jtrefry/rattle-http.git
git clone https://github.com/jtrefry/rattle-json.git
git clone https://github.com/jtrefry/rattle-crypto.git
git clone https://github.com/jtrefry/rattle-gzip.git
git clone https://github.com/jtrefry/rattle-axum.git
git clone https://github.com/jtrefry/rattle-tiny-api.git
```

`MODULE.bazel` points `rattle` at `../rattle/rattle`, `rattle_base` at `../rattle-base`, `rattle_http` at `../rattle-http`, `rattle_json` at `../rattle-json`, `rattle_crypto` at `../rattle-crypto`, and `rattle_gzip` at `../rattle-gzip`.

## Build and test

```
bazel test //...
refused/check.sh
```

A faster unproved build of the library:

```
bazel build //:axum_unproved
```

## Use from another Bazel module

```
bazel_dep(name = "rattle_axum")
local_path_override(
    module_name = "rattle_axum",
    path = "../rattle-axum",
)
```

Then depend on `@rattle_axum//:axum`.

## Publishing

Rattle has no official crate registry. Publish this library by tagging a GitHub release, such as `v0.1.0`. Consumers depend on that git revision with Bazel. Local builds use the sibling clone.

## More

This library is one of many small ones, each with one job, so that an app carries only what it uses. [rattle-framework](https://github.com/jtrefry/rattle-framework) has the goals, [every library](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md) and how they fit together, and [what you can use today](https://github.com/jtrefry/rattle-framework/blob/main/docs/features.md). To work on this library, start with [AGENTS.md](AGENTS.md). The [architecture](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/README.md) and [coding patterns](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/patterns.md) are shared by the whole family.

## License

MIT License. See [LICENSE](LICENSE).
