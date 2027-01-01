#!/bin/bash
# run.sh all|quick WHICH_VLC...: casts test videos from real VLC files to a stand-in
# Chromecast, and checks every picture that arrives. "quick" does one cast for each VLC,
# "all" does every test. Logs: tests/work/out.
# WHICH_VLC:  a version number: VideoLAN's Windows files, 32-bit and 64-bit, in Wine (see prepare.sh)
#             native: the VLC that is installed on this Linux computer or Mac (see native.sh)
#             app: the VLC program itself, only for "quick". VLC_COMMAND is what starts it, for
#             example "flatpak run org.videolan.VLC".
# PARALLEL: how many run at the same time, 3 at most. The tests play faster than real time, so too
# many for the computer make subtitles come late. Without it, that depends on the processor cores.
# ONLY=seek run.sh ... does just the tests whose names start with that.
# Checking needs ffmpeg and numpy. Without them, CHECK=later run.sh ... only casts, and
# "run.sh check" in a copy of tests/work on another computer does the rest.
T=$(cd "$(dirname "$0")" && pwd); cd "$T/work" || { echo "run tests/prepare.sh or tests/native.sh first"; exit 1; }

limit() { # SECONDS COMMAND...: a Mac has no "timeout"
    if command -v timeout >/dev/null; then timeout -k5 "$@"; else perl -e 'alarm shift; exec @ARGV' "$@"; fi
}
play() { # SLOT ARCH VERSION ARGUMENT...
    local slot=$1 arch=$2 version=$3; shift 3
    if [ "$version" = native ]; then limit ${LIMIT:-60} native/play "$@"
    elif [ "$version" = app ]; then
        local port=$1 video=$PWD/$2; shift 2
        limit ${LIMIT:-60} ${VLC_COMMAND:-vlc} -I dummy -vvv --no-video-title-show --sout="#chromecast{ip=127.0.0.1,port=$port}" --no-sout-all --demux-filter=cc_demux \
            --sout-chromecast-http-port=$((port + 1)) --sout-chromecast-show-perf-warning=0 "$@" "$video" vlc://quit
    # a clean environment: some variables make Wine crash
    else env -i PATH=/usr/bin:/bin HOME="$HOME" WINEPREFIX="$PWD/wine$slot" WINEDEBUG=-all timeout -k5 ${LIMIT:-60} wine vlc/$version/$arch/play.exe "$@"; fi
}
test_one() { # like cast(), and once more if it fails, since these tests depend on timing
    cast "$@"; [ "$CHECK" = later ] && return
    local line; line=$(check "$T/work/out/$5-$4-$3") || { echo "once more, $line"
        rm -rf "out/$5-$4-$3.first"; mv "out/$5-$4-$3" "out/$5-$4-$3.first"; cast "$@"; line=$(check "$T/work/out/$5-$4-$3"); }
    echo "$line"
    # GitHub's computers have little disk space
    if [ -n "${CI:-}" ] && [[ $line == pass* ]]; then rm -f "$T/work/out/$5-$4-$3"/*.mkv; fi
}
cast() { # SLOT PORT NAME ARCH VERSION VIDEO TRACK SPEED REFUSE [option or command]...
    local slot=$1 port=$2 o=$T/work/out/$5-$4-$3 arch=$4 version=$5 video=$6 speed=$8 refuse=$9 pid
    rm -rf "$o"; mkdir -p "$o"; echo $7 > "$o/track"; shift 9
    python3 "$T/chromecast.py" $port "$o" certs $speed $refuse & pid=$!
    for _ in $(seq 50); do grep -qs ready "$o/log" && break; sleep .1; done
    play $slot $arch $version $port media/$video "$@" >"$o/play" 2>"$o/vlc"; echo $? > "$o/exit"
    kill $pid; wait $pid 2>/dev/null
}
check() { # FOLDER
    local o=$1 e=$(cat "$1/exit") last=$(ls "$1"/*.mkv 2>/dev/null | sort -V | tail -1) r=
    [ -n "$last" ] && r=$(python3 "$T/check.py" "$last" $(cat "$o/track")) || e="$e bad"
    grep -q 'using sout stream module "cast_subtitles"' "$o/vlc" || r="$r, PLUGIN NOT USED"
    grep -q finished "$o/log" || e="$e, did not reach the end"
    local result=FAIL; [ "$e" = 0 ] && [[ $r == ok* ]] && [[ $r != *NOT* ]] && result=pass
    echo "$result ${o##*/}: ${r:-nothing arrived} (exit $e)"; [ $result = pass ]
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
    for t in 3.4 3.7 4.3 4.6; do echo "pause$t $1 $2 srt.mkv 1 3 0 --sub-track=0 $t pause 5.5 play"; done
    echo "pausepgs $1 $2 pgs.mkv 1 3 0 --sub-track=0 3.5 pause 5 play"
    echo "pauseass $1 $2 ass.mkv 1 3 0 --sub-track=0 3.7 pause 5 play"
    echo "later $1 $2 srt.mkv 1 3 0 --sub-track=0 0 local 4 cast"
    echo "again $1 $2 srt.mkv 1 3 0 --sub-track=0 4 uncast 6 cast"
}
mode=$1; shift
if [ $mode = check ]; then
    for o in out/*/; do check "${o%/}"; done | tee out.txt
else
    list=()
    for v in "$@"; do
        if [ $v = native ] || [ $v = app ]; then archs=${NAME:-$(uname -m)}; else [ -f wine3/ready ] || { echo "run tests/prepare.sh $v first"; exit 1; }; archs="x64 x86"; fi
        for a in $archs; do while read -r line; do list+=("$line"); done < <(tests $a $v | grep -E "^${ONLY:-}"); done
    done
    n=${PARALLEL:-$(($(getconf _NPROCESSORS_ONLN) * 3 / 4))}; n=$((n < 1 ? 1 : n > 3 ? 3 : n))
    for slot in $(seq $n); do
        for ((i = slot - 1; i < ${#list[@]}; i += n)); do test_one $slot $((9100 + slot * 10)) ${list[i]}; done &
    done | tee out.txt
    wait
    [ "$CHECK" = later ] && exit
fi
echo "$(grep -c ^pass out.txt) passed, $(grep -c ^FAIL out.txt) failed, $(grep -c '^once more' out.txt) needed a second try"; grep -q ^pass out.txt && ! grep -q ^FAIL out.txt
