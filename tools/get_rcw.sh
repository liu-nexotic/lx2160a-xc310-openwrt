#!/bin/bash
set -e
mkdir -p /tmp/rcw && cd /tmp/rcw
base=https://raw.githubusercontent.com/nxp-qoriq/rcw/master
curl -fsSL -o README $base/lx2160ardb/README
curl -fsSL -o rcw_2000_700_2900_19_5_2.rcw $base/lx2160ardb/XGGFF_PP_HHHH_RR_19_5_2/rcw_2000_700_2900_19_5_2.rcw
curl -fsSL -o rcw_1900_600_2600_19_5_2.rcw $base/lx2160ardb/XGGFF_PP_HHHH_RR_19_5_2/rcw_1900_600_2600_19_5_2.rcw
curl -fsSL -o rcw_2000_700_2900_18_5_2.rcw $base/lx2160ardb/IGGFF_PP_HHHH_RR_18_5_2/rcw_2000_700_2900_18_5_2.rcw
curl -fsSL -o common.rcw $base/lx2160asi/common.rcw
curl -fsSL -o lx2160a.rcw $base/lx2160asi/lx2160a.rcw
echo OK; ls -la
