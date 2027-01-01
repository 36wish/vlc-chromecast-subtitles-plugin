#!/bin/bash
# package.sh windows linux mac: makes the files for people to download, in out/release. Run
# build.sh with the same words before, or copy its results to out/.
set -e
R=$(cd "$(dirname "$0")" && pwd); O=$R/out; N=vlc-chromecast-subtitles-plugin
. "$R/versions.sh"; V=$R/deps/vlc-$VLC_VERSION/modules
[ $# -gt 0 ] || { echo "package.sh windows linux mac (one or more of these)"; exit 1; }
rm -rf "$O/release" "$O/package" "$O/diff"; mkdir -p "$O/release" "$O/source" "$O/diff/a" "$O/diff/b"

# the source, and what was changed in the code from VLC
rm -rf "$O/source"; mkdir "$O/source"
(cd "$R" && cp -r README.md COPYING COPYING.LIB THIRD-PARTY.txt UPDATING.md *.sh src installer .github "$O/source/"; mkdir "$O/source/tests"; cp tests/*.* "$O/source/tests/")
cp -r "$V"/stream_out/{chromecast,transcode} "$O/diff/a/"; mkdir "$O/diff/a/json"; cp "$V"/misc/webservices/json.[ch] "$O/diff/a/json/"
cp -r "$R"/src/{chromecast,transcode,json} "$O/diff/b/"
(cd "$O/diff" && { diff -ruN a b || true; } | sed -E 's/^(---|\+\+\+) ([^\t]*)\t.*/\1 \2/' > "$O/source/changes-from-vlc-$VLC_VERSION.diff")

folder() { # NAME README LINE_END: starts out/package/NAME with the texts and the source
    P=$O/package/$1; mkdir -p "$P"; cp -r "$O/source" "$P/"
    sed "s/\$/$3/" "$R/installer/$2" > "$P/README.txt"
    local f; for f in COPYING COPYING.LIB THIRD-PARTY.txt; do sed "s/\$/$3/" "$R/$f" > "$P/${f%.txt}.txt"; done
}
for t in "$@"; do case $t in
windows)
    folder windows README.txt '\r'
    cp -r "$O/64-bit" "$O/32-bit" "$P/"
    makensis -V2 -DVERSION="$PLUGIN_VERSION" -DFILES="$P" -DOUT="$O/release/$N-setup.exe" "$R/installer/installer.nsi"
    (cd "$P" && zip -qr "$O/release/$N-windows.zip" .);;
linux)
    folder $N-linux README-linux.txt ''
    install -m 755 "$R/installer/install.sh" "$P/"
    for a in x86_64 arm64; do mkdir "$P/linux-$a"; install -m 644 "$O/linux-$a/libcast_subtitles_plugin.so" "$P/linux-$a/"; done
    tar czf "$O/release/$N-linux.tar.gz" --owner=0 --group=0 -C "$O/package" $N-linux;;
mac)
    folder $N-mac README-mac.txt ''
    install -m 755 "$R/installer/install.sh" "$P/"
    mkdir "$P/mac"; install -m 644 "$O/mac/libcast_subtitles_plugin.dylib" "$P/mac/"
    (cd "$O/package" && zip -qr "$O/release/$N-mac.zip" $N-mac);;
*) echo "package.sh: $t?"; exit 1;;
esac; done
(cd "$O/release" && sha256sum * > SHA256SUMS.txt && cat SHA256SUMS.txt)
