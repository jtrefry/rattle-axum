# Agent notes

- **Before you change anything, read the [framework goals](https://github.com/jtrefry/rattle-framework/blob/main/docs/goals.md) and [how the libraries fit together](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md).** If a change works against them, stop and raise it. The [rules for every library](https://github.com/jtrefry/rattle-framework/blob/main/AGENTS.md) are there too.
- Develop on the Linux VM. Build and run there.
- Work on a branch. Commit and push only when asked.
- One change at a time. Leave a working server.
- Follow Axum names where the two do the same thing: handlers, extractors, `State`.
- Routes are one `routes!` table. A mistake in it should stop the build, not the server. Add an app to `refused/` for each kind.
- The library is proved never to panic, with no exceptions. Do not add a `panics_only_if` that a running server could reach, or a `proved = False` outside tests.
- `core/` is what add-ons are built on. Put nothing there about running a server, and nothing that only an app needs.
- Keep this library minimal. Leave names and layout ready to grow toward Axum.
- Use the Rust dialect and Bazel. Start each file with `SPDX-License-Identifier: MIT`. Put no copyright notice of our own on anything, and keep every notice of an outside project.
- Return `Result` from IO and handlers. Map errors to HTTP responses.
- Bound header and body reads.
- Write unit tests and integration tests. A change is done when `bazel test //...` and `refused/check.sh` pass.
- Point the README at [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api).
- Local Bazel builds use sibling clones under the parent folder. Publish with a git tag.
- A handler is a plain function of extractors that returns `Result<Json<T>, HttpError>`. Do not add wrappers or build JSON text by hand.
- Every new extractor or response type says what it takes or answers in `describe`.
