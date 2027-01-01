#!/bin/bash
# Makes the installer and the zip in out/. Run build.sh before.
set -e
R=$(cd "$(dirname "$0")" && pwd); O=$R/out; P=$O/package
. "$R/versions.sh"; V=$R/deps/vlc-$VLC_VERSION/modules
rm -rf "$P" "$O/diff"; mkdir -p "$P/source" "$O/diff/a"
cp -r "$O/64-bit" "$O/32-bit" "$P/"
# the texts, with Windows line ends
for f in installer/README.txt COPYING COPYING.LIB THIRD-PARTY.txt; do
    b=$(basename "$f" .txt).txt; sed 's/$/\r/' "$R/$f" > "$P/$b"
done
makensis -V2 -DVERSION="$PLUGIN_VERSION" -DFILES="$P" -DOUT="$O/vlc-chromecast-subtitles-plugin-setup.exe" "$R/installer/installer.nsi"
# the source, and what was changed in the code from VLC
(cd "$R" && cp -r README.md COPYING COPYING.LIB THIRD-PARTY.txt UPDATING.md versions.sh deps.sh build.sh package.sh merge-vlc.sh src installer tests "$P/source/"); rm -rf "$P/source/tests/work"
cp -r "$V"/stream_out/{chromecast,transcode} "$O/diff/a/"; mkdir "$O/diff/a/json"; cp "$V"/misc/webservices/json.[ch] "$O/diff/a/json/"
mkdir "$O/diff/b"; cp -r "$R"/src/{chromecast,transcode,json} "$O/diff/b/"
(cd "$O/diff" && { diff -ruN a b || true; } | sed -E 's/^(---|\+\+\+) ([^\t]*)\t.*/\1 \2/' > "$P/source/changes-from-vlc-$VLC_VERSION.diff")
rm -f "$O/vlc-chromecast-subtitles-plugin.zip"; (cd "$P" && zip -qr "$O/vlc-chromecast-subtitles-plugin.zip" .)
ls -l "$O"/*.exe "$O"/*.zip
