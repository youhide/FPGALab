#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${CC:-cc}" -std=c99 -Wall -Wextra -Werror -pedantic -O2 c/launcher.c -o "$tmp/launcher"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/supervisor.cpp ../062-owner-ipc/cpp/owner.cpp tests/supervisor_tb.cpp -o "$tmp/supervisor"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 tests/stuck_guest.cpp -o "$tmp/stuck"
timeout --kill-after=2s 10s "$tmp/supervisor" "$tmp/stuck" "$tmp/launcher"
if "$tmp/launcher" relative 3;then echo "relative guest accepted" >&2;exit 1;fi
if "$tmp/launcher" "$tmp/stuck" 3;then echo "invalid inherited socket accepted" >&2;exit 1;fi
echo "PASS: launcher rejects relative program and absent/non-socket descriptor"
