#!/bin/bash
# SPDX-License-Identifier: GPL-2.0

# Where nftables and iptables are checked out.  Also assumes both were built and nft has json and python support enabled.
: ${NETFILTER_GIT_TREES:=~/git/netfilter.org}
VM_TIMEOUT=1000

ALL_TESTS="conntrack libnetfilter_conntrack libnetfilter_log xtables nft_shell nft_py knft knft_fuzz selftests ipset firewalld"

# both default to false, slows down tests.
: ${NFT_VM_WITH_GCOV:=n}
: ${NFT_VM_WITH_DEBUG:=n}

# No need to change this
SSH_BASE_PORT=2222

starttime=$(date +%s)
ncpu=$(nproc)
build_flags="-Oline -j $ncpu W=1"
rc=0
pid_nftests=0
errormsg=""
lcov_html=""
prefix="build_nf_vm"
[ "$NFT_VM_WITH_DEBUG" = y ] && prefix="${prefix}_debug"

tmpdir=$(mktemp -d -t "${prefix}-XXXXXXXXXX") || exit 1

cleanup()
{
	local cnt=0

	for sub in ${ALL_TESTS} ;do
		rm -f "$tmpdir/stdin-$sub" "$tmpdir/stdout-$sub" "$tmpdir/stderr-$sub" "$tmpdir/rc-$sub"
		rm -f "$tmpdir/lcov-$cnt".tar.gz
		rm -f "$tmpdir/lcov-$cnt".info
		rm -f "$tmpdir/lcov-$cnt".name
		rm -f "$tmpdir/lcov-$cnt".skip
		rm -f "$tmpdir/lcov-errors.txt"
		cnt=$((cnt+1))
	done

	rm -f "$tmpdir/all-lcov.info"
	rm -f "$tmpdir/config"
	rmdir "$tmpdir"
}
trap cleanup EXIT

error() {
	echo "ERROR: $@"
	errormsg="$errormsg $@"
	rc=1
}

