See README.rst for nipa generic information.
TL;DR:
place the patches in a directory, e.g. /tmp/mypatches/

Then run:
./ingest_mdir.py --mdir /tmp/mypatches/ --tree ~/git/nf.git/ --tree-name "nf" --result-dir "/tmp/nipa-logs" | tee -a OUTPUT.txt

This runs ALL tests and takes several HOURS.  This is NOT recommended.
See ./ingest_mdir.py --list-tests and --help to only run a subset of the tests.
--result-dir has the individual test log results (nipa framework captures stdout/stderr to check what and where things went wrong).

This is a fork of https://github.com/linux-netdev/nipa.git.  It contains no changes the the NIPA core itself.

It adds three netfilter specific tests, all operating on a whole series, not on each individual patch:

tests/series/build_nf_selftests

builds and then runs the kernel netfilter selftests.  This uses the tools/testing/selftests/net/netfilter/config template found in linux.git to make sure that the test catches missing build dependencies (e.g. someone adding a need for NFT_FOO=m without adding this line to net/netfilter/config in the kernel tree).

tests/series/build_nf_vm:
This is the most comprehensive test.
builds a kernel with all relevant netfilter options turned on, then runs most of the netfilter.org test suites:
  - nftables.git: shell+python tests
  - iptables.git: shell+python tests
  - conntrack-tools tests
  - nfnetlink_log: tests
  - libnetfilter_conntrack
  - knft
  - knft_fuzz (4 minutes only, picks random files+mode)
  - ipset runtest.sh (conditional: no ipset changes in series -> skip)

This script can also be invoked outside of the NIPA framework:
go the the kernel tree that you want it to run on, then run the
script, e.g.:
cd ~/git/kernel/nf
export NETFILTER_GIT_TREES=/srv/git/netfilter/ # directory that has the netfilter userspace projects, optional
export NFT_VM_WITH_GCOV=y  # we want to generate gcov (optional)
export NFT_BUILD_VM_DEBUG=y # full debug build (much slower, optional)
~/git/github.com/nipa/tests/series/build_nf_vm/build_nf_vm.sh 2 /tmp/ERR | tee /tmp/LOG

Todo:
  - nftables.git fuzz mode (10 minutes maybe?)
  - libmnl
  - libnftnl
  - ulogd2
  - all other libraries (cttimeout, cthelper libnfnetlink and so on);
    if they don't have any tests those need to be added first.

  All tests in the netfilter.org projects should:
    - exit != 0 on failure to avoid need for screen-scraping
    - only write to /tmp; virtme-ng exports may be readonly in the guest

Setup
-----

tests/series/build_nf_vm assume netfilter.org git repos located at:
$HOME/git/netfilter.org/

conntrack-tools
ipset
iptables
knft
libnetfilter_conntrack
libnetfilter_log
nftables

All of these have to be compiled first.
build_nf_vm test does NOT update these repositories and doesn't
rebuild the projects.  You can 'export NETFILTER_GIT_TREES=/git/netfilter/'
to make the script look elsewhere.  You can 'export NFT_VM_WITH_GCOV=y' to
make this script emit lcov html files at the end, those will be generated
at '../lcov-genhtml-YYYY-MM-DD', where $pwd is the kernel tree that the
script was started from.

This is a single test case for two reasons:
1. it avoids pointless kernel recompile: one kernel is built that is then
   used to validate all of them.
2. test script runs multiple virtme-ng instances in parallel.

tests/series/build_nf_vm_debug:
 - this is a wrapper for build_nf_vm.  It sets NFT_BUILD_VM_DEBUG=y in environment
   which causes build_nf_vm to enable all debug options: KASAN, KMEMLEAK, LOCKDEP,
   and so on. This slows tests down *a lot* which is why this is an extra test:
   so that users can opt-out and not run it to save time.

tests/patch/smatch:
 - This is NOT netfilter related, I had planned to send it upstream but it still
   requires too much setup work resp.  hasn't been too useful so far.
   Also questionable if smatch is still useful in the new LLM age.
   It builds a kernel via smatch static checker and checks for relevant reports.
   See the script itself for smatch setup instructions.
   TODO: make this more userfriendly and then send it upstream.
