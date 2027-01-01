#!/bin/bash
# native.sh [PROGRAM]: gets what "run.sh ... native" needs, in tests/work, for the VLC that is
# installed on this Linux computer or Mac. Add the plugin to that VLC before (install.sh).
# PROGRAM: play.c, already built. Without it, this builds it, which needs deps.sh to have run.
set -euo pipefail
[ -n "${1:-}" ] && set -- "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
T=$(cd "$(dirname "$0")" && pwd); R=$T/..; . "$R/versions.sh"; mkdir -p "$T/work/native"; cd "$T/work"
[ -f media/mpeg2.mkv ] || python3 "$T/media.py"
[ -f certs/key.pem ] || { mkdir -p certs; openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=127.0.0.1 \
    -keyout certs/key.pem -out certs/cert.pem 2>/dev/null; }
case $(uname) in
Darwin) D=$R/deps/mac/vlc-$VLC_VERSION; L=${VLC_APP:-/Applications/VLC.app}/Contents/MacOS/lib
    # On a Mac, VLC's library looks for "plugins" next to the program, and only if that is called VLC
    ln -sfn "${L%/lib}/plugins" native/plugins; rm -f native/play
    printf '#!/bin/sh\nexec "${0%%/*}/VLC" "$@"\n' > native/play; chmod 755 native/play; PLAY=native/VLC
    set -- "${1:-}" clang ${ARCH:+-arch $ARCH} "$L/libvlc.dylib" "$L/libvlccore.dylib" -Wl,-rpath,"$L";;
*)  D=$R/deps/linux-$(uname -m)/vlc-$VLC_VERSION
    set -- "${1:-}" gcc $(ldconfig -p | sed -n 's/.*=> \(.*libvlc\(core\)\?\.so\.[0-9]*\)$/\1/p');;
esac
if [ -n "$1" ]; then install -m 755 "$1" ${PLAY:-native/play}; else
    cc=$2; shift 2
    $cc -O2 -w -std=gnu11 -DHAVE_CONFIG_H -include "$D/config.h" -I"$R/deps/vlc-$VLC_VERSION/include" -I"$D/include" "$T/play.c" -o ${PLAY:-native/play} "$@"
fi
echo "ready: now run tests/run.sh all native"