cat - > "$tmpdir/config" <<EOF
CONFIG_NETFILTER_XTABLES_LEGACY=y
CONFIG_BRIDGE_NF_EBTABLES=m
CONFIG_BRIDGE_NF_EBTABLES_LEGACY=m
CONFIG_BRIDGE_EBT_T_NAT=m
CONFIG_BRIDGE_EBT_802_3=m
CONFIG_BRIDGE_EBT_AMONG=m
CONFIG_BRIDGE_EBT_ARP=m
CONFIG_BRIDGE_EBT_IP=m
CONFIG_BRIDGE_EBT_IP6=m
CONFIG_BRIDGE_EBT_LIMIT=m
CONFIG_BRIDGE_EBT_MARK=m
CONFIG_BRIDGE_EBT_PKTTYPE=m
CONFIG_BRIDGE_EBT_STP=m
CONFIG_BRIDGE_EBT_VLAN=m
CONFIG_BRIDGE_EBT_ARPREPLY=m
CONFIG_BRIDGE_EBT_DNAT=m
CONFIG_BRIDGE_EBT_MARK_T=m
CONFIG_BRIDGE_EBT_REDIRECT=m
CONFIG_BRIDGE_EBT_SNAT=m
CONFIG_BRIDGE_EBT_LOG=m
CONFIG_BRIDGE_EBT_NFLOG=m
CONFIG_IP6_NF_FILTER=m
CONFIG_IP6_NF_IPTABLES=m
CONFIG_IP6_NF_IPTABLES_LEGACY=m
CONFIG_IP6_NF_MANGLE=m
CONFIG_IP6_NF_MATCH_AH=m
CONFIG_IP6_NF_MATCH_EUI64=m
CONFIG_IP6_NF_MATCH_FRAG=m
CONFIG_IP6_NF_MATCH_HL=m
CONFIG_IP6_NF_MATCH_IPV6HEADER=m
CONFIG_IP6_NF_MATCH_MH=m
CONFIG_IP6_NF_MATCH_OPTS=m
CONFIG_IP6_NF_MATCH_RPFILTER=m
CONFIG_IP6_NF_MATCH_RT=m
CONFIG_IP6_NF_MATCH_SRH=m
CONFIG_IP6_NF_NAT=m
CONFIG_IP6_NF_RAW=m
CONFIG_IP6_NF_SECURITY=m
CONFIG_IP6_NF_TARGET_HL=m
CONFIG_IP6_NF_TARGET_MASQUERADE=m
CONFIG_IP6_NF_TARGET_NPT=m
CONFIG_IP6_NF_TARGET_REJECT=m
CONFIG_IP6_NF_TARGET_SYNPROXY=m
CONFIG_IPV6_MROUTE_MULTIPLE_TABLES=y
CONFIG_IPV6_MULTIPLE_TABLES=y
CONFIG_IP_MROUTE_MULTIPLE_TABLES=y
CONFIG_IP_MULTIPLE_TABLES=y
CONFIG_IP_NF_ARPFILTER=m
CONFIG_IP_NF_ARPTABLES=m
CONFIG_IP_NF_ARP_MANGLE=m
CONFIG_IP_NF_FILTER=m
CONFIG_IP_NF_IPTABLES=m
CONFIG_IP_NF_IPTABLES_LEGACY=m
CONFIG_IP_NF_MANGLE=m
CONFIG_IP_NF_MATCH_AH=m
CONFIG_IP_NF_MATCH_ECN=m
CONFIG_IP_NF_MATCH_RPFILTER=m
CONFIG_IP_NF_MATCH_TTL=m
CONFIG_IP_NF_NAT=m
CONFIG_IP_NF_RAW=m
CONFIG_IP_NF_SECURITY=m
CONFIG_IP_NF_TARGET_ECN=m
CONFIG_IP_NF_TARGET_MASQUERADE=m
CONFIG_IP_NF_TARGET_NETMAP=m
CONFIG_IP_NF_TARGET_REDIRECT=m
CONFIG_IP_NF_TARGET_REJECT=m
CONFIG_IP_NF_TARGET_SYNPROXY=m
CONFIG_IP_NF_TARGET_TTL=m
CONFIG_IP_SCTP=m
CONFIG_IP_SET=m
CONFIG_IP_SET_BITMAP_IP=m
CONFIG_IP_SET_BITMAP_IPMAC=m
CONFIG_IP_SET_BITMAP_PORT=m
CONFIG_IP_SET_HASH_IP=m
CONFIG_IP_SET_HASH_IPMAC=m
CONFIG_IP_SET_HASH_IPMARK=m
CONFIG_IP_SET_HASH_IPPORT=m
CONFIG_IP_SET_HASH_IPPORTIP=m
CONFIG_IP_SET_HASH_IPPORTNET=m
CONFIG_IP_SET_HASH_MAC=m
CONFIG_IP_SET_HASH_NET=m
CONFIG_IP_SET_HASH_NETIFACE=m
CONFIG_IP_SET_HASH_NETNET=m
CONFIG_IP_SET_HASH_NETPORT=m
CONFIG_IP_SET_HASH_NETPORTNET=m
CONFIG_IP_SET_LIST_SET=m
CONFIG_IP_SET_MAX=256
CONFIG_IP_VS=m
CONFIG_IP_VS_DEBUG=y
CONFIG_IP_VS_DH=m
CONFIG_IP_VS_FO=m
CONFIG_IP_VS_FTP=m
CONFIG_IP_VS_IPV6=y
CONFIG_IP_VS_LBLC=m
CONFIG_IP_VS_LBLCR=m
CONFIG_IP_VS_LC=m
CONFIG_IP_VS_MH=m
CONFIG_IP_VS_MH_TAB_INDEX=12
CONFIG_IP_VS_NFCT=y
CONFIG_IP_VS_NQ=m
CONFIG_IP_VS_OVF=m
CONFIG_IP_VS_PE_SIP=m
CONFIG_IP_VS_PROTO_AH=y
CONFIG_IP_VS_PROTO_AH_ESP=y
CONFIG_IP_VS_PROTO_ESP=y
CONFIG_IP_VS_PROTO_SCTP=y
CONFIG_IP_VS_PROTO_TCP=y
CONFIG_IP_VS_PROTO_UDP=y
CONFIG_IP_VS_RR=m
CONFIG_IP_VS_SED=m
CONFIG_IP_VS_SH=m
CONFIG_IP_VS_SH_TAB_BITS=8
CONFIG_IP_VS_TAB_BITS=12
CONFIG_IP_VS_TWOS=m
CONFIG_IP_VS_WLC=m
CONFIG_IP_VS_WRR=m
CONFIG_NETFILTER_NETLINK_HOOK=m
CONFIG_NETFILTER_NETLINK_ACCT=m
CONFIG_NF_CT_NETLINK=m
CONFIG_NF_CT_NETLINK_TIMEOUT=m
CONFIG_NETFILTER_XTABLES=m
CONFIG_NETFILTER_XT_MATCH_CONNTRACK=m
CONFIG_NFT_BRIDGE_META=m
CONFIG_NFT_BRIDGE_REJECT=m
CONFIG_NFT_COMPAT=m
CONFIG_NFT_COMPAT_ARP=m
CONFIG_NFT_CONNLIMIT=m
CONFIG_NFT_CT=m
CONFIG_NFT_DUP_IPV4=m
CONFIG_NFT_DUP_IPV6=m
CONFIG_NFT_DUP_NETDEV=m
CONFIG_NFT_FIB=m
CONFIG_NFT_FIB_INET=m
CONFIG_NFT_FIB_IPV4=m
CONFIG_NFT_FIB_IPV6=m
CONFIG_NFT_FIB_NETDEV=m
CONFIG_NFT_FLOW_OFFLOAD=m
CONFIG_NFT_FWD_NETDEV=m
CONFIG_NFT_HASH=m
CONFIG_NFT_LIMIT=m
CONFIG_NFT_LOG=m
CONFIG_NFT_MASQ=m
CONFIG_NFT_NAT=m
CONFIG_NFT_NUMGEN=m
CONFIG_NFT_OSF=m
CONFIG_NFT_QUEUE=m
CONFIG_NFT_QUOTA=m
CONFIG_NFT_REDIR=m
CONFIG_NFT_REJECT=m
CONFIG_NFT_REJECT_INET=m
CONFIG_NFT_REJECT_IPV4=m
CONFIG_NFT_REJECT_IPV6=m
CONFIG_NFT_REJECT_NETDEV=m
CONFIG_NFT_SOCKET=m
CONFIG_NFT_SYNPROXY=m
CONFIG_NFT_TPROXY=m
CONFIG_NFT_TUNNEL=m
CONFIG_NFT_XFRM=m
CONFIG_NF_CONNTRACK=m
CONFIG_NF_CONNTRACK_AMANDA=m
CONFIG_NF_CONNTRACK_BRIDGE=m
CONFIG_NF_CONNTRACK_BROADCAST=m
CONFIG_NF_CONNTRACK_EVENTS=y
CONFIG_NF_CONNTRACK_FTP=m
CONFIG_NF_CONNTRACK_H323=m
CONFIG_NF_CONNTRACK_IRC=m
CONFIG_NF_CONNTRACK_LABELS=y
CONFIG_NF_CONNTRACK_MARK=y
CONFIG_NF_CONNTRACK_NETBIOS_NS=m
CONFIG_NF_CONNTRACK_OVS=y
CONFIG_NF_CONNTRACK_PPTP=m
CONFIG_NF_CONNTRACK_PROCFS=y
CONFIG_NF_CONNTRACK_SANE=m
CONFIG_NF_CONNTRACK_SECMARK=y
CONFIG_NF_CONNTRACK_SIP=m
CONFIG_NF_CONNTRACK_SNMP=m
CONFIG_NF_CONNTRACK_TFTP=m
CONFIG_NF_CONNTRACK_TIMEOUT=y
CONFIG_NF_CONNTRACK_TIMESTAMP=y
CONFIG_NF_CONNTRACK_ZONES=y
CONFIG_NF_TABLES=m
CONFIG_NF_TABLES_ARP=y
CONFIG_NF_TABLES_BRIDGE=m
CONFIG_NF_TABLES_INET=y
CONFIG_NF_TABLES_IPV4=y
CONFIG_NF_TABLES_IPV6=y
CONFIG_NF_TABLES_NETDEV=y
CONFIG_NETFILTER_XT_MATCH_BPF=m
CONFIG_NETFILTER_XT_MATCH_CGROUP=m
CONFIG_NETFILTER_XT_MATCH_CLUSTER=m
CONFIG_NETFILTER_XT_MATCH_COMMENT=m
CONFIG_NETFILTER_XT_MATCH_CONNBYTES=m
CONFIG_NETFILTER_XT_MATCH_CONNLABEL=m
CONFIG_NETFILTER_XT_MATCH_CONNLIMIT=m
CONFIG_NETFILTER_XT_MATCH_CONNMARK=m
CONFIG_NETFILTER_XT_MATCH_CONNTRACK=m
CONFIG_NETFILTER_XT_MATCH_CPU=m
CONFIG_NETFILTER_XT_MATCH_DCCP=m
CONFIG_NETFILTER_XT_MATCH_DEVGROUP=m
CONFIG_NETFILTER_XT_MATCH_DSCP=m
CONFIG_NETFILTER_XT_MATCH_ECN=m
CONFIG_NETFILTER_XT_MATCH_ESP=m
CONFIG_NETFILTER_XT_MATCH_HASHLIMIT=m
CONFIG_NETFILTER_XT_MATCH_HELPER=m
CONFIG_NETFILTER_XT_MATCH_HL=m
CONFIG_NETFILTER_XT_MATCH_IPCOMP=m
CONFIG_NETFILTER_XT_MATCH_IPRANGE=m
CONFIG_NETFILTER_XT_MATCH_IPVS=m
CONFIG_NETFILTER_XT_MATCH_L2TP=m
CONFIG_NETFILTER_XT_MATCH_LENGTH=m
CONFIG_NETFILTER_XT_MATCH_LIMIT=m
CONFIG_NETFILTER_XT_MATCH_MAC=m
CONFIG_NETFILTER_XT_MATCH_MARK=m
CONFIG_NETFILTER_XT_MATCH_MULTIPORT=m
CONFIG_NETFILTER_XT_MATCH_NFACCT=m
CONFIG_NETFILTER_XT_MATCH_OSF=m
CONFIG_NETFILTER_XT_MATCH_OWNER=m
CONFIG_NETFILTER_XT_MATCH_POLICY=m
CONFIG_NETFILTER_XT_MATCH_PHYSDEV=m
CONFIG_NETFILTER_XT_MATCH_PKTTYPE=m
CONFIG_NETFILTER_XT_MATCH_QUOTA=m
CONFIG_NETFILTER_XT_MATCH_RATEEST=m
CONFIG_NETFILTER_XT_MATCH_REALM=m
CONFIG_NETFILTER_XT_MATCH_RECENT=m
CONFIG_NETFILTER_XT_MATCH_SCTP=m
CONFIG_NETFILTER_XT_MATCH_SOCKET=m
CONFIG_NETFILTER_XT_MATCH_STATE=m
CONFIG_NETFILTER_XT_MATCH_STATISTIC=m
CONFIG_NETFILTER_XT_MATCH_STRING=m
CONFIG_NETFILTER_XT_MATCH_TCPMSS=m
CONFIG_NETFILTER_XT_MATCH_TIME=m
CONFIG_NETFILTER_XT_MATCH_U32=m
CONFIG_NETFILTER_XT_SET=m
CONFIG_NETFILTER_XT_TARGET_CHECKSUM=m
CONFIG_NETFILTER_XT_TARGET_CLASSIFY=m
CONFIG_NETFILTER_XT_TARGET_CONNMARK=m
CONFIG_NETFILTER_XT_TARGET_CONNSECMARK=m
CONFIG_NETFILTER_XT_TARGET_AUDIT=m
CONFIG_NETFILTER_XT_TARGET_CT=m
CONFIG_NETFILTER_XT_TARGET_DSCP=m
CONFIG_NETFILTER_XT_TARGET_HL=m
CONFIG_NETFILTER_XT_TARGET_HMARK=m
CONFIG_NETFILTER_XT_TARGET_IDLETIMER=m
CONFIG_NETFILTER_XT_TARGET_LED=m
CONFIG_NETFILTER_XT_TARGET_LOG=m
CONFIG_NETFILTER_XT_TARGET_MARK=m
CONFIG_NETFILTER_XT_TARGET_NETMAP=m
CONFIG_NETFILTER_XT_TARGET_NFLOG=m
CONFIG_NETFILTER_XT_TARGET_NFQUEUE=m
CONFIG_NETFILTER_XT_TARGET_NOTRACK=m
CONFIG_NETFILTER_XT_TARGET_RATEEST=m
CONFIG_NETFILTER_XT_TARGET_REDIRECT=m
CONFIG_NETFILTER_XT_TARGET_MASQUERADE=m
CONFIG_NETFILTER_XT_TARGET_TEE=m
CONFIG_NETFILTER_XT_TARGET_TPROXY=m
CONFIG_NETFILTER_XT_TARGET_TRACE=m
CONFIG_NETFILTER_XT_TARGET_SECMARK=m
CONFIG_NETFILTER_XT_TARGET_TCPMSS=m
CONFIG_NETFILTER_XT_TARGET_TCPOPTSTRIP=m
CONFIG_SECURITY=y
EOF

