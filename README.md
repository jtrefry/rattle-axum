# rattle-axum

Axum-shaped HTTP routing and `serve` for [Rattle](https://github.com/anthropics/rattle).

This library is part of [Rattle Tiny API](https://github.com/jtrefry/rattle-tiny-api). That app is the guide for goals, architecture, and coding patterns.

The public names follow the Rust [`axum`](https://docs.rs/axum) crate. This slice covers `Router`, `get`/`post`/`put`/`delete`, handlers, `Path`, `Query`, `Json`, `State`, `IntoResponse`, and `serve`.

## Clone

Develop on x86-64 Linux. Sibling clones under one parent folder are the local Bazel layout:

```
git clone https://github.com/anthropics/rattle.git
git clone https://github.com/jtrefry/rattle-http.git
git clone https://github.com/jtrefry/rattle-json.git
git clone https://github.com/jtrefry/rattle-axum.git
git clone https://github.com/jtrefry/rattle-tiny-api.git
```

On the VM those folders live under `/home/j`. `MODULE.bazel` points `rattle` at `../rattle/rattle`, `rattle_http` at `../rattle-http`, and `rattle_json` at `../rattle-json`.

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
