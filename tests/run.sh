#!/bin/bash
# run.sh all|quick VLC_VERSION...: casts test videos from real VLC files, 32-bit and 64-bit,
# to a stand-in Chromecast, and checks every picture that arrives. "quick" does one cast for
# each version, "all" does every test. Three run at the same time. Logs: tests/work/out.
T=$(cd "$(dirname "$0")" && pwd); cd "$T/work" && [ -f wine3/ready ] || { echo "run tests/prepare.sh first"; exit 1; }

cast() { # SLOT PORT NAME ARCH VERSION VIDEO TRACK SPEED REFUSE [option or command]...
    local slot=$1 port=$2 o=$T/work/out/$5-$4-$3 exe=vlc/$5/$4/play.exe video=$6 track=$7 speed=$8 refuse=$9 pid e last r=
    shift 9; rm -rf "$o"; mkdir -p "$o"
    python3 "$T/chromecast.py" $port "$o" certs $speed $refuse & pid=$!
    for _ in $(seq 50); do grep -qs ready "$o/log" && break; sleep .1; done
    # a clean environment: some variables make Wine crash
    env -i PATH=/usr/bin:/bin HOME="$HOME" WINEPREFIX="$PWD/wine$slot" WINEDEBUG=-all timeout -k5 60 wine "$exe" $port media/$video "$@" >"$o/play" 2>"$o/vlc"; e=$?
    kill $pid; wait $pid 2>/dev/null
    last=$(ls "$o"/*.mkv 2>/dev/null | sort -V | tail -1)
    [ -n "$last" ] && r=$(python3 "$T/check.py" "$last" $track) || e="$e bad"
    grep -q 'using sout stream module "cast_subtitles"' "$o/vlc" || r="$r, PLUGIN NOT USED"
    grep -q finished "$o/log" || e="$e, did not reach the end"
    [ "$e" = 0 ] && [[ $r == ok* ]] && [[ $r != *NOT* ]] && printf 'pass ' || printf 'FAIL '
    echo "${o##*/}: ${r:-nothing arrived} (exit $e)"
}
tests() { # ARCH VERSION: one test a line
    echo "srt $1 $2 srt.mkv 1 4 0 --sub-track=0"
    [ $mode = quick ] && return
    echo "ass $1 $2 ass.mkv 1 4 0 --sub-track=0"
    echo "tx3g $1 $2 tx3g.mp4 1 4 0 --sub-track=0"
    echo "file $1 $2 base.mkv 1 4 0 --sub-file=media/s.srt"
    echo "pgs $1 $2 pgs.mkv 1 4 0 --sub-track=0"
    echo "dvb $1 $2 dvb.ts 1 4 0 --sub-track=0"
    echo "none $1 $2 base.mkv 0 4 0 --no-sub-autodetect-file"
    echo "convert $1 $2 mpeg2.mkv 0 4 0 --no-sub-autodetect-file"
    echo "never $1 $2 srt.mkv 0 4 0 --sub-track=0 --sout-chromecast-subtitles=0"
    echo "refused $1 $2 srt.mkv 1 4 1 --sub-track=0"
    echo "seek $1 $2 srt.mkv 1 3 0 --sub-track=0 5 seek 20"
    echo "switch $1 $2 srt.mkv 2 3 0 --sub-track=0 5 sub 2"
    echo "nosub $1 $2 srt.mkv 0 3 0 --sub-track=0 5 nosub"
    echo "add $1 $2 base.mkv 1 3 0 --no-sub-autodetect-file 5 add $T/work/media/s.srt"
    echo "pause $1 $2 srt.mkv 1 4 0 --sub-track=0 4 pause 6 play"
    echo "later $1 $2 srt.mkv 1 3 0 --sub-track=0 0 local 4 cast"
    echo "again $1 $2 srt.mkv 1 3 0 --sub-track=0 4 uncast 6 cast"
}
mode=$1; shift
mapfile -t list < <(for v in "$@"; do tests x64 $v; tests x86 $v; done)
for slot in 1 2 3; do
    for ((i = slot - 1; i < ${#list[@]}; i += 3)); do cast $slot $((9100 + slot * 10)) ${list[i]}; done &
done | tee out.txt
wait
echo "$(grep -c ^pass out.txt) passed, $(grep -c ^FAIL out.txt) failed"; ! grep -q ^FAIL out.txt
