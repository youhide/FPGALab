#!/usr/bin/env bash
source ../017-host-mailbox/sources.sh
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == rtl/* ]]; then sources[i]="../017-host-mailbox/${sources[i]}"; fi
done
sources+=(../021-shared-page-pool/rtl/pooled_undo.sv rtl/pool_adapter.sv rtl/pooled_console_top.sv rtl/pooled_mailbox_console.sv)
