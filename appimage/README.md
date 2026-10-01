# mMassX AppImage

Builds a single-file `mMassX-<version>-x86_64.AppImage` from the same
sources and patch series as the Debian package.

    appimage/build.sh        # needs docker; output lands in build/

## How it works

- `build.sh` runs `build-in-container.sh` inside `debian:bookworm`. Debian 12
  is deliberate: its glibc is old enough for most current distributions, and
  its `python3-wxgtk4.0`, numpy and pandas are what the `.deb` depends on.
- The script applies `debian/patches/series`, builds the `calculations` C
  extension, copies the runtime package closure into an AppDir, drops the
  libraries on the AppImage community exclude list (the host provides
  those), and packs it with appimagetool.
- `AppRun` points Python and GTK at the bundle. It also makes relative file
  arguments absolute, because `mmass.py` must run from its own directory.

## Workarounds worth knowing

- Several embedded GTK images carry a bad sRGB profile; libpng warns and wx
  shows it as a popup at startup. The build strips the `iCCP` chunk from the
  base64 blobs in `gui/images_lib_gtk.py` (pixels unchanged).
- A shim `usr/bin/xdg-open` restores the host `LD_LIBRARY_PATH`, so links and
  the user guide open with host tools instead of the bundled libraries.
- `AppRun` runs host tools (`mktemp`, `sed`) before setting
  `LD_LIBRARY_PATH`; the bundled libraries are older than the host's.

## Status

Tested only on Ubuntu 26.04 (Wayland): launches, UI renders without
warnings, and the C extension, numpy, pandas and wx work in the bundle.
Not yet tested: opening data files, other distributions, X11, the
`xdg-open` shim, and ibus/fcitx input. x86_64 only; `libstdc++` comes from
the host, so a distribution from about 2022 or newer is needed.
