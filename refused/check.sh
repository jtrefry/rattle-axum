#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

# Checks that the build refuses each bad app here, and for the right reason.
# Run it from the repo: refused/check.sh [bazel options]
set -uo pipefail
cd "$(dirname "$0")/.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
failed=0

# expect APP TEXT: the build of APP fails and says TEXT.
expect() {
    local app="$1" text="$2"
    shift 2
    if bazel build "$@" "//refused:$app" >"$log" 2>&1; then
        echo "FAILED: $app built"
        failed=1
    elif ! grep -qF -- "$text" "$log"; then
        echo "FAILED: $app was refused for another reason:"
        grep -A4 '^error' "$log" || tail -20 "$log"
        failed=1
    else
        echo "ok: $app is refused"
    fi
}

if bazel build "$@" //refused:good >"$log" 2>&1; then
    echo "ok: good builds"
else
    echo "FAILED: good does not build"
    grep -A4 '^error' "$log" || tail -20 "$log"
    failed=1
fi
expect unchecked "doesn't implement \`StartsWithCaller\`" "$@"
expect shadowed "an_earlier_route_takes_its_requests" "$@"
expect short "the_path_captures_too_little_for_its_handler" "$@"
expect crash '`note` has goals' "$@"
exit "$failed"
