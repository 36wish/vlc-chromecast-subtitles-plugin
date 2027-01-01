set -x; . ./versions.sh; cd "$(dirname "$0")/.."
t() { echo "######## $* $(date +%T)"; }
t info; sw_vers; uname -a; xcodebuild -version; which cmake pkg-config ffmpeg gsed bison gettext msgfmt timeout; python3 --version; cmake --version | head -1; arch -x86_64 uname -m
t vlc
(./deps.sh mac && ./build.sh mac; ls -l out/mac; lipo -info out/mac/*) > build.txt 2>&1 & b=$!
for a in arm64 intel64; do curl -fsSLo $a.dmg https://get.videolan.org/vlc/$VLC_VERSION/macosx/vlc-$VLC_VERSION-$a.dmg & done; wait %2 %3
shasum -a 256 *.dmg
mkdir -p ~/vlcs; for a in arm64 intel64; do hdiutil attach -nobrowse -mountpoint /tmp/m$a $a.dmg >/dev/null; mkdir -p ~/vlcs/$a; cp -R /tmp/m$a/VLC.app ~/vlcs/$a/; done
cp -R ~/vlcs/arm64/VLC.app /Applications/
A=/Applications/VLC.app; codesign -dvvv --entitlements - $A; codesign -dvvv --entitlements - ~/vlcs/intel64/VLC.app; spctl -a -vv $A; codesign --verify --deep --strict -vv $A
ls $A/Contents/MacOS $A/Contents/MacOS/lib; ls $A/Contents/MacOS/plugins | wc -l; ls $A/Contents/MacOS/plugins | grep -E "chrom|x264|trans|dat"
P=$A/Contents/MacOS/plugins/libstream_out_chromecast_plugin.dylib; otool -L $P; otool -l $P | grep -A4 -E "MIN_MAC|BUILD_VER"; nm -gU $P; otool -L $A/Contents/MacOS/lib/libvlccore.dylib | head -3; defaults read $A/Contents/Info | grep -E "Minimum|Version"
t build; wait $b; cat build.txt | grep -vE "ByteSize|note:|warning" | tail -60; tail -30 deps/mac/*.log
nm -m out/mac/*.dylib | grep -i "undefined" | grep -i vlc_ | head -3; nm -gU out/mac/*.dylib; otool -L out/mac/*.dylib
t native-arm; export VLC_PLUGIN_PATH=$PWD/out/mac; mkdir -p tests/work/native
tests/native.sh && CHECK=later NAME=arm tests/run.sh all native; grep -h "clean exit" tests/work/out/*arm*/play | wc -l; tail -3 tests/work/out/native-arm-srt/log
t native-intel; VLC_APP=~/vlcs/intel64/VLC.app ARCH=x86_64 tests/native.sh && CHECK=later NAME=intel tests/run.sh quick native; tail -3 tests/work/out/native-intel-srt/log
t quarantine; mkdir q; cp out/mac/*.dylib q/; xattr -w com.apple.quarantine "0083;66000000;Safari;11111111-1111-1111-1111-111111111111" q/*.dylib; xattr -l q/*.dylib
VLC_COMMAND=$A/Contents/MacOS/VLC VLC_PLUGIN_PATH=$PWD/q CHECK=later NAME=quarantined tests/run.sh quick app; grep -iE "cast_sub|cannot" tests/work/out/app-quarantined-srt/vlc | head -5
t program; VLC_COMMAND=$A/Contents/MacOS/VLC CHECK=later NAME=program tests/run.sh quick app; grep -iE "cast_sub|cannot" tests/work/out/app-program-srt/vlc | head -5; tail -3 tests/work/out/app-program-srt/log
t install; unset VLC_PLUGIN_PATH; mkdir pk; cp install.sh pk/; cp -R out/mac pk/; xattr -w com.apple.quarantine "0083;66000000;Safari;11111111-1111-1111-1111-111111111111" pk/mac/*.dylib
bash pk/install.sh; launchctl getenv VLC_PLUGIN_PATH; ls -l@ ~/Library/Application\ Support/VLC*; plutil -lint ~/Library/LaunchAgents/com.github*
t opened app the way people do
mkdir -p tests/work/out/app-opened-srt; o=$PWD/tests/work/out/app-opened-srt; echo 1 > $o/track
python3 tests/chromecast.py 9300 $o tests/work/certs 4 0 & pid=$!; sleep 2
open -a $A --args -vvv --file-logging --logfile=$o/vlc --no-sout-all --sout="#chromecast{ip=127.0.0.1,port=9300}" --demux-filter=cc_demux --sout-chromecast-http-port=9301 --sout-chromecast-show-perf-warning=0 --sub-track=0 --play-and-exit $PWD/tests/work/media/srt.mkv
sleep 8; screencapture -x opened.png; sleep 17; echo 0 > $o/exit; tail -5 $o/log; grep -iE "cast_sub|cannot" $o/vlc | head; kill $pid; pkill -x VLC; ps ax | grep -i vlc | head
t agent; launchctl unsetenv VLC_PLUGIN_PATH; launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.github*; sleep 2; launchctl getenv VLC_PLUGIN_PATH
bash pk/install.sh --remove; launchctl getenv VLC_PLUGIN_PATH; ls ~/Library/LaunchAgents
t file inside the app; cp out/mac/*.dylib $A/Contents/MacOS/plugins/; codesign --verify --deep --strict -vv $A; spctl -a -vv $A
VLC_COMMAND=$A/Contents/MacOS/VLC CHECK=later NAME=inside tests/run.sh quick app; grep -iE "cast_sub|cannot" tests/work/out/app-inside-srt/vlc | head -5
xattr -w com.apple.quarantine "0083;66000000;Safari;11111111-1111-1111-1111-111111111111" $A; open -a $A; sleep 6; screencapture -x inside-quarantined.png; ps ax | grep -c "[V]LC.app"
t end
