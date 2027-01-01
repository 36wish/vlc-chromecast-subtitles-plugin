#!/bin/bash
# prepare.sh VLC_VERSION...: gets what run.sh needs, in tests/work: VideoLAN's own VLC files
# of these versions (32-bit and 64-bit), the plugin from out/, test videos and a Wine
# folder. Run it again after each build. Needs deps.sh and build.sh to have run.
set -euo pipefail
T=$(cd "$(dirname "$0")" && pwd); R=$T/..; . "$R/versions.sh"; mkdir -p "$T/work/vlc"; cd "$T/work"
[ -f media/mpeg2.mkv ] || python3 "$T/media.py"
[ -f certs/key.pem ] || { mkdir -p certs; openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=127.0.0.1 \
    -keyout certs/key.pem -out certs/cert.pem 2>/dev/null; }

get() { # VERSION
    [ -d "vlc/$1" ] && return
    curl -fsS --retry 3 -o "$1.zip" "https://api.nuget.org/v3-flatcontainer/videolan.libvlc.windows/$1/videolan.libvlc.windows.$1.nupkg"
    unzip -q "$1.zip" 'build/x64/*' 'build/x86/*' -d "$1.tmp"; rm "$1.zip"; mv "$1.tmp/build" "vlc/$1"; rm -r "$1.tmp"
}
# 3.0.20 is the last of these packages with the x264 encoder, which the normal VLC has
pids=(); for v in $(printf '%s\n' 3.0.20 "$@" | sort -u); do get $v & pids+=($!); done; for p in "${pids[@]}"; do wait $p; done
for v in "$@"; do for a in x64 x86; do
    [ -f vlc/$v/$a/plugins/codec/libx264_plugin.dll ] || cp vlc/3.0.20/$a/plugins/codec/libx264_plugin.dll vlc/$v/$a/plugins/codec/
done; done

for a in "x86_64 x64 64" "i686 x86 32"; do set -- $a
    d=$R/deps/$1/vlc-$VLC_VERSION; l=vlc/3.0.20/$2
    $1-w64-mingw32-gcc-posix -O2 -D_WIN32_WINNT=0x0502 -DHAVE_CONFIG_H -include "$d/config.h" -I"$R/deps/vlc-$VLC_VERSION/include" -I"$d/include" \
        -std=gnu11 -w "$T/play.c" -o play-$2.exe $l/libvlc.dll $l/libvlccore.dll "$d/compat/.libs/libcompat.a" -lws2_32
    for v in vlc/*/; do cp play-$2.exe $v$2/play.exe; cp "$R/out/$3-bit/libcast_subtitles_plugin.dll" $v$2/plugins/stream_out/; done
done

# one Wine folder for each test that runs at the same time, as many as run.sh uses. Wine has no Arial, VLC's default font.
n=${PARALLEL:-$(($(nproc) * 3 / 4))}; n=$((n < 1 ? 1 : n > 3 ? 3 : n))
if [ ! -f wine$n/ready ]; then
    rm -rf wine?
    env -i PATH=/usr/bin:/bin HOME="$HOME" WINEPREFIX="$PWD/wine0" WINEDEBUG=-all WINEDLLOVERRIDES=mscoree,mshtml= wine wineboot -i >/dev/null 2>&1
    env -i PATH=/usr/bin:/bin WINEPREFIX="$PWD/wine0" wineserver -w
    for f in arial arialbd; do cp /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf wine0/drive_c/windows/Fonts/$f.ttf; done
    for i in $(seq 2 $n); do cp -a wine0 wine$i; touch wine$i/ready; done; mv wine0 wine1; touch wine1/ready
fi
echo "ready: now run tests/run.sh"
