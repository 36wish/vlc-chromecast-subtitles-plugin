#!/bin/bash
# installer.sh VLC_VERSION: runs the installer from out/ without its windows, on a 64-bit
# and a 32-bit Windows folder of Wine. Checks that it finds VLC, adds the right file, moves
# it, leaves VLC as it was after uninstalling, and refuses a VLC it can't work with.
# Needs prepare.sh and package.sh to have run. Look at the installer's windows by hand too.
T=$(cd "$(dirname "$0")" && pwd); cd "$T/work" && [ -d "vlc/$1" ] || { echo "run tests/prepare.sh $1 first"; exit 1; }
SETUP=$T/../out/release/vlc-chromecast-subtitles-plugin-setup.exe; DLL=plugins/stream_out/libcast_subtitles_plugin.dll; failed=0
KEY='HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\VLC-ChromecastSubtitlesPlugin'

w() { env -i PATH=/usr/bin:/bin HOME="$HOME" WINEARCH=$arch WINEPREFIX="$PWD/wine-$arch" WINEDEBUG=-all WINEDLLOVERRIDES=mscoree,mshtml= wine "$@" 2>/dev/null; }
sums() { (cd "$1" && find . -type f -print0 | sort -z | xargs -0 md5sum); }
check() { # WHAT FOLDER BITS: the plugin is in FOLDER only, and is the one for BITS ("none": nowhere)
    local have=$(find "$c" -name libcast_subtitles_plugin.dll) want="$2/$DLL" r=pass
    if [ "$3" = none ]; then want=; else cmp -s "$T/../out/$3-bit/libcast_subtitles_plugin.dll" "$want" || r=FAIL; fi
    [ "$have" = "$want" ] || r=FAIL
    [ $r = pass ] || failed=1; echo "$r $arch: $1"
}
uninstall() { w "$(w reg query "$KEY" /v UninstallString $view | tr -d '\r"' | sed -n 's/.*REG_SZ *//p')" /S; sleep 3; }

for arch in win64 win32; do
    # 64-bit Windows has two registries; the installer writes in the 64-bit one
    view=; [ $arch = win64 ] && view=/reg:64
    rm -rf wine-$arch; w wineboot -i >/dev/null; c=$PWD/wine-$arch/drive_c
    if [ $arch = win64 ]; then p="$c/Program Files (x86)/VideoLAN/VLC"; else p="$c/Program Files/VideoLAN/VLC"; fi
    mkdir -p "${p%/*}" "$c/Program Files/VideoLAN" "$c/other"
    cp -r vlc/$1/x86 "$p"; cp -r vlc/$1/x86 "$c/other/vlc"; rm "$p/$DLL" "$c/other/vlc/$DLL"; sums "$p" > before
    w "$SETUP" /S;                     check "finds the 32-bit VLC" "$p" 32
    w "$SETUP" /S '/D=C:\other\vlc';   check "moves to another folder" "$c/other/vlc" 32
    w "$SETUP" /S;                     check "keeps the folder it was in" "$c/other/vlc" 32
    uninstall;                         check "uninstalls" "" none
    sums "$p" | cmp -s - before || { echo "FAIL $arch: VLC's folder is not as it was"; failed=1; }
    w reg query "$KEY" $view >/dev/null && { echo "FAIL $arch: still in the list of apps"; failed=1; }
    if [ $arch = win64 ]; then
        q="$c/Program Files/VideoLAN/VLC"; cp -r vlc/$1/x64 "$q"; rm "$q/$DLL"
        w "$SETUP" /S;                 check "prefers the 64-bit VLC" "$q" 64
        uninstall;                     check "uninstalls" "" none
    fi
    # a stand-in for VLC 4
    mkdir "$c/four"; printf '1 VERSIONINFO\nFILEVERSION 4,0,0,0\nBEGIN\nEND\n' > four.rc; i686-w64-mingw32-windres four.rc four.o
    echo 'int x;' > four.c; i686-w64-mingw32-gcc -shared four.c four.o -o "$c/four/libvlccore.dll"
    w "$SETUP" /S '/D=C:\four';        check "refuses VLC 4" "" none
    env -i PATH=/usr/bin:/bin WINEPREFIX="$PWD/wine-$arch" wineserver -k
done
[ $failed = 0 ] && echo "all passed"; exit $failed
