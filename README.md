<p align="center">
  <img src="docs/brand/banner.jpg" width="100%" alt="rattle-framework-axum: Routes, handlers, and a server. Every route checks its caller. The picture is of Emberheart, a dark rattlesnake by a campfire.">
</p>

<h1 align="center">rattle-framework-axum</h1>

<p align="center">
  <b>A web server for <a href="https://github.com/anthropics/rattle">Rattle</a>, where the compiler finds mistakes in your routes.</b>
</p>

<p align="center">
  <a href="https://github.com/jtrefry/rattle-framework-axum/actions/workflows/test.yml"><img src="https://github.com/jtrefry/rattle-framework-axum/actions/workflows/test.yml/badge.svg?branch=main" alt="Tests"></a>
  <img src="https://img.shields.io/badge/never_panics-proved-12a071" alt="Never panics: proved">
  <img src="https://img.shields.io/badge/status-research_preview-orange" alt="Status: research preview">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="#the-design">The design</a> · <a href="#an-example">Example</a> · <a href="#what-is-included">What is included</a> · <a href="#add-it-to-your-app">Add it to your app</a> · <a href="https://github.com/jtrefry/rattle-framework">All libraries</a>
</p>

## The design

You write one function for each route, and one table that lists all the routes. The arguments of a function say what it needs: a value from the path, JSON from the body, or the person who is calling. The server reads those from the request, checks them, and then calls your function.

The names follow Rust's popular [`axum`](https://docs.rs/axum) library, so they look familiar to many people and AI agents. The main difference is the table of routes, which the compiler checks here.

