#!/usr/bin/env bash
set -e
# release of 4.4
SHALLOW_DATE_OPT="--shallow-since='Sun Jan 10 15:01:32 2016'"
if [ ! -f linux.tar.gz ] && [ ! -s linux.tar.gz ]; then
	git clone "$SHALLOW_DATE_OPT" https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
	git -C linux remote add cip https://gitlab.com/cip-project/cip-kernel/linux-cip.git
else
	tar -xzf linux.tar.gz
	rm -rf linux.tar.gz
	git -C linux fetch "$SHALLOW_DATE_OPT" -ap origin
fi
git -C linux fetch "$SHALLOW_DATE_OPT" -ap cip

