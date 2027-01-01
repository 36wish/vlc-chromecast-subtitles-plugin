#!/bin/bash
# Downloads and prepares what build.sh needs, in deps/: deps.sh windows|linux|mac|source
#   windows: on Linux, with mingw-w64, for 32-bit and 64-bit VLC
#   linux:   on Linux, for x86-64 and ARM64. Run it where the oldest glibc is that should work:
#            linux.sh does that, in Ubuntu 20.04.
#   source:  only the source of VLC, which package.sh needs
#   mac:     on a Mac with Xcode's command line tools, for Intel and Apple silicon
# The versions are in versions.sh. Run it once, and again after changing versions.sh.
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); . "$R/versions.sh"; V=$VLC_VERSION B=$PROTOBUF_VERSION L=$LIBVLC_VERSION
T=${1:-windows}; D=$R/deps; J=$(getconf _NPROCESSORS_ONLN); mkdir -p "$D"; cd "$D"
sha() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
fetch() { # FILE SHA256 URL...
    local f=$1 h=$2 u; shift 2
    for u in "$@"; do
        if [ -f "$f" ] && [ "$(sha "$f")" = "$h" ]; then return; fi
        echo "downloading $u"; curl -fsSL --retry 2 -o "$f" "$u" || true
    done
    [ -f "$f" ] && [ "$(sha "$f")" = "$h" ] && return
    echo "$f: could not be downloaded, or its SHA-256 is not the one in versions.sh"; return 1
}
unpack() { [ -d "$2" ] || { rm -rf "$2.tmp"; mkdir "$2.tmp"; tar xf "$1" -C "$2.tmp" --strip-components=1; mv "$2.tmp" "$2"; }; }

pids=()
fetch vlc-$V.tar.xz $VLC_SHA256 \
    https://download.videolan.org/pub/videolan/vlc/$V/vlc-$V.tar.xz \
    http://archive.ubuntu.com/ubuntu/pool/universe/v/vlc/vlc_$V.orig.tar.xz & pids+=($!)
fetch protobuf-$B.tar.gz $PROTOBUF_SHA256 \
    https://github.com/protocolbuffers/protobuf/archive/refs/tags/v$B.tar.gz \
    http://archive.ubuntu.com/ubuntu/pool/main/p/protobuf/protobuf_$B.orig.tar.gz & pids+=($!)
if [ $T = source ]; then wait ${pids[0]}; unpack vlc-$V.tar.xz vlc-$V; exit; fi
if [ $T = windows ]; then
    fetch libvlc-$L.zip $LIBVLC_SHA256 \
        https://api.nuget.org/v3-flatcontainer/videolan.libvlc.windows/$L/videolan.libvlc.windows.$L.nupkg & pids+=($!)
fi
for p in "${pids[@]}"; do wait $p; done
unpack vlc-$V.tar.xz vlc-$V; unpack protobuf-$B.tar.gz protobuf-$B

prepare() { # FOLDER_IN_DEPS HOST CC CXX CPPFLAGS CMAKE_OPTION...
    local P=$D/$1 host=$2 cc=$3 cxx=$4 flags=$5 OFF= o; shift 5
    mkdir -p "$P/vlc-$V"; cd "$P"
    # The static protobuf library
    cmake -S ../protobuf-$B -B protobuf-$B -DCMAKE_C_COMPILER=$cc -DCMAKE_CXX_COMPILER=$cxx -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DCMAKE_CXX_VISIBILITY_PRESET=hidden -Dprotobuf_BUILD_TESTS=OFF \
        -Dprotobuf_BUILD_PROTOC_BINARIES=OFF -Dprotobuf_WITH_ZLIB=OFF -Dprotobuf_BUILD_SHARED_LIBS=OFF \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_CXX_FLAGS="$flags" "$@" >protobuf.log 2>&1
    make -C protobuf-$B -j"$J" libprotobuf-lite >>protobuf.log 2>&1

    # Only config.h and the compat library of VLC are used, so every optional library is off.
    for o in nls lua avcodec avformat swscale postproc a52 xcb alsa pulse qt skins2 mad libgcrypt gnutls chromecast \
        dbus freetype vlc static libass update-check d3d11va directx wayland udev vdpau libva sparkle macosx; do OFF="$OFF --disable-$o"; done
    cd vlc-$V
    [ -f config.h ] || PKG_CONFIG_LIBDIR=/nonexistent ../../vlc-$V/configure $host CC="$cc" CXX="$cxx" CPPFLAGS="$flags" $OFF >../vlc.log 2>&1
    make -C compat -j"$J" >>../vlc.log 2>&1
}
pids=()
case $T in
windows)
    for a in "x86_64 x64" "i686 x86"; do set -- $a; X=$1-w64-mingw32
        mkdir -p $1/vlc-$V; unzip -jqo libvlc-$L.zip "build/$2/libvlccore.dll" -d $1/vlc-$V
        prepare $1 --host=$X $X-gcc-posix $X-g++-posix "-D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700" \
            -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=$1 & pids+=($!)
    done;;
linux)
    for a in x86_64 aarch64; do X=$a-linux-gnu
        prepare linux-$a --host=$X $X-gcc $X-g++ "" -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=$a & pids+=($!)
    done;;
mac)
    # one after the other, because both architectures of protobuf are built at once
    export MACOSX_DEPLOYMENT_TARGET=$MAC_MINIMUM
    prepare mac "" clang clang++ "" "-DCMAKE_OSX_ARCHITECTURES=x86_64;arm64" -DCMAKE_OSX_DEPLOYMENT_TARGET=$MAC_MINIMUM & pids+=($!);;
*) echo "deps.sh windows|linux|mac|source"; exit 1;;
esac
for p in "${pids[@]}"; do wait $p || { echo "failed: see the .log files in the folders of deps/"; tail -5 "$D"/*/*.log; exit 1; }; done
echo "ready: now run ./build.sh $T"
