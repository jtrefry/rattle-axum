# Agent notes

- Develop on the Linux VM. Build and run there.
- Work on a branch. Commit and push only when asked.
- One change at a time. Leave a working server.
- Follow Axum names and app patterns: `Router`, handlers, extractors, `State`, `serve`.
- Keep this library minimal. Leave names and layout ready to grow toward Axum.
- Use the Rust dialect, Bazel, and MIT headers: copyright 2026 James Trefry.
- Return `Result` from IO and handlers. Map errors to HTTP responses.
- Bound header and body reads. 
- Write unit tests and integration tests. A change is done when `bazel test` passes.
- Point the README at [rattle-tiny-api](https://github.com/jtrefry/rattle-tiny-api).
- Local Bazel builds use sibling clones under the parent folder. Publish with a git tag.
- A handler is a plain function of extractors that returns `Result<Json<T>, HttpError>`. Do not add wrappers or build JSON text by hand.
- Every new extractor or response type says what it takes or answers in `describe`.
