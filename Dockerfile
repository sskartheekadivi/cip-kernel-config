FROM debian:trixie-slim

RUN     apt-get update && apt-get upgrade -y && \
        apt-get install -y git python3-kconfiglib build-essential make bison flex
RUN	git clone https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git && \
        git -C linux remote add cip https://gitlab.com/cip-project/cip-kernel/linux-cip.git && \
	git -C linux fetch -ap cip

RUN     mkdir -p /src

COPY    . /src

ENTRYPOINT /bin/bash