if [ "$NFT_VM_WITH_GCOV" = y ]; then
cat - >> "$tmpdir/config" <<EOF
CONFIG_GCOV_KERNEL=y
CONFIG_GCOV_PROFILE_NETFILTER=y
CONFIG_GCOV_PROFILE_IPSET=y
EOF
# CONFIG_GCOV_PROFILE_ALL=y
fi

kernel_tree=$(pwd)
make mrproper
echo "Building kernel with following new changes: "
git --no-pager shortlog main..

DEBUG_CONFIG=""
[ "$NFT_VM_WITH_DEBUG" = y ] && DEBUG_CONFIG="--config kernel/configs/debug.config"

nice -n 19 vng --build \
	--config tools/testing/selftests/net/netfilter/config \
	--config "$tmpdir/config" $DEBUG_CONFIG

vm_run_check()
{
	local what="$1"
	local ret

	if [ -r "$tmpdir/rc-$what" ];then
		read ret < "$tmpdir/rc-$what"
	else
		error "Could not read $tmpdir/rc-$what"
		return
	fi

	grep "BUG: " "$tmpdir"/stderr-"$what" && error "BUG in $what"
	grep "WARNING: CPU " "$tmpdir"/stderr-"$what" && error "WARNING in $what"

	[ $ret -ne 0 ] && error "vng $what exited with $ret"
}

