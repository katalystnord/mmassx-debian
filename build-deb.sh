#!/bin/sh
# Build the mmassx .deb for the distribution this runs on.
#
# Run as root inside a Debian or Ubuntu container:
#   build-deb.sh SOURCE_DIR UPSTREAM_VERSION OUT_DIR
#
# SOURCE_DIR is an upstream checkout (a tag of SCIENCE-OPEN/mmassx). This
# copies debian/ from this repository into it, writes a changelog entry for
# UPSTREAM_VERSION and this distribution, installs the build dependencies,
# builds the binary package (running the test suite) and copies the .deb to
# OUT_DIR.
set -eu

src=$(realpath "$1")
upstream_version=$2
out=$(realpath -m "$3")
here=$(dirname "$(realpath "$0")")

. /etc/os-release
case "$ID" in
    debian) suffix="debian${VERSION_ID}" ;;
    ubuntu) suffix="ubuntu${VERSION_ID}" ;;
    *) echo "unsupported distribution: $ID" >&2; exit 1 ;;
esac
codename=${VERSION_CODENAME}
version="${upstream_version}-1~${suffix}"

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    build-essential debhelper dpkg-dev fakeroot >/dev/null

rm -rf "$src/debian"
cp -a "$here/debian" "$src/debian"
# Files-Excluded in debian/copyright: the Windows-only prebuilt
# extension, the HMDB compound library (CC BY-NC) and the User Guide PDF
# (no source)
rm -f "$src/mspy/calculations.pyd" "$src/configs/compounds.xml" "$src/User Guide.pdf"

# A changelog entry for this build, on top of the packaging history
{
    printf 'mmassx (%s) %s; urgency=medium\n\n' "$version" "$codename"
    printf '  * Automatic build of upstream %s for %s %s.\n\n' \
        "$upstream_version" "$NAME" "$VERSION_ID"
    printf ' -- %s  %s\n\n' "$(sed -n 's/^Maintainer: //p' "$src/debian/control")" \
        "$(date -R)"
    cat "$here/debian/changelog"
} > "$src/debian/changelog"

cd "$src"
apt-get satisfy -y -qq --no-install-recommends \
    "$(sed -n '/^Build-Depends:/,/^[A-Z][A-Za-z-]*:/p' debian/control \
       | sed '$d; s/^Build-Depends://; s/<[^>]*>//g' | tr -d '\n' \
       | sed 's/,[[:space:]]*$//')" >/dev/null

dpkg-buildpackage -b -us -uc

mkdir -p "$out"
cp ../mmassx_"${version}"_*.deb "$out/"
ls -l "$out"
