#!/bin/sh

set -e
if [ ! -d  /linux ]; then
	git clone https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
	git -C linux remote add cip https://gitlab.com/cip-project/cip-kernel/linux-cip.git
	git -C linux fetch -ap cip
else
	git config --global --add safe.directory /linux
fi
cd /src
git config --global --add safe.directory /src
echo "execute:" "$@"
exec "$@"
