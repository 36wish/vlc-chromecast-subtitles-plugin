#!/bin/bash
# Downloads and prepares what build.sh needs, in deps/: the sources of VLC and protobuf,
# and libvlccore.dll (32-bit and 64-bit) from VideoLAN's own Windows package to link with.
# The versions are in versions.sh. Run it once, and again after changing versions.sh.
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); . "$R/versions.sh"; V=$VLC_VERSION B=$PROTOBUF_VERSION L=$LIBVLC_VERSION
D=$R/deps; J=$(nproc); mkdir -p "$D"; cd "$D"
fetch() { # FILE SHA256 URL...
    local f=$1 h=$2 u; shift 2
    for u in "$@"; do
        if [ -f "$f" ] && echo "$h  $f" | sha256sum -c --status; then return; fi
        echo "downloading $u"; curl -fsSL --retry 2 -o "$f" "$u" || true
    done
    echo "$h  $f" | sha256sum -c --status && return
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
fetch libvlc-$L.zip $LIBVLC_SHA256 \
    https://api.nuget.org/v3-flatcontainer/videolan.libvlc.windows/$L/videolan.libvlc.windows.$L.nupkg & pids+=($!)
for p in "${pids[@]}"; do wait $p; done
unpack vlc-$V.tar.xz vlc-$V; unpack protobuf-$B.tar.gz protobuf-$B
[ "$(protoc --version)" = "libprotoc $B" ] || { echo "protoc $B is needed, this is: $(protoc --version)"; exit 1; }

prepare() { # PLATFORM FOLDER_IN_PACKAGE: fills deps/PLATFORM
    local X=$1-w64-mingw32 P=$D/$1 OFF= o
    mkdir -p "$P/vlc-$V"; cd "$P"
    unzip -jqo ../libvlc-$L.zip "build/$2/libvlccore.dll" -d vlc-$V

    # The static protobuf library for Windows. It has to be the same version as protoc.
    cmake -S ../protobuf-$B -B protobuf-$B -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=$1 \
        -DCMAKE_C_COMPILER=$X-gcc-posix -DCMAKE_CXX_COMPILER=$X-g++-posix -DCMAKE_BUILD_TYPE=Release \
        -Dprotobuf_BUILD_TESTS=OFF -Dprotobuf_BUILD_PROTOC_BINARIES=OFF -Dprotobuf_WITH_ZLIB=OFF \
        -Dprotobuf_BUILD_SHARED_LIBS=OFF -DCMAKE_CXX_FLAGS=-D_WIN32_WINNT=0x0502 >protobuf.log 2>&1
    make -C protobuf-$B -j"$J" libprotobuf-lite >>protobuf.log 2>&1

    # Only config.h and the compat library of VLC are used, so every optional library is off.
    for o in nls lua avcodec avformat swscale postproc a52 xcb alsa qt skins2 mad libgcrypt gnutls chromecast \
        dbus freetype vlc static libass update-check d3d11va directx; do OFF="$OFF --disable-$o"; done
    cd vlc-$V
    [ -f config.h ] || PKG_CONFIG_LIBDIR=/nonexistent ../../vlc-$V/configure --host=$X CC=$X-gcc-posix CXX=$X-g++-posix \
        CPPFLAGS="-D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700" $OFF >../vlc.log 2>&1
    make -C compat -j"$J" >>../vlc.log 2>&1
}
prepare x86_64 x64 & a=$!
prepare i686 x86 & b=$!
wait $a && wait $b || { echo "failed: see the .log files in deps/x86_64 and deps/i686"; exit 1; }
echo "ready: now run ./build.sh"
