#!/bin/sh
# Runs inside debian:bookworm (see build.sh). Assembles an AppDir from the
# same Debian packages the .deb depends on, then packs it with appimagetool.
set -eu

export DEBIAN_FRONTEND=noninteractive
APPDIR=/build/AppDir
USR=$APPDIR/usr

apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    ca-certificates curl patch gcc python3-dev python3-setuptools file squashfs-tools desktop-file-utils \
    python3 python3-wxgtk4.0 python3-numpy python3-pandas python3-joblib python3-distro \
    libglib2.0-bin libgdk-pixbuf2.0-bin librsvg2-common shared-mime-info \
    adwaita-icon-theme dconf-gsettings-backend

# Source: working tree plus the same quilt series the .deb applies.
mkdir -p /build && cp -a /src /build/src && cd /build/src
rm -rf build appimage .git
for p in $(cat debian/patches/series); do patch -p1 -s < "debian/patches/$p"; done
(cd mspy && python3 setup.py -q build_ext --inplace && rm -rf build)

# Dependency closure of the runtime packages, minus what the host must
# provide (libc and friends; the exclude list below handles the libraries).
roots="python3 python3-wxgtk4.0 python3-numpy python3-pandas python3-joblib python3-distro \
    librsvg2-common shared-mime-info adwaita-icon-theme dconf-gsettings-backend libgdk-pixbuf2.0-bin"
pkgs=$(apt-cache depends --recurse --no-recommends --no-suggests --no-conflicts \
    --no-breaks --no-replaces --no-enhances $roots | grep '^\w' | sort -u)
for p in $pkgs; do
    dpkg -s "$p" >/dev/null 2>&1 || continue
    case $p in
        libc6|libc-bin|dpkg|debconf|perl-base|base-files|tzdata) continue ;;
    esac
    dpkg -L "$p" | while read -r f; do
        case $f in /usr/*) ;; *) continue ;; esac
        case $f in /usr/share/doc/*|/usr/share/man/*|/usr/share/locale/*|/usr/share/lintian/*|/usr/include/*) continue ;; esac
        if [ -f "$f" ] || [ -L "$f" ]; then
            mkdir -p "$APPDIR$(dirname "$f")"
            cp -a "$f" "$APPDIR$f"
        fi
    done
done

# The application itself, laid out like the .deb: /usr/lib/mmassx.
mkdir -p "$USR/lib/mmassx"
cp -a mmass.py mspy gui configs readme.md changelog.md license.txt "$USR/lib/mmassx/"
rm -rf "$USR/lib/mmassx/gui/images/msw" "$USR/lib/mmassx/gui/images/mac"

# Some GTK images embed a bad sRGB profile; libpng warns about it and wx
# turns the warning into a popup at startup. The app loads its images from
# the base64 blobs in images_lib_gtk.py, so drop the iCCP chunk from those
# (pixel data is untouched).
python3 - "$USR/lib/mmassx/gui/images_lib_gtk.py" <<'PY'
import base64, re, struct, sys

def strip_iccp(d):
    out, i = [d[:8]], 8
    while i < len(d):
        n = struct.unpack('>I', d[i:i+4])[0]
        if d[i+4:i+8] != b'iCCP':
            out.append(d[i:i+12+n])
        i += 12 + n
    return b''.join(out)

def fix(m):
    d = base64.b64decode(''.join(re.findall(r"b'([^']*)'", m.group(2))))
    if b'iCCP' not in d:
        return m.group(0)
    enc = base64.b64encode(strip_iccp(d)).decode()
    lines = [enc[i:i+76] for i in range(0, len(enc), 76)]
    body = '\n'.join("    b'%s'" % l for l in lines)
    return '%s = PyEmbeddedImage(\n%s\n)' % (m.group(1), body)

path = sys.argv[1]
src = open(path).read()
new = re.sub(r"^(\w+) = PyEmbeddedImage\(\n((?:\s+b'[^']*'\n?)+)\)", fix, src, flags=re.M)
assert new != src
open(path, 'w').write(new)
PY

# Generated data the packages normally build in postinst/triggers.
glib-compile-schemas "$USR/share/glib-2.0/schemas"
# The loader cache is written by a package trigger, so dpkg -L misses it.
# It keeps /usr/ paths; AppRun rewrites them to the mount point at runtime.
pixbuf=lib/x86_64-linux-gnu/gdk-pixbuf-2.0/2.10.0
cp /usr/$pixbuf/loaders.cache "$USR/$pixbuf/loaders.cache"

# Libraries the host is expected to provide (AppImage community exclude list).
curl -fsSL https://raw.githubusercontent.com/AppImageCommunity/pkg2appimage/master/excludelist \
    | sed 's/#.*//' | awk 'NF{print $1}' > /build/excludelist
while read -r lib; do
    find "$USR/lib" -name "$lib" -print -delete
done < /build/excludelist | sed 's/^/excluded: /'

# Trim.
find "$USR" -name __pycache__ -type d -prune -exec rm -rf {} +
rm -rf "$USR/lib/python3.11/test" "$USR/lib/python3/dist-packages/pandas/tests" \
    "$USR/lib/python3/dist-packages/numpy/tests"

# The app opens links and the user guide through xdg-open, directly or via
# Python's webbrowser module. Those are host programs and must not see the
# bundle's libraries, so put a shim first on PATH that undoes AppRun's
# LD_LIBRARY_PATH.
cat > "$USR/bin/xdg-open" <<'SHIM'
#!/bin/sh
if [ -n "${APPIMAGE_ORIG_LD_LIBRARY_PATH:-}" ]; then
    export LD_LIBRARY_PATH=$APPIMAGE_ORIG_LD_LIBRARY_PATH
else
    unset LD_LIBRARY_PATH
fi
PATH=/usr/local/bin:/usr/bin:/bin
exec xdg-open "$@"
SHIM
chmod +x "$USR/bin/xdg-open"

# Desktop integration.
cp /src/appimage/AppRun "$APPDIR/AppRun"
chmod +x "$APPDIR/AppRun"
cp /src/debian/mmassx.desktop "$APPDIR/mmassx.desktop"
cp /src/gui/images/gtk/icon_256.png "$APPDIR/mmassx.png"
for s in 16 32 48 128 256; do
    mkdir -p "$USR/share/icons/hicolor/${s}x${s}/apps"
    cp /src/gui/images/gtk/icon_$s.png "$USR/share/icons/hicolor/${s}x${s}/apps/mmassx.png"
done
desktop-file-validate "$APPDIR/mmassx.desktop"

version=$(sed -n '1s/.*(\(.*\)).*/\1/p' /src/debian/changelog | sed 's/-[^-]*$//')
curl -fsSL -o /build/appimagetool \
    https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
chmod +x /build/appimagetool
out=/out/mMassX-$version-x86_64.AppImage
ARCH=x86_64 /build/appimagetool --appimage-extract-and-run --no-appstream "$APPDIR" "$out"
chown "${HOST_UID:-0}:${HOST_GID:-0}" "$out"
ls -lh "$out"
