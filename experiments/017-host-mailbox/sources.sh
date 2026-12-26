#!/usr/bin/env bash
source ../016-synthesis-baseline/sources.sh
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == rtl/* ]]; then sources[i]="../016-synthesis-baseline/${sources[i]}"; fi
done
sources+=(rtl/host_mailbox.sv rtl/mailbox_console.sv)
