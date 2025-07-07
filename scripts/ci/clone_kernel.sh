#!/usr/bin/env bash
set -e
if [ ! -f linux.tar.gz ] || [ -s linux.tar.gz ]; then
	git clone https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
	git -C linux remote add cip https://gitlab.com/cip-project/cip-kernel/linux-cip.git
else
	tar -xzf linux.tar.gz
	git -C linux fetch -ap origin
fi
git -C linux fetch -ap cip

