#!/bin/bash
# SPDX-License-Identifier: GPL-2.0

# assumes recent versions of nft/iptables, else
# some kernel selftests are known to fail.

ncpu=$(grep -c processor /proc/cpuinfo)
build_flags="-Oline -j $ncpu W=1"
tmpfile=$(mktemp)
tmpfile2=$(mktemp)
ret=0

make mrproper
vng --build --config tools/testing/selftests/net/netfilter/config || exit 1
make -C tools/testing/selftests/ TARGETS=net/netfilter || exit 1

cleanup()
{
	rm -f "$tmpfile"
	rm -f "$tmpfile2"
}
trap cleanup EXIT

check_err()
{
	local rc="$1"
	local hint="$2"

	if [ $rc -ne 0 ]; then
		echo "ERROR: vng returned: $rc $hint"
		rc=1
		ret=1
	fi

	grep -v 'selftests: net/netfilter: conntrack_clash.sh # exit=2' "$tmpfile" > "$tmpfile2"

	if grep 'not ok' "$tmpfile2";then
		echo "ERROR: selftest vm encountered errors $hint"
		rc=1
		ret=1
	fi

	return $rc
}

run_selftests()
{
	local slow="$1"
	local hint="initial run"
	local np=$((ncpus))

	[ $np -lt 2 ] && np=1

	[ x"$slow" != x ] && hint="$hint with $slow"

	echo "Running: $hint"
	time vng --memory 4G --user root --run . --cpus "$np" -- make -C tools/testing/selftests $slow TARGETS=net/netfilter run_tests | tee -a $tmpfile
	check_err $? "$hint" || return

	[ $ret -ne  0 ] && return

	return
	# doesn't work, libc requires avx2 on edge.local.strlen.de so qemu fails to boot.
	# repeat concat-range with non-avx2 cpu to test both implementations.
	hint="non-avx2 re-run"
	[ x"$slow" != x ] && hint="$hint with $slow"

	echo "Running: $hint"
	time vng --memory 4G --user root --run . --cpus "$np" --qemu-opts="--cpu host,-avx2" -- make -C tools/testing/selftests $slow TARGETS=net/netfilter TEST_PROGS=nft_concat_range.sh run_tests | tee -a $tmpfile
	check_err $? "$hint" || return
}

run_selftests ""

if [ $ret -eq 0 ];then
	make mrproper

	vng --build --config tools/testing/selftests/net/netfilter/config --config kernel/configs/debug.config || exit 1
	make -C tools/testing/selftests/ TARGETS=net/netfilter || exit 1
	echo 'timeout=3600' > tools/testing/selftests/net/netfilter/settings

	echo "Tests passed so far, rerun with debug.config"
	run_selftests 'KSFT_MACHINE_SLOW=yes'
else
	echo "ERROR: Skipping debug build test due to previous errors"
fi

make mrproper
exit $ret
