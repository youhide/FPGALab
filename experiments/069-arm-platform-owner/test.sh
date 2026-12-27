#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${CC:-cc}" -std=c99 -Wall -Wextra -Werror -pedantic -O2 ../068-portable-guest-launcher/c/launcher.c -o "$tmp/launcher"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/platform.cpp ../063-bounded-owner-word/cpp/bounded_word.cpp ../068-portable-guest-launcher/cpp/supervisor.cpp ../066-v3-private-owner/cpp/owner_v3.cpp tests/platform_tb.cpp -o "$tmp/platform"
timeout --kill-after=2s 10s "$tmp/platform" "$tmp/platform" "$tmp/launcher"
