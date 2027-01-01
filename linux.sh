#!/bin/bash
# Builds the Linux plugin in an Ubuntu 20.04 container: its glibc 2.31 is old enough for the
# plugin to load on that and anything newer. Needs Docker.
set -e
cd "$(dirname "$0")"; . ./versions.sh
docker run --rm -v "$PWD:/plugin" -w /plugin -e OWNER="$(id -u):$(id -g)" ${DOCKER_OPTIONS:-} "$LINUX_IMAGE" bash -c '
    export DEBIAN_FRONTEND=noninteractive; apt-get -qq update
    apt-get -qq install -y --no-install-recommends gcc g++ gcc-aarch64-linux-gnu g++-aarch64-linux-gnu libc6-dev-arm64-cross \
        make cmake pkg-config flex bison gettext curl ca-certificates xz-utils >/dev/null 2>&1
    ./deps.sh linux && ./build.sh linux; r=$?; chown -R $OWNER deps out; exit $r'
