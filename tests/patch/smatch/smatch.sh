#!/bin/bash
# SPDX-License-Identifier: GPL-2.0

tmpfile_o=$(mktemp)
tmpfile_n=$(mktemp)
tmpfile_x=""

# git clone git://repo.or.cz/smatch.git
: ${SMATCH_DIR:=~/git/kernel.org/smatch}

test -x "$SMATCH_DIR/smatch_scripts/kchecker" || exit 250

cleanup()
{
	rm -f "$tmpfile_o" "$tmpfile_n" "$tmpfile_x"
}
trap cleanup EXIT

postprocess()
{
	local arg="$1"

	tmpfile_x=$(mktemp)

	grep -v "scripts/basic/fixdep" "$arg" > "$tmpfile_x"
	mv "$tmpfile_x" "$arg" && tmpfile_x=""
}

make mrproper > /dev/null

files=$(git show --pretty="" --name-only HEAD | grep -v 'tools/testing/selftests/net/')
HEAD=$(git rev-parse HEAD)

if [ -z "$files" ];then
	echo "Nothing to do."
	exit 0
fi

echo "Checking the tree before the patch"
git checkout -q HEAD~
make allmodconfig
make modules_prepare -j $(nproc)

# remove line numbers, else diff will report wrong delta.
"$SMATCH_DIR"/smatch_scripts/kchecker $files 2>&1 | tr -d "[0-9]" | tee "$tmpfile_o"

# postprocess "$tmpfile_o"

git checkout -q $HEAD
make oldconfig
"$SMATCH_DIR"/smatch_scripts/kchecker $files 2>&1 | tr -d "[0-9]" | tee "$tmpfile_n"
postprocess "$tmpfile_n"

make mrproper > /dev/null

if diff -u "$tmpfile_o" "$tmpfile_n" ; then
	ls -l "$tmpfile_o" "$tmpfile_n"
	echo "No new smatch warnings for $(git log -1 --oneline $HEAD)"
	exit 0
fi

echo "New smatch warnings for $(git log -1 --oneline $HEAD)"
exit 1
