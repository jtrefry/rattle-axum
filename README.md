# rattle-axum

Axum-shaped HTTP routing and `serve` for [Rattle](https://github.com/anthropics/rattle).

This library is part of [Rattle Tiny API](https://github.com/jtrefry/rattle-tiny-api). Goals, architecture, and coding patterns live in that repository:

- [Architecture](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/README.md)
- [Coding patterns](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/architecture/patterns.md)
- [Library plan](https://github.com/jtrefry/rattle-tiny-api/blob/main/docs/plans/libraries.md)

The public names follow the Rust [`axum`](https://docs.rs/axum) crate.

## Public API

This slice covers:

- `Router`, with `get`, `post`, `put`, `delete`, `from_state`, and `with_state`
- Handlers as functions that return a type that becomes a response
- Extractors `Path`, `Query`, `Json`, and `State`
- Handler wrappers `WithPath`, `WithQuery`, `WithJson`, `WithState`, `WithStateJson`, `WithStatePath`, and `WithStatePathJson`
- `IntoResponse` for text, JSON, status codes, and `Response`
- `error_response` for a JSON body of the form `{"error":"..."}`
- `serve`, `serve_with`, `serve_until`, and `serve_until_with`. `serve_until` returns after `stop` is set.
- `ServeConfig` for header and body caps and a connection timeout
- Request IDs on `x-request-id`, plus a request log line on stderr
- `Router::require_bearer` for Bearer checks on a path prefix. Missing or unknown keys get `401`. An empty key list rejects every request under that prefix. Keys are compared as SHA-256 digests in constant time, using [`rattle-crypto`](https://github.com/jtrefry/rattle-crypto), so timing reveals neither a key nor its length.

Build a `Router`, attach routes, share state with `State`, and start the server with `serve`. This crate re-exports `http` and `json`. Edge errors such as invalid JSON, oversized requests, timeouts, `404`, and `405` use the JSON error body. `serve` reuses a valid caller `x-request-id` or mints one, writes that header on the response, and logs method, path, status, and duration.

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
