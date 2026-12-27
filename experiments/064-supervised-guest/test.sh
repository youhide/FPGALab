#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/supervisor.cpp ../062-owner-ipc/cpp/owner.cpp tests/supervisor_tb.cpp -o "$tmp/supervisor"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 tests/stuck_guest.cpp -o "$tmp/stuck"
timeout --kill-after=2s 10s "$tmp/supervisor" "$tmp/stuck"
