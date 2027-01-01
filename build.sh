#!/bin/bash
# Builds the plugin: build.sh windows|linux|mac. Run deps.sh with the same word once before.
#   windows: out/64-bit and out/32-bit   linux: out/linux-x86_64 and out/linux-arm64   mac: out/mac
set -e
R=$(cd "$(dirname "$0")" && pwd); S=$R/src; . "$R/versions.sh"; T=${1:-windows}

compile() { # FOLDER_IN_DEPS CC CXX FLAGS: makes out/obj-FOLDER/*.o
    local D=$R/deps/$1/vlc-$VLC_VERSION cc=$2 cxx=$3 f p pids=(); O=$R/out/obj-$1
    [ -f "$D/compat/.libs/libcompat.a" ] || [ -f "$D/compat/libcompat.la" ] || { echo "run ./deps.sh $T first"; return 1; }
    rm -rf "$O"; mkdir -p "$O"
    local F="-O2 -g -Wall -Wextra -Wno-unused-parameter $4 -DHAVE_CONFIG_H -D__PLUGIN__ -DNDEBUG -DMODULE_STRING=\"cast_subtitles\" -I$D -I$R/deps/vlc-$VLC_VERSION/include -isystem $S/pb -isystem $R/deps/protobuf-$PROTOBUF_VERSION/src -fvisibility=hidden -ffile-prefix-map=$R=."
    for f in "$S"/transcode/*.c "$S"/json/json.c; do $cc $F -std=gnu11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
    for f in "$S"/chromecast/*.cpp "$S"/pb/*.cc; do $cxx $F -std=gnu++11 -c "$f" -o "$O/$(basename "$f").o" & pids+=($!); done
    for p in "${pids[@]}"; do wait $p || return 1; done
    LIBS="$R/deps/$1/protobuf-$PROTOBUF_VERSION/libprotobuf-lite.a"; COMPAT=$D/compat/.libs/libcompat.a
}

windows() { # PLATFORM BITS LINKER_FLAGS
    local X=$1-w64-mingw32 D=$R/deps/$1/vlc-$VLC_VERSION
    # _WIN32_WINNT as in VideoLAN's own builds: a higher value changes struct pollfd, which is shared with libvlccore
    compile $1 $X-gcc-posix $X-g++-posix "-Wno-cast-function-type -D_WIN32_WINNT=0x0502 -DWINVER=0x0502 -D__MSVCRT_VERSION__=0x700 -DUNICODE -D_UNICODE -D__USE_MINGW_ANSI_STDIO=1"
    printf '#define VERSION_NUMBERS %s,0,0\n#define VERSION_TEXT "%s"\n' "${PLUGIN_VERSION/./,}" "$PLUGIN_VERSION" > "$O/version.h"
    $X-windres -I"$O" "$S/plugin.rc" "$O/rc.o"
    $X-g++-posix -shared -static -Wl,--nxcompat,--dynamicbase$3 -Wl,--exclude-all-symbols -o "$O/debug.dll" "$O"/*.o "$LIBS" "$D/libvlccore.dll" "$COMPAT" -lws2_32 -liphlpapi
    mkdir -p "$R/out/$2-bit"; $X-strip "$O/debug.dll" -o "$R/out/$2-bit/libcast_subtitles_plugin.dll"
    echo "built out/$2-bit/libcast_subtitles_plugin.dll"
}

linux() { # PLATFORM NAME
    local X=$1-linux-gnu s
    compile linux-$1 $X-gcc $X-g++ "-fPIC -pthread"
    # A stand-in for libvlccore.so.9 with all the names it has, to link with. So nothing that
    # VLC doesn't have gets in, and the plugin doesn't depend on one distribution's VLC.
    for s in $(cat "$R/deps/vlc-$VLC_VERSION/src/libvlccore.sym"); do echo "void $s(void) {}"; done > "$O/core.c"
    $X-gcc -w -fno-builtin -fPIC -shared -Wl,-soname,libvlccore.so.9 -x c "$O/core.c" -o "$O/libvlccore.so"
    echo '{ global: vlc_entry*; local: *; };' > "$O/exports"
    # Debian since 13 and Ubuntu since 24.04 look for the plugin by another name. It only makes
    # a difference for 32-bit computers, so the same code answers to both.
    local aliases=(); for s in '' _copyright _license; do aliases+=("-Wl,--defsym,vlc_entry${s}__3_0_0ft64=vlc_entry${s}__3_0_0f"); done
    $X-g++ -shared -pthread -static-libstdc++ -static-libgcc -Wl,--no-undefined,--version-script="$O/exports",-z,relro,-z,now,--as-needed "${aliases[@]}" \
        -o "$O/debug.so" "$O"/*.o "$LIBS" "$COMPAT" "$O/libvlccore.so"
    mkdir -p "$R/out/linux-$2"; $X-strip "$O/debug.so" -o "$R/out/linux-$2/libcast_subtitles_plugin.so"
    echo "built out/linux-$2/libcast_subtitles_plugin.so"
    # the program that tests/run.sh plays with
    for s in $(cat "$R/deps/vlc-$VLC_VERSION/lib/libvlc.sym"); do echo "void $s(void) {}"; done | $X-gcc -w -fPIC -shared -Wl,-soname,libvlc.so.5 -x c - -o "$O/libvlc.so"
    $X-gcc -O2 -w -std=gnu11 -DHAVE_CONFIG_H -include "$R/deps/linux-$1/vlc-$VLC_VERSION/config.h" -I"$R/deps/vlc-$VLC_VERSION/include" \
        -I"$R/deps/linux-$1/vlc-$VLC_VERSION/include" "$R/tests/play.c" -o "$R/out/linux-$2/play" "$O/libvlc.so" "$O/libvlccore.so"
}

mac() {
    local a="-arch x86_64 -arch arm64 -mmacosx-version-min=$MAC_MINIMUM" s
    compile mac clang clang++ "$a"
    # The names that libvlccore has. VLC has loaded it already, so the plugin doesn't name its path.
    for s in $(cat "$R/deps/vlc-$VLC_VERSION/src/libvlccore.sym"); do echo "-Wl,-U,_$s"; done > "$O/core.txt"
    clang++ $a -bundle -Wl,-exported_symbol,'_vlc_entry*' -Wl,-dead_strip @"$O/core.txt" -o "$O/libcast_subtitles_plugin.dylib" "$O"/*.o "$LIBS"
    mkdir -p "$R/out/mac"; strip -x "$O/libcast_subtitles_plugin.dylib" -o "$R/out/mac/libcast_subtitles_plugin.dylib"
    codesign --force -s - "$R/out/mac/libcast_subtitles_plugin.dylib"  # "ad hoc": Apple silicon doesn't load code without any signature
    echo "built out/mac/libcast_subtitles_plugin.dylib"
}

case $T in
windows) windows x86_64 64 ,--high-entropy-va; windows i686 32;;
linux)   linux x86_64 x86_64; linux aarch64 arm64;;
mac)     mac;;
*)       echo "build.sh windows|linux|mac"; exit 1;;
esac
