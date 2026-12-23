# rattle-axum

Axum-shaped HTTP routing and `serve` for [Rattle](https://github.com/anthropics/rattle).

This library is part of [Rattle Tiny API](https://github.com/jtrefry/rattle-tiny-api). Goals, architecture, and coding patterns live in that repository:

- [Architecture](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/README.md)
- [Coding patterns](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/patterns.md)
- [Library plan](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/plans/libraries.md)

The public names follow the Rust [`axum`](https://docs.rs/axum) crate.

## Public API

This slice covers:

- `Router`, with `from_state`, `get`, `post`, `put`, and `delete`, then `doc` and `public` for the route just added
- `Router::closed`, `require_key`, and `check`, so a route that forgets to check its caller stops the server from starting
- `Router::openapi`, an OpenAPI 3.1 document made from the handlers' types, and `Router::operations` to make other things from them
- Handlers as functions of up to six extractors, in any order, that return a type that becomes a response
- Extractors `State`, `Path<String>`, `Path<Params>`, `Query`, `Json<T>`, `HeaderMap`, `Method`, and `Uri`, through the `FromRequest` trait
- `IntoResponse` for text, `Json<T>` of any `ToJson` type, status codes, `(StatusCode, R)`, `Result<T, E>`, and `Response`, including streamed responses
- `HttpError`, the error a handler returns: `HttpError::not_found("no such task")` answers `404` with `{"error":"no such task"}`
- `.messages::<Takes, Sends>()`, to describe what a WebSocket route takes and sends
- `with`, to set a cookie or a header on a typed reply
- `run`, which checks the router, listens, and stops cleanly on `SIGINT` or `SIGTERM`. A program with threads of its own calls `Stop::on_signals` first in `main`, then `run_until`
- `serve`, `serve_with`, `serve_until`, and `serve_until_with`. `serve_until` returns after `stop` is set.
- `ServeConfig` for header and body caps, a connection timeout, and a WebSocket idle limit
- `ws::WebSocketUpgrade`, `ws::WebSocket`, `ws::WebSocketSender`, `ws::Message`, `ws::CloseFrame`, and `ws::RateLimit` for WebSockets
- Request IDs on `x-request-id`, plus a request log line on stderr
- `Router::require_bearer` for Bearer checks on a path prefix. Missing or unknown keys get `401`. An empty key list rejects every request under that prefix. Keys are compared as SHA-256 digests in constant time, using [`rattle-crypto`](https://github.com/jtrefry/rattle-crypto), so timing reveals neither a key nor its length.

Build a `Router`, attach routes, share state with `State`, and start the server with `run`.

```rust
#[derive(FromJson, ToJson, Schema)]
struct Task {
    /// What to do.
    title: String,
    done: bool,
}

fn update(
    State(db): State<Db>,
    Path(id): Path<String>,
    Json(task): Json<Task>,
) -> Result<Json<Task>, HttpError> {
    db.save(&id, task).map(Json).ok_or_else(|| HttpError::not_found("no such task"))
}

let router = Router::from_state(db)
    .get("/health", health).public()
    .put("/tasks/{id}", update).doc("Change a task")
    .require_key(keys)
    .closed();
axum::run(address, router, ServeConfig::new())
```

Every JSON type derives `Schema`, so the types are the documentation: nothing lists the routes a second time. In a `closed` router each route must need a key, take an extractor that signs the caller in, or say `.public()`. Write an extractor for signed-in callers by implementing `FromRequest`, and set `operation.guarded = true` in its `describe`.

Extractors run in argument order, and the first one that fails answers the request. `Json<T>` needs `Content-Type: application/json` and answers `415` without it, which also keeps plain cross-site form posts out. It answers `400` for text that is not JSON, and `422` for JSON that does not fit `T`, with the failing path in the error, such as `{"error":"$.done: expected a bool"}`. Implement `FromRequest` to add an extractor.

A handler that returns `Response::streaming` sends its body as it is produced: chunked to HTTP/1.1 clients, and raw then closed to HTTP/1.0 clients. If the stream fails, the connection closes with the body unfinished. This crate re-exports `http` and `json`. Edge errors such as invalid JSON, oversized requests, timeouts, `404`, and `405` use the JSON error body. `serve` reuses a valid caller `x-request-id` or mints one, writes that header on the response, and logs method, path, status, and duration.

## WebSockets

Take a `WebSocketUpgrade` in a handler and answer with `on_upgrade`. The callback runs on the connection's thread and owns the socket until it returns.

```rust
use axum::ws::{Message, WebSocketUpgrade};

fn live(ws: WebSocketUpgrade) -> Response {
    ws.on_upgrade(|mut socket| {
        let pusher = socket.sender();
        // Hand `pusher` to a game loop or another thread to push updates.
        while let Some(Ok(message)) = socket.recv() {
            if let Message::Text(text) = message {
                let _ = socket.send(Message::Text(format!("echo {text}")));
            }
        }
    })
}

let router = Router::new().get("/live", live);
```

- The extractor needs `GET` over HTTP/1.1 with `Connection: Upgrade`, `Upgrade: websocket`, `Sec-WebSocket-Version: 13`, and a valid key. A plain request gets `426`.
- Browsers do not apply CORS to WebSockets, so a page on another site could open one with your cookies. A browser `Origin` that does not match `Host`, or a cross-site `Sec-Fetch-Site`, gets `403`. Clients that send no `Origin` are not browser pages and may connect.
- `recv` joins fragments, answers pings, and finishes the close handshake. A message over the cap (64 KiB by default, set with `max_message_size`) closes with `1009`, bad UTF-8 with `1007`, and a protocol error with `1002`. Each returns the error once, and then `recv` returns `None`.
- A peer may send 50 frames a second on average, with bursts of 100, pings included. Over that, the socket closes with `1008`. Change it with `rate_limit(RateLimit { per_second, burst })`.
- `WebSocketSender` is `Clone` and writes whole frames under a lock, so many threads can push to one socket. `close` starts the close handshake, and `shutdown` drops the connection at once.
- A socket that sends nothing for `ServeConfig::websocket_idle` (60 seconds by default) gets `Error::Timeout` from `recv`, so clients should send a heartbeat more often than that. Each open socket holds a thread and counts toward `max_connections`. Stopping the server does not wait for open sockets.

## Clone

Develop on x86-64 Linux. Sibling clones under one parent folder are the local Bazel layout:

```
git clone https://github.com/anthropics/rattle.git
git clone https://github.com/jtrefry/rattle-http.git
git clone https://github.com/jtrefry/rattle-json.git
git clone https://github.com/jtrefry/rattle-crypto.git
git clone https://github.com/jtrefry/rattle-axum.git
git clone https://github.com/jtrefry/rattle-tiny-api.git
```

`MODULE.bazel` points `rattle` at `../rattle/rattle`, `rattle_http` at `../rattle-http`, `rattle_json` at `../rattle-json`, and `rattle_crypto` at `../rattle-crypto`.

## Build and test

```
bazel test //:axum_test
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

## License

MIT License. See [LICENSE](LICENSE).
