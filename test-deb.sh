#!/bin/sh
# Install the mmassx .deb on a clean system, the way a user would, and
# check that mMassX starts and keeps running.
#
# Run as root in a fresh container of the distribution the .deb was built for:
#   test-deb.sh path/to/mmassx_*.deb
set -eu

deb=$(realpath "$1")

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
# apt resolves the package's dependencies from the distribution
apt-get install -y -qq --no-install-recommends "$deb" xvfb xauth >/dev/null
. /etc/os-release
echo "installed $(dpkg-query -W -f '${Package} ${Version}' mmassx) on $PRETTY_NAME"

# The C extension loads with the distribution's Python
(cd /usr/lib/mmassx && python3 -c 'import mspy.calculations')

# Upstream's HMDB compound library (CC BY-NC) must not be in the package:
# the shipped library has no compounds
if grep -q '<compound ' /usr/lib/mmassx/configs/compounds.xml; then
    echo "FAIL: the package contains a compound library"
    exit 1
fi

# Help > User's Guide needs the PDF next to the configs folder
test -f "/usr/lib/mmassx/User Guide.pdf" || { echo "FAIL: User Guide.pdf missing"; exit 1; }

work=$(mktemp -d)
mkdir "$work/home"
set +e
HOME=$work/home timeout 20 xvfb-run -a mmassx > "$work/log.txt" 2>&1
rc=$?
set -e
cat "$work/log.txt"

if [ "$rc" -ne 124 ]; then
    echo "FAIL: mMassX exited with status $rc within 20 s"
    exit 1
fi
if grep -q 'Traceback' "$work/log.txt"; then
    echo "FAIL: Python traceback"
    exit 1
fi
test -f "$work/home/.mmass/compounds.xml" || { echo "FAIL: ~/.mmass not set up"; exit 1; }
echo "install test ok: still running after 20 s, ~/.mmass set up"