**Building an app?** Start with a framework: [rattle-framework-web](https://github.com/jtrefry/rattle-framework-web) for websites, or [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api) for JSON APIs. This library is one of the parts they are built from, and you can also use it on its own.

## Why it is built this way

Web servers have a few kinds of mistakes that are easy to make and hard to see in a review: a route that never checks who is calling, a route that can never run, and a request that crashes the server. Here all three stop the build, so they cannot reach your users.

The library has two parts, `axum` and `axum-core`. Apps use `axum`, which includes the server. Add-ons such as [rattle-framework-session](https://github.com/jtrefry/rattle-framework-session) use only `axum-core`, so you can add them and test them without a server.

## An example

This app has a health check that anyone can call, and a route that changes a task for the person who is signed in. The code that stores the tasks is left out.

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

Two things to know when you write your own:

- Each request gets a copy of the app's state, so `App` must implement `Clone`. Put anything large or shared in an `Arc`.
- `SignedIn` is from [rattle-framework-session](https://github.com/jtrefry/rattle-framework-session). For an API with keys, use `ApiKey` from [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api).

## What is included

### What a handler can take

A handler can have up to six arguments. The server fills them in, in order. If one of them fails, the caller gets an error and your function does not run.

| Argument | What it is |
|---|---|
| `State<App>` | Your app's state |
| `Path<T>` | The values in the path, such as `{id}`: a string, a number, or up to three of them. If a value does not fit, the answer is `404` |
| `Query<T>`, `Form<T>` | The query or a submitted form, as a struct that derives `FromForm`. If a field is wrong, the answer is `422` and names the field |
| `Json<T>` | A JSON body, as a type that derives `FromJson` and `Schema`. The answer is `415` if the request is not marked as JSON, `400` if it is not valid JSON, and `422` with the position, such as `$.done: expected a bool`, if it does not match the type |
| `Cookies`, `HeaderMap`, `Method`, `Uri` | Those parts of the request |
| `Stream` | A way to send the response in parts |

### What a handler can return

Text, `Json<T>`, a status, `(status, reply)`, a `Response`, or a `Result` with an `HttpError`, such as `HttpError::conflict("a title is needed")`. To add headers or cookies, use `with(reply).header(name, value).cookie(cookie)`.

### What the server does for you

- **Blocks requests from other websites** that try to change something. They get `403`.
- **Limits** the size of requests, the time to send one, and the number of connections. You can change the limits with `ServeConfig`.
- **Sends errors as JSON,** such as `{"error":"not found"}`.
- **Gives each request an ID,** in the log and in the `x-request-id` header.
- **Shuts down cleanly.** On `SIGINT` or `SIGTERM` it finishes the requests that are running. If your program has threads of its own, call `Stop::on_signals` first in `main`, and then `run_until`.

## Mistakes that stop the build

| Mistake | What the error mentions |
|---|---|
| A route does not check who is calling. Make a `Caller`, such as `SignedIn`, the first argument, or mark the route `public` | `StartsWithCaller` |
| A route can never run, because an earlier one matches all its requests | `an_earlier_route_takes_its_requests` |
| A handler expects more values than the path has, such as two for `/notes/{id}` | `the_path_captures_too_little_for_its_handler` |
| Code could panic, for example because an index may be out of range | The line that could panic |

For the last one, your app needs `#![never_panics]` at the top, and a copy of `proofs/Lib.antt` from this repo. The folder `refused/` has a small app for each mistake, and `refused/check.sh` checks that none of them builds.

## Use these instead of the standard library

An app that is proven never to panic cannot use the parts of Rattle's standard library that may panic. Use these instead:

| Instead of | Use |
|---|---|
| `Mutex` | `axum::Mutex`. Its `lock()` cannot fail |
| `Condvar`, `mpsc::channel` | `axum::Watched` |
| `thread::spawn` | `axum::spawn` |
| `env::args` | `axum::argument(1)` |
| `println!`, `eprintln!` | `axum::print`, `axum::log` |
| `Instant`, `SystemTime::now` | `axum::Moment`, `axum::unix_time` |
| `thread::sleep` | `axum::pause` |
| `HashMap`, `BTreeMap` | `axum::Dict` |
| Reading `/dev/urandom` | `axum::random_bytes::<32>()` |

## Run a check before every request

Put functions in a list in front of your routes. They run in order, and the first one that returns a response ends the request.

```rust
routes! { App, [axum::refuse_cross_site, refuse_banned] {
    GET "/notes/{id}" => note,
} }

fn refuse_banned(app: &App, call: &mut Call) -> Option<Response> {
    let name = call.headers().get("x-name")?;
    app.is_banned(name).then(|| HttpError::unavailable("come back later").into())
}
```

**Keep `refuse_cross_site` in your list.** It is what blocks other websites, and it runs on its own only if you do not give a list.

A check can also call:

- `call.peer()` to get the address of the connection. If you have a proxy, this is the proxy's address
- `call.always(name, value)` to add a header to every response
- `call.hide_routes()` to answer `401` for every path that is not public, so that a stranger cannot find out which routes exist

## Send a response in parts

Use `Stream` for a large response, so that you do not have to build all of it in memory first.

```rust
fn report(State(app): State<App>, stream: Stream) -> Result<Answered, HttpError> {
    let mut parts = stream.start(Response::new(StatusCode::OK, Vec::new()))?;
    for row in app.rows() {
        parts.send(row.as_bytes())?;
    }
    parts.finish()
}
```

If the handler stops in the middle, the connection closes and the browser can tell that the response is incomplete.

## Call another API

`Remote::new(url, key)` calls another JSON API. For example, `api.get::<Note>("/notes/7")?` returns a `Note`, or an `HttpError` that your handler can return as it is. It works only with `http://` addresses, so use it for a server on the same machine or on a private network.

## Test your app

`axum::call(&app, &request)` runs a request through your app and returns the response. It does not need a network.

## Write an add-on or a framework

- **An add-on** should depend on `@rattle_framework_axum//core:axum_core`, not on `axum`. It has the same names, without the server.
- **Your own kind of caller** is a type that implements `Caller` and `FromRequest`.
- **An argument that reads a long body in parts** should call `Call::take_body`. A body that is longer than the server's limit is normally refused with `413`, but one that is read this way can have any length. Set a limit of your own.
- **An argument type that contains a `Path`** should set `CAPTURES` to the same number as that `Path`. The compiler needs it to check the routes.
- **A framework** can wrap `routes!` in its own macro, to add its checks in front. [rattle-framework-web](https://github.com/jtrefry/rattle-framework-web) and [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api) both do.
- `axum::api::<App>()` returns the list of routes with their types. [rattle-framework-typescript](https://github.com/jtrefry/rattle-framework-typescript) uses it to write a client.

## Add it to your app

If you created your app with [rattle-framework](https://github.com/jtrefry/rattle-framework/blob/main/docs/start.md), run this in the app's folder:

```sh
python3 libs/rattle-framework/scripts/app.py add axum
```

It also adds any other libraries that this one needs.

If you set up your app by hand, add this to `MODULE.bazel`, and add `@rattle_framework_axum//:axum` to the `deps` in `BUILD.bazel`:

```
bazel_dep(name = "rattle_framework_axum")
local_path_override(
    module_name = "rattle_framework_axum",
    path = "../rattle-framework-axum",
)
```

Rattle does not have a package registry yet, so your app has to list the folder of every library it uses. Add entries for `rattle-framework-base`, `rattle-framework-http` and `rattle-framework-json` in the same way.

## See it in a real game

[![A hiker on a forest path at a coiled golden rattlesnake, with a red ring that shows how far it can bite.](https://raw.githubusercontent.com/jtrefry/rattle-trail/main/docs/images/trail.jpg)](https://rattletrail.com)

**[Play Rattle Trail now](https://rattletrail.com)**, free in your browser. It is a multiplayer 3D game, and the showcase for the whole family. Its pages, its records API, and its live world all run on this library. The [game's code](https://github.com/jtrefry/rattle-trail) is open too.

## Before you use it in production

- **Rattle is a research preview.** Anthropic says that it has not been security audited and should not be used in production. The same is true of this library.
- **Know what the proof covers.** The compiler proves that this library is memory safe and can never panic. It does not prove that the library does the right thing. We use tests for that. [Rattle's threat model](https://github.com/anthropics/rattle/blob/main/rattle/docs/THREAT_MODEL.md) explains what the proofs assume.
- **Running out of memory** still stops the program.
- **There is no TLS.** Put a proxy such as Caddy in front of your server to get HTTPS.

## More

This is one of the small libraries that make up [rattle-framework](https://github.com/jtrefry/rattle-framework). Its documentation explains [the goals](https://github.com/jtrefry/rattle-framework/blob/main/docs/goals.md), [how the libraries fit together](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md), and [every feature you can use today](https://github.com/jtrefry/rattle-framework/blob/main/docs/features.md).

To work on this library, start with [AGENTS.md](AGENTS.md). Run the tests with `bazel test //...` and `refused/check.sh` on x86-64 Linux.

The snake at the top is Emberheart, one of the rare ones to be found in [Rattle Trail](https://github.com/jtrefry/rattle-trail).

MIT License. See [LICENSE](LICENSE). An independent project, not affiliated with Anthropic.
