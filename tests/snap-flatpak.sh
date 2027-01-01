#!/bin/bash
# snap-flatpak.sh: installs VLC as a Snap and as a Flatpak on this computer, adds the plugin
# from out/release with install.sh, casts with both, and removes the plugin again. Meant for
# GitHub's computers. Needs package.sh linux to have run, and ffmpeg and numpy.
T=$(cd "$(dirname "$0")" && pwd); cd "$T/.."; failed=0; APP=org.videolan.VLC
[ -f tests/work/media/mpeg2.mkv ] || tests/native.sh /bin/true
sudo snap install vlc || exit 1
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y --noninteractive flathub $APP >/dev/null || exit 1
snap list vlc; flatpak info $APP | grep -E "Version|Ref"
mkdir -p tests/work/pack; tar xzf out/release/*-linux.tar.gz -C tests/work/pack --strip-components=1
bash tests/work/pack/install.sh || failed=1
desktop=~/.local/share/applications/vlc_vlc.desktop; grep "^Exec" $desktop || failed=1
VLC_COMMAND="$HOME/.local/share/vlc-chromecast-subtitles-plugin/vlc" NAME=snap tests/run.sh quick app || { tail -5 tests/work/out/app-snap-srt/vlc; failed=1; }
VLC_COMMAND="flatpak run $APP" NAME=flatpak tests/run.sh quick app || { tail -5 tests/work/out/app-flatpak-srt/vlc; failed=1; }
bash tests/work/pack/install.sh --remove || failed=1
find ~/.local/share ~/snap ~/.var -name '*chromecast-subtitles*' -o -name 'libcast_*' 2>/dev/null | grep . && failed=1
[ -e $desktop ] && failed=1
flatpak override --user --show $APP | grep VLC_PLUGIN_PATH && failed=1
[ $failed = 0 ] && echo "all passed"; exit $failed
