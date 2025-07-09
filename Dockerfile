FROM debian:trixie-slim

RUN     apt-get update && apt-get upgrade -y && \
        apt-get install -y git python3-kconfiglib build-essential bison flex
RUN     mkdir -p /src

COPY    ./scripts/ci/entrypoint.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
