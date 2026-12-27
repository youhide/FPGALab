#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
cargo fmt --check; cargo build --locked --quiet
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/owner.cpp tests/owner_fixture.cpp -o "$tmp/owner"
timeout --kill-after=2s 15s "$tmp/owner" "$CARGO_TARGET_DIR/debug/owner-ipc"
