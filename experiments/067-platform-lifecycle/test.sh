#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pedantic -O2 -pthread cpp/platform.cpp ../063-bounded-owner-word/cpp/bounded_word.cpp ../064-supervised-guest/cpp/supervisor.cpp ../066-v3-private-owner/cpp/owner_v3.cpp tests/platform_tb.cpp -o "$tmp/platform"
timeout --kill-after=2s 10s "$tmp/platform"
