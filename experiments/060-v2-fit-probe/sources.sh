# Source from 045 path; version 2 replaces only extension.
source ./sources.sh
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../043-mister-extension/rtl/ext_gp_bridge.sv ]];then
        sources[i]=../057-transaction-trailer/rtl/ext_gp_bridge.sv
    fi
done