vm_run_prep()
{
	local what="$1"
	local num="$2"

	chmod 755 "$tmpdir/stdin-$what"

	if [ "$NFT_VM_WITH_GCOV" = y ]; then
		echo "$what" >> "$tmpdir/lcov-$num.name"
		echo 'lcovtmp=$(mktemp)' >> "$tmpdir/stdin-$what"
		echo -n 'lcov -c --to-package "$lcovtmp" -b ' >> "$tmpdir/stdin-$what"
		echo "$kernel_tree" >> "$tmpdir/stdin-$what"
		echo 'chmod 644 $lcovtmp' >> "$tmpdir/stdin-$what"
		echo 'mv "$lcovtmp" /tmp/virtme-lcov-data.tar.gz' >> "$tmpdir/stdin-$what"

cat - >> "$tmpdir/stdin-$what" <<EOF
while [ -f /tmp/virtme-lcov-data.tar.gz ]; do
	sleep 1
done
echo "$what: data for $num collected."
EOF
	# harvest function removes tar.gz once it has the data
	fi


cat - >> "$tmpdir/stdin-$what" <<"EOF"
	if [ -r /sys/kernel/debug/kmemleak ]; then
		sleep 30
		echo scan > /sys/kernel/debug/kmemleak

		lines=$(grep "unreferenced object" /sys/kernel/debug/kmemleak | wc -l)
		if [ $lines -gt 0 ];then
			cat /sys/kernel/debug/kmemleak
			ret=109
		fi
	fi

read taint < /proc/sys/kernel/tainted || ret=110
[ $taint -ne 0 ] && ret=111

stoptime=$(date +%s)
runtime=$((stoptime-starttime))
echo -n "build_nf_vm: "
EOF

cat - >> "$tmpdir/stdin-$what" <<EOF
if [ \$ret -eq 0 ]; then
	echo -n PASS
else
	echo -n FAIL
fi

echo "$what: exit \$ret after \$runtime seconds"
exit \$ret
EOF
}

