#!/bin/sh

set -e
set -x
git clone https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
git -C linux remote add cip https://gitlab.com/cip-project/cip-kernel/linux-cip.git
git -C linux fetch -ap cip
cd /src
echo "execute:" "$@"
exec "$@"
