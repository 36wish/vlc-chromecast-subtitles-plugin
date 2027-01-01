#!/bin/bash
# Builds out/libcast_subtitles_plugin.dll for 64-bit Windows VLC 3.0. Run deps.sh once before.
set -e
R=$(cd "$(dirname "$0")" && pwd); S=$R/src; D=$R/deps; O=$R/out/obj; X=x86_64-w64-mingw32
[ -f "$D/vlc-build/compat/.libs/libcompat.a" ] || { echo "run ./deps.sh first"; exit 1; }
rm -rf "$O"; mkdir -p "$O/pb"
# _WIN32_WINNT as in VideoLAN's own builds: a higher value changes struct pollfd, which is shared with libvlccore
F="-O2 -g -Wall -Wextra -Wno-unused-parameter -Wno-cast-function-type -D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700 -DUNICODE -D_UNICODE -D__USE_MINGW_ANSI_STDIO=1 -DHAVE_CONFIG_H -D__PLUGIN__ -DNDEBUG -DMODULE_STRING=\"cast_subtitles\" -I$D/vlc-build -I$D/vlc/include -I$O/pb -I$D/protobuf/src -fvisibility=hidden -ffile-prefix-map=$R=."
protoc --cpp_out="$O/pb" -I"$S/chromecast" "$S/chromecast/cast_channel.proto"
pids=()
for f in "$S"/transcode/*.c "$S"/json/json.c; do $X-gcc-posix $F -std=gnu11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
for f in "$S"/chromecast/*.cpp "$O"/pb/*.cc; do $X-g++-posix $F -std=gnu++11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
for p in "${pids[@]}"; do wait $p; done
$X-windres "$S/plugin.rc" "$O/rc.o"
$X-g++-posix -shared -static -Wl,--nxcompat,--dynamicbase,--high-entropy-va -Wl,--exclude-all-symbols -o "$O/debug.dll" "$O"/*.o "$D/protobuf-build/libprotobuf-lite.a" "$D/libvlccore.dll" "$D/vlc-build/compat/.libs/libcompat.a" -lws2_32 -liphlpapi
$X-strip "$O/debug.dll" -o "$R/out/libcast_subtitles_plugin.dll"
echo "built out/libcast_subtitles_plugin.dll"