lcov_harvest_result() {
	local num=$1

	[ "$NFT_VM_WITH_GCOV" != "y" ] && return

	local maxwait=30
	local dport=$((SSH_BASE_PORT + num))

	echo "harvest $num"
	while [ $maxwait -gt 0 ] ; do
		if [ -s "$tmpdir/lcov-$num.tar.gz" ] ; then
			ssh -o "StrictHostKeyChecking no" -p $dport root@127.0.0.1 "rm -f /tmp/virtme-lcov-data.tar.gz"
			echo "harvested for $num: "
			return
		fi

		test -d "$tmpdir" || break
		sleep 1m
		test -d "$tmpdir" || break
		test -f "$tmpdir/lcov-$num.skip" && return
		ssh -o "StrictHostKeyChecking no" -p $dport root@127.0.0.1 "test -r /tmp/virtme-lcov-data.tar.gz && cat /tmp/virtme-lcov-data.tar.gz" > "$tmpdir/lcov-$num.tar.gz"
		maxwait=$((maxwait-1))
	done

	echo -n "FAIL: Timed out waiting for lcov results for test $num "
	cat "$tmpdir/lcov-$num.name"
}

vm_run() {
	local what="$1"
	local num="$2"
	local ncpus=$((ncpu / 8))

	[ $ncpus -lt 2 ] && ncpus=2

	vm_run_prep "$what" "$num"
	local ssharg=""
	[ $NFT_VM_WITH_GCOV = y ] && ssharg="--ssh $((SSH_BASE_PORT+num)) --ssh-tcp"

	timeout $VM_TIMEOUT vng -v $ssharg --memory 4G --user root --run . --cpus "$ncpus" --cwd "$NETFILTER_GIT_TREES" -- "$tmpdir"/stdin-"$what" < /dev/null > "$tmpdir"/stdout-"$what" 2> "$tmpdir"/stderr-"$what"
	echo "$?" > "$tmpdir"/rc-"$what"
}


