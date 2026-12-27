#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $# == 1 ]] || { echo "usage: bash test-header.sh PINNED_MAIN_HEADER_DIRECTORY" >&2;exit 2; }
python3 - "$1" <<'PY'
import hashlib,sys,pathlib
root=pathlib.Path(sys.argv[1])
expected={'spi.h':'a76120eceb3a2c0df2ec0d09509f3bc41c9de4eaa0301a4d22cef77557fd9a46','fpga_io.h':'19a57c25fe4aab594b475c5b2c40003cfb1f020df29ce5ea5287e5b79a5b7916'}
for name,digest in expected.items():
 assert hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,name
print("PASS: pinned Main_MiSTer headers match")
PY
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -pedantic -I "$1" -fsyntax-only cpp/main_owner.cpp
echo "PASS: original owner callback boundary compiles against pinned declarations; no upstream code linked or executed"
