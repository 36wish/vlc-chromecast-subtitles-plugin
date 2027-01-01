#!/bin/bash
# Downloads and prepares what build.sh needs, in deps/: the VLC 3.0.24 and protobuf
# 3.21.12 sources, and libvlccore.dll from VideoLAN's own Windows package to link with.
# Run it once. See README.md for the tools to install first.
set -euo pipefail
D=$(cd "$(dirname "$0")" && pwd)/deps; X=x86_64-w64-mingw32; J=$(nproc); mkdir -p "$D"; cd "$D"
fetch() { # FILE SHA256 URL...
    local f=$1 h=$2 u; shift 2
    for u in "$@"; do
        if [ -f "$f" ] && echo "$h  $f" | sha256sum -c --status; then return; fi
        echo "downloading $u"; curl -fsSL --retry 2 -o "$f" "$u" || true
    done
    echo "$h  $f" | sha256sum -c --quiet
}
fetch vlc.tar.xz e7cab503d1d7d5849b89d2cf0e1ee60d0ef6d012407791b644b9cfc0cc225fdf \
    https://download.videolan.org/pub/videolan/vlc/3.0.24/vlc-3.0.24.tar.xz \
    http://archive.ubuntu.com/ubuntu/pool/universe/v/vlc/vlc_3.0.24.orig.tar.xz &
fetch protobuf.tar.gz 930c2c3b5ecc6c9c12615cf5ad93f1cd6e12d0aba862b572e076259970ac3a53 \
    https://github.com/protocolbuffers/protobuf/archive/refs/tags/v3.21.12.tar.gz \
    http://archive.ubuntu.com/ubuntu/pool/main/p/protobuf/protobuf_3.21.12.orig.tar.gz &
fetch libvlc.zip 3da3f37ee2b2b10e5c788d830a3b513658c36521ea1b0f966ed86eb69f41ef3c \
    https://api.nuget.org/v3-flatcontainer/videolan.libvlc.windows/3.0.24/videolan.libvlc.windows.3.0.24.nupkg &
for j in $(jobs -p); do wait "$j"; done
[ -d vlc ] || { mkdir vlc.tmp; tar xf vlc.tar.xz -C vlc.tmp --strip-components=1; mv vlc.tmp vlc; }
[ -d protobuf ] || { mkdir protobuf.tmp; tar xf protobuf.tar.gz -C protobuf.tmp --strip-components=1; mv protobuf.tmp protobuf; }
unzip -jqo libvlc.zip build/x64/libvlccore.dll

# The static protobuf library for Windows. It has to be the same version as protoc.
protoc --version | grep -q ' 3\.21\.12$' || { echo "protoc 3.21.12 is needed, this is: $(protoc --version)"; exit 1; }
cmake -S protobuf -B protobuf-build -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=x86_64 \
    -DCMAKE_C_COMPILER=$X-gcc-posix -DCMAKE_CXX_COMPILER=$X-g++-posix -DCMAKE_BUILD_TYPE=Release \
    -Dprotobuf_BUILD_TESTS=OFF -Dprotobuf_BUILD_PROTOC_BINARIES=OFF -Dprotobuf_WITH_ZLIB=OFF \
    -Dprotobuf_BUILD_SHARED_LIBS=OFF -DCMAKE_CXX_FLAGS=-D_WIN32_WINNT=0x0502 >protobuf.log
make -C protobuf-build -j"$J" libprotobuf-lite >>protobuf.log

# Only config.h and the compat library of VLC are used, so every optional library is off.
mkdir -p vlc-build; cd vlc-build
OFF=; for o in nls lua avcodec avformat swscale postproc a52 xcb alsa qt skins2 mad libgcrypt gnutls chromecast \
    dbus freetype vlc static libass update-check d3d11va directx; do OFF="$OFF --disable-$o"; done
[ -f config.h ] || PKG_CONFIG_LIBDIR=/nonexistent ../vlc/configure --host=$X CC=$X-gcc-posix CXX=$X-g++-posix \
    CPPFLAGS="-D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700" $OFF >../vlc.log
make -C compat -j"$J" >>../vlc.log
echo "ready: now run ./build.sh"
