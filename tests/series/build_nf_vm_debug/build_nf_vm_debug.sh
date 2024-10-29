#!/bin/bash

# script already ran with debug mode enabled.
[ "NFT_VM_WITH_DEBUG" = "y" ] && exit 0

unset NFT_VM_WITH_GCOV
export NFT_VM_WITH_DEBUG="y"

d=$(dirname $0)
rd=$(realpath "$d")

exec "$rd/../build_nf_vm/build_nf_vm.sh"