prepare_test_script() {
	what="$1"

cat > "$tmpdir/stdin-$what" <<"EOF"
#!/bin/bash

starttime=$(date +%s)
ret=0

EOF
}

test_libnetfilter_conntrack()
{
	local num=$1

	( cd "$NETFILTER_GIT_TREES/libnetfilter_conntrack/tests" &&
	  make test_connlabel && make test_filter )

	prepare_test_script libnetfilter_conntrack

cat >> "$tmpdir/stdin-libnetfilter_conntrack" <<"EOF"
cd libnetfilter_conntrack

#cd utils
#for prog in *.c; do
#	p=$(basename $prog .c)

#	./p || ret=1
#done
#cd ..

cd tests
unshare -n ./test_api || ret=1
unshare -n ./test_connlabel || ret=1

# runs in isolated extra netns.
./test_filter.sh || ret=1
EOF

vm_run "libnetfilter_conntrack" $num
}

test_conntrack()
{
	local num=$1

	prepare_test_script conntrack
cat >> "$tmpdir/stdin-conntrack" <<"EOF"
run_one_test_nons() {
	echo "Running: $@"
	./$@
	local lret=$?

	if [ $lret -eq 0 ]; then
		echo "PASS: $@"
	else
		[ $ret -eq 0 ] && ret=$lret
		echo "FAIL: $@ (returned $lret)"
	fi
}

run_one_test() {
	echo "Running: $@"
	unshare -n ./$@
	local lret=$?

	if [ $lret -eq 0 ]; then
		echo "PASS: $@"
	else
		[ $ret -eq 0 ] && ret=$lret
		echo "FAIL: $@ (returned $lret)"
	fi
}

run_tests() {
	local s

	for s in $@ ;do
		run_one_test $s
	done
}

cd conntrack-tools/tests
cd conntrack

run_one_test ./cli-test.sh all
run_tests bulk-load-stress.sh load-stress.sh run-test.sh

cd ../nfct
run_tests run-test.sh test-live.sh

cd ../conntrackd/netns
run_one_test_nons ./conntrackd-netns-test.sh test

cd ..
run_one_test ./conntrackd-tests.py
EOF

vm_run "conntrack" $num
}

