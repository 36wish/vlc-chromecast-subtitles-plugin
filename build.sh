#!/bin/bash
# Builds the plugin for 64-bit and 32-bit Windows VLC 3.0:
#   out/64-bit/libcast_subtitles_plugin.dll and out/32-bit/libcast_subtitles_plugin.dll
# Run deps.sh once before.
set -e
R=$(cd "$(dirname "$0")" && pwd); S=$R/src; . "$R/versions.sh"

build() { # PLATFORM BITS LINKER_FLAGS
    local X=$1-w64-mingw32 D=$R/deps/$1/vlc-$VLC_VERSION O=$R/out/obj-$1 f p pids=()
    [ -f "$D/compat/.libs/libcompat.a" ] || { echo "run ./deps.sh first"; return 1; }
    rm -rf "$O"; mkdir -p "$O/pb" "$R/out/$2-bit"
    # _WIN32_WINNT as in VideoLAN's own builds: a higher value changes struct pollfd, which is shared with libvlccore
    local F="-O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-cast-function-type -D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700 -DUNICODE -D_UNICODE -D__USE_MINGW_ANSI_STDIO=1 -DHAVE_CONFIG_H -D__PLUGIN__ -DNDEBUG -DMODULE_STRING=\"cast_subtitles\" -I$D -I$R/deps/vlc-$VLC_VERSION/include -I$O/pb -I$R/deps/protobuf-$PROTOBUF_VERSION/src -fvisibility=hidden -ffile-prefix-map=$R=."
    protoc --cpp_out="$O/pb" -I"$S/chromecast" "$S/chromecast/cast_channel.proto"
    for f in "$S"/transcode/*.c "$S"/json/json.c; do $X-gcc-posix $F -std=gnu11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
    for f in "$S"/chromecast/*.cpp "$O"/pb/*.cc; do $X-g++-posix $F -std=gnu++11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
    for p in "${pids[@]}"; do wait $p || return 1; done
    printf '#define VERSION_NUMBERS %s,0,0\n#define VERSION_TEXT "%s"\n' "${PLUGIN_VERSION/./,}" "$PLUGIN_VERSION" > "$O/version.h"
    $X-windres -I"$O" "$S/plugin.rc" "$O/rc.o" || return 1
    $X-g++-posix -shared -static -Wl,--nxcompat,--dynamicbase$3 -Wl,--exclude-all-symbols -o "$O/debug.dll" "$O"/*.o "$R/deps/$1/protobuf-$PROTOBUF_VERSION/libprotobuf-lite.a" "$D/libvlccore.dll" "$D/compat/.libs/libcompat.a" -lws2_32 -liphlpapi || return 1
    $X-strip "$O/debug.dll" -o "$R/out/$2-bit/libcast_subtitles_plugin.dll" || return 1
    echo "built out/$2-bit/libcast_subtitles_plugin.dll"
}
build x86_64 64 ,--high-entropy-va
build i686 32
