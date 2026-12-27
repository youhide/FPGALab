#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 cpp/bounded_word.cpp tests/bounded_tb.cpp -o "$tmp/bounded"
"$tmp/bounded"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer cpp/bounded_word.cpp tests/bounded_tb.cpp -o "$tmp/sanitized"
ASAN_OPTIONS=detect_leaks=0 "$tmp/sanitized"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 cpp/bounded_word.cpp ../062-owner-ipc/cpp/owner.cpp tests/ipc_fault.cpp -o "$tmp/ipc"
"$tmp/ipc"
