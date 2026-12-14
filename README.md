# mMassX packages for Debian and Ubuntu

Ready-to-install `.deb` packages of [mMassX](https://github.com/SCIENCE-OPEN/mmassx),
the open source mass spectrometry tool.

## Install

Download the file for your system from the
[latest release](https://github.com/katalystnord/mmassx-debian/releases/latest)
and install it with apt, which also installs what it needs:

    sudo apt install ./mmassx_6.1.0-1~debian13_amd64.deb

| File ends in | For |
|---|---|
| `~debian13_amd64.deb` | Debian 13 (trixie) |
| `~ubuntu24.04_amd64.deb` | Ubuntu 24.04 LTS |
| `~ubuntu26.04_amd64.deb` | Ubuntu 26.04 LTS |

Then start it from the applications menu, or run `mmassx`.

The compound library for Compounds Search starts empty. Upstream's library is
data from the Human Metabolome Database (HMDB), whose licence (CC BY-NC 4.0)
does not allow it in these packages. You can import a library in Compounds
Search, or build one from HMDB yourself with upstream's `datasets/` scripts.
For other Linux distributions, use the AppImage from the
[mMassX releases](https://github.com/SCIENCE-OPEN/mmassx/releases).

## How the packages are made

This repository holds only the packaging: `debian/` and two scripts. The
program itself comes from the upstream repository.

Once a day, [the workflow](.github/workflows/build-deb.yml) looks for a new
release tag of SCIENCE-OPEN/mmassx. For a new tag it, for each distribution:

1. builds the package in a clean container of that distribution
   (`build-deb.sh`), running the upstream test suite;
2. installs it with apt on another clean container and starts mMassX on a
   virtual screen (`test-deb.sh`);

and only when all of them pass, publishes the packages as a release here,
named after the upstream tag.

To try the packaging against an upstream branch or commit, run the workflow
by hand (Actions, "Build .deb packages", Run workflow) and give the ref. Such
builds are kept as workflow artifacts and never published.

To add a distribution, add its container image to both `matrix.image` lists
in the workflow and a row to the tables here and in the release notes.

To build locally (Docker):

    git clone https://github.com/SCIENCE-OPEN/mmassx upstream
    docker run --rm -v "$PWD":/w -w /w debian:trixie \
        sh build-deb.sh upstream 6.1.0 out

## License

The packaging is under the same license as mMassX, GPL-3.0-or-later
(see `debian/copyright`).
