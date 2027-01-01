#!/bin/bash
# mac.sh: gets VideoLAN's VLC for Apple silicon and for Intel, adds the plugin from out/mac with
# install.sh, casts, and removes it. Meant for GitHub's Macs: it installs VLC in Applications.
# Needs deps.sh mac and build.sh mac to have run.
set -e
T=$(cd "$(dirname "$0")" && pwd); cd "$T/.."; . ./versions.sh; mkdir -p tests/work/{mac,bin}; failed=0
get() { # NAME SHA256
    curl -fsSL --retry 3 -o $1.dmg https://get.videolan.org/vlc/$VLC_VERSION/macosx/vlc-$VLC_VERSION-$1.dmg
    echo "$2  $1.dmg" | shasum -a 256 -c; mkdir -p mnt-$1 $1
    hdiutil attach -quiet -nobrowse -mountpoint mnt-$1 $1.dmg; cp -R mnt-$1/VLC.app $1/; hdiutil detach -quiet mnt-$1
}
(cd tests/work/mac; get arm64 $VLC_MAC_ARM64_SHA256 & a=$!; get intel64 $VLC_MAC_INTEL64_SHA256; wait $a)
rm -rf /Applications/VLC.app; cp -R tests/work/mac/arm64/VLC.app /Applications/
# ffmpeg and numpy, to make the test videos and to check what arrives
python3 -m venv tests/work/venv; . tests/work/venv/bin/activate; pip -q install numpy==$TEST_NUMPY imageio-ffmpeg==$TEST_FFMPEG
ln -sf "$(python3 -c 'import imageio_ffmpeg as f; print(f.get_ffmpeg_exe())')" tests/work/bin/ffmpeg; export PATH="$PWD/tests/work/bin:$PATH"

# as if it was downloaded with a browser
mkdir -p tests/work/pack; cp installer/install.sh tests/work/pack/; cp -R out/mac tests/work/pack/
xattr -w com.apple.quarantine "0083;66000000;Safari;11111111-1111-1111-1111-111111111111" tests/work/pack/mac/libcast_subtitles_plugin.dylib
bash tests/work/pack/install.sh
TO="$HOME/Library/Application Support/VLC Chromecast subtitles plugin"; [ "$(launchctl getenv VLC_PLUGIN_PATH)" = "$TO" ]
# what happens at the next login
launchctl unsetenv VLC_PLUGIN_PATH; launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.github.36wish.*.plist; sleep 2
[ "$(launchctl getenv VLC_PLUGIN_PATH)" = "$TO" ]
codesign --verify --deep --strict /Applications/VLC.app && echo "VLC's signature is still valid"

tests/native.sh # makes the test videos
VLC_COMMAND=$T/open.sh NAME=opened tests/run.sh quick app || { tail -5 tests/work/out/app-opened-srt/vlc; failed=1; }
export VLC_PLUGIN_PATH="$TO"
NAME=arm64 tests/run.sh all native || failed=1
VLC_APP=$T/work/mac/intel64/VLC.app ARCH=x86_64 tests/native.sh; LIMIT=150 NAME=intel tests/run.sh ${INTEL:-quick} native || failed=1
unset VLC_PLUGIN_PATH
bash tests/work/pack/install.sh --remove; [ -z "$(launchctl getenv VLC_PLUGIN_PATH)" ]; [ ! -e "$TO" ]
ls ~/Library/LaunchAgents | grep 36wish && failed=1
exit $failed
