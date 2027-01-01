#!/bin/bash
# Brings the changes that VLC made between two releases into src/, and keeps ours.
# merge-vlc.sh OLD NEW, for example: merge-vlc.sh 3.0.24 3.0.25
# Both sources have to be in deps/ (see UPDATING.md). Conflicts are marked in the files.
set -e
R=$(cd "$(dirname "$0")" && pwd); A=$R/deps/vlc-$1/modules; B=$R/deps/vlc-$2/modules; n=0
[ -d "$A" ] && [ -d "$B" ] || { echo "deps/vlc-$1 and deps/vlc-$2 are needed: see UPDATING.md"; exit 1; }
merge() { # FOLDER_IN_SRC FOLDER_IN_VLC FILE
    local o=$R/src/$1/$3 a=$A/$2/$3 b=$B/$2/$3 r=0
    if [ ! -f "$a" ] && [ -f "$b" ]; then echo "NEW in VLC       $2/$3: copied, add it to build.sh if it has to be compiled"; cp "$b" "$o"; return; fi
    if [ -f "$a" ] && [ ! -f "$b" ]; then echo "REMOVED from VLC $2/$3: not touched in src/$1"; return; fi
    if cmp -s "$a" "$b"; then return; fi
    git merge-file --diff3 -L "plugin" -L "old VLC" -L "new VLC" "$o" "$a" "$b" || r=$?
    [ $r -eq 0 ] && echo "merged           src/$1/$3" || { echo "CONFLICTS: $r     src/$1/$3"; n=$((n + r)); }
}
for d in chromecast transcode; do
    for f in $(ls "$A/stream_out/$d" "$B/stream_out/$d" | grep '\.' | sort -u); do
        case $f in */*|*:) ;; *) merge $d stream_out/$d "$f";; esac
    done
done
for f in json.c json.h; do merge json misc/webservices $f; done
echo "$n conflicts"
echo; echo "How VLC itself compiles these files changed like this (empty: it didn't):"
diff <(grep -A12 -E '^lib(stream_out_chromecast|demux_chromecast|stream_out_transcode)_plugin_la_SOURCES' "$A/stream_out/Makefile.am") \
     <(grep -A12 -E '^lib(stream_out_chromecast|demux_chromecast|stream_out_transcode)_plugin_la_SOURCES' "$B/stream_out/Makefile.am") || true