test_libnetfilter_log()
{
	local num=$1

	prepare_test_script libnetfilter_log

cat >> "$tmpdir/stdin-libnetfilter_log" <<"EOF"
cd libnetfilter_log/utils

./nfulnl_test.sh
ret=$?
EOF

vm_run "libnetfilter_log" $num
}


test_nft_shell()
{
	local num=$1

	prepare_test_script nft_shell

cat - >> "$tmpdir/stdin-nft_shell" <<"EOF"
cd nftables
NFT_TEST_JOBS=8 NO_COLOR=y tests/shell/run-tests.sh
sh_rc=$?

echo "rc-failed tests: (exited $sh_rc)"
find /tmp/nft-test.latest./ -name rc-failed -exec dirname {} \; | while read f; do ls -l "$f"; cat "$f/testout.log" ; done
echo "-----"

ret=$sh_rc
EOF

vm_run "nft_shell" $num
}

test_nft_py()
{
	local num=$1

	prepare_test_script nft_py
cat - >> "$tmpdir/stdin-nft_py" <<"EOF"
cd nftables
tests/py/nft-test.py
py_rc=$?
tests/py/nft-test.py -j
pyj_rc=$?
cd tests/monitor
./run-tests.sh
sh_monitor_normal=$?
./run-tests.sh --json
sh_monitor_json=$?

[ $py_rc -ne 0 ] && ret=1
[ $py_rc -ne 0 ] && ret=2
[ $pyj_rc -ne 0 ] && ret=3
[ $sh_monitor_normal -ne 0 ] && ret=4
[ $sh_monitor_json -ne 0 ] && ret=5
EOF
vm_run "nft_py" $num
}

test_xtables()
{
	local num=$1

	prepare_test_script xtables
cat - >> "$tmpdir/stdin-xtables" <<"EOF"
cd iptables
./iptables-test.py -l
ret_pyl=$?
./iptables-test.py -n
ret_pyn=$?
cd iptables
tests/shell/run-tests.sh --legacy
ret_shl=$?
tests/shell/run-tests.sh --nft
ret_shn=$?

[ $ret_pyl -ne 0 ] && ret=1
[ $ret_pyn -ne 0 ] && ret=2
[ $ret_shl -ne 0 ] && ret=3
[ $ret_shn -ne 0 ] && ret=4
EOF

vm_run "xtables" $num
}

test_knft()
{
	local num=$1

	prepare_test_script knft
cat - >> "$tmpdir/stdin-knft" <<"EOF"
cd knft
bash prepare.sh
src/knft tests
ret=$?
EOF

vm_run "knft" $num
}

test_knft_fuzz()
{
	local num=$1

	prepare_test_script knft_fuzz
cat - >> "$tmpdir/stdin-knft_fuzz" <<"EOF"
duration=240

modes=(deltable delbasechain delchain delrule delset flushset delelem delobj dup reverse-commit reverse-abort table-dormant table-wakeup swap bogus)

now=$(date +%s)
end=$((now+duration))
count="${#modes[@]}"

cd knft
bash prepare.sh

while [ $now -le $end ]; do
	tests=$(find tests -type f | shuf | head -n 16)
	rand=$((RANDOM%count))
	rem=$((end-now))

	[ $rem -lt 1 ] && rem=1

	for t in $tests; do
		echo timeout $rem src/knft -f "${modes[$rand]}" "$t"
		timeout $rem src/knft -f "${modes[$rand]}" "$t"
	done

	now=$(date +%s)
done

# test results are ignored, we only fail if kernel taint
# is detected.
ret=0
EOF

vm_run "knft_fuzz" $num
}

skip_test()
{
	local testname="$1"
	local num="$2"

	echo "Skipping: $@"

	echo 0 > "$tmpdir/rc-$testname"
	echo "$@" > "$tmpdir/stdout-$testname"
	touch "$tmpdir/stderr-$testname"
	touch "$tmpdir/lcov-$num.skip"
}

