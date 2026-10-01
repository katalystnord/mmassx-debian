#!/bin/sh
# Build an mMassX AppImage inside a Debian 12 container.
#
# Debian 12 (bookworm) is deliberate: its glibc (2.36) is old enough that
# the result runs on most current distributions, and its python3-wxgtk4.0,
# python3-numpy and python3-pandas are the same packages the .deb depends on.
#
# Usage: appimage/build.sh        (output lands in build/)
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$repo/build"

exec docker run --rm \
    -v "$repo:/src:ro" \
    -v "$repo/build:/out" \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
    debian:bookworm \
    sh /src/appimage/build-in-container.sh