test_selftests()
{
	local num=$1

	if [ $NFT_VM_WITH_GCOV != "y" ]; then
		skip_test "selftests" "$num" "gcov profiling not requested"
		return
	fi

	# We only run this to have a more accurate gcov
	# report. Normally handled by an extra NIPA test
	# case.
	make -C tools/testing/selftests/ TARGETS=net/netfilter || return
	prepare_test_script selftests
cat - >> "$tmpdir/stdin-selftests" <<EOF
cd "$kernel_tree" && make -C tools/testing/selftests KSFT_MACHINE_SLOW=yes TARGETS=net/netfilter run_tests
ret=$?
EOF

vm_run "selftests" $num
}

test_ipset()
{
	local num=$1

	local needed=$(git diff main.. net/netfilter/ipset | wc -l)
	if [ $needed -eq 0 ] && [ $NFT_VM_WITH_GCOV != "y" ]; then
		skip_test "ipset" "$num" "no ipset changes"
		return
	fi

	prepare_test_script ipset
cat - >> "$tmpdir/stdin-ipset" <<EOF
cd "ipset/tests"
./runtest.sh || ret=1
EOF

vm_run "ipset" $num
}

test_firewalld()
{
	local num=$1
	local testsuite="/usr/share/firewalld/testsuite/testsuite"

	if [ ! -x "$testsuite" ]; then
		skip_test "firewalld" "$num" "$testsuite script not found: firewalld-testsuite not installed"
		return
	fi

	prepare_test_script firewalld

cat - >> "$tmpdir/stdin-firewalld" <<EOF
cd /tmp/
./$testsuite || ret=1
EOF

vm_run "firewalld" $num
}

lcov_combine_results() {
	local num=$1
	local found=0
	local i

	[ $NFT_VM_WITH_GCOV != "y" ] && return

	for i in $(seq 0 $num); do
		test -s "$tmpdir/lcov-$i".tar.gz || continue

		lcov -c --from-package "$tmpdir/lcov-$i".tar.gz --ignore-errors corrupt,inconsistent,negative,gcov,mismatch --output-file "$tmpdir/lcov-$i".info
		found=$((found+1))
	done

	echo "lcov: result combination for $found data files"
	if [ $found -eq 0 ]; then
		echo "FAIL: No data files found! in $tmpdir"
		ls -l "$tmpdir"
		return
	fi

	if ! lcov -a "$tmpdir/"'lcov-*.info'  --ignore-errors corrupt,inconsistent,negative,gcov,mismatch --output-file "$tmpdir/all-lcov.info" 2> "$tmpdir/lcov-errors.txt"; then
		cat "$tmpdir/lcov-errors.txt"
		echo "WARNING: lcov merge failed!"
		NFT_VM_WITH_GCOV=n
		return
	fi

	lcov_html="$kernel_tree/../lcov-genhtml-$(date +%Y-%m-%d)"
	genhtml --ignore-errors inconsistent,corrupt "$tmpdir/all-lcov.info" -o "$lcov_html"
}

tthen=$(date +%s)
# try to run a few of them in parallel.
pr=0
for current_test in $ALL_TESTS;do
	test_$current_test $pr &

	lcov_harvest_result $pr &
	pr=$((pr+1))

	[ $((pr%3)) -eq 0 ] && wait
done

wait
now=$(date +%s)
delta=$((now-tthen))

lcov_combine_results $pr
echo "Tests completed in ${delta}s."

for sub in ${ALL_TESTS};do
	vm_run_check "$sub"

	echo "$tmpdir/stdout-$sub"
	cat "$tmpdir/stdout-$sub"
	echo "$tmpdir/stderr-$sub"
	cat "$tmpdir/stderr-$sub"
done

if [ -n "$errormsg" ]; then
	echo "ERRORS FOUND:"
	echo "$errormsg"
	echo
	cp .config config-build-nf-vm
fi

# cleanup.
make mrproper > /dev/null

[ "$NFT_VM_WITH_GCOV" = y ]  && echo -n "Generated HTML at: " && realpath "$lcov_html"
[ "$NFT_VM_WITH_DEBUG" = y ] && echo "Used a debug kernel."

stoptime=$(date +%s)
runtime=$((stoptime-starttime))

echo "$0 exiting with $rc after $runtime seconds."
exit $rc
