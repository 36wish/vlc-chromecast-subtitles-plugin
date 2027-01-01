#!/bin/bash
# Adds the Chromecast subtitles plugin to VLC on Linux and Mac, or removes it.
# README.txt has the steps.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
APP=org.videolan.VLC
DID=0

say() { printf '%s\n' "$*"; }
usage() {
    say "bash install.sh            add the plugin to VLC"
    say "bash install.sh --remove   remove it"
    if [ "$(uname)" = Linux ]; then
        say "bash install.sh --folder FOLDER [--remove]"
        say "                           for a VLC that isn't found: FOLDER is its \"plugins\" folder"
    fi
}

REMOVE= FOLDER=
while [ $# -gt 0 ]; do
    case $1 in
    --remove) REMOVE=1;;
    --folder) [ $# -gt 1 ] || { usage; exit 1; }; FOLDER=${2%/}; shift;;
    --help|-h) usage; exit 0;;
    *) usage; exit 1;;
    esac
    shift
done

works_with() { # VERSION: says why not
    case $1 in
    3.0.[0-7]|3.0.[0-7].*) say "This is VLC $1. The plugin needs VLC 3.0.8 or newer. Please update VLC first."; return 1;;
    3.0.*) ;;
    *) say "This is VLC $1. The plugin only works with VLC 3.0."; return 1;;
    esac
}

##### Linux

FILE=libcast_subtitles_plugin.so
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

linux_folder() { # the "plugins" folder of a VLC from the distribution
    local f=$1 stock=$1/stream_out/libstream_out_chromecast_plugin.so to=$1/stream_out/$FILE core version name=
    if [ -n "$REMOVE" ]; then
        if [ -e "$to" ]; then as_root rm -f "$to" && say "The plugin was removed from $f" && DID=1; fi
        return
    fi
    say "VLC is in $f"
    # the processor that this VLC is made for
    case $(od -An -tu1 -j4 -N1 "$f"/access/libfilesystem_plugin.so 2>/dev/null | tr -d ' ')-$(od -An -tu1 -j18 -N1 "$f"/access/libfilesystem_plugin.so 2>/dev/null | tr -d ' ') in
    2-62)  name=linux-x86_64;;
    2-183) name=linux-arm64;;
    *) say "This VLC is not for 64-bit Intel, AMD or ARM computers. The plugin only works with VLC for those."; return;;
    esac
    for core in "${f%/vlc/plugins}/libvlccore.so.9" "${f%/plugins}/libvlccore.so.9" "${f%/vlc/plugins}/vlc/libvlccore.so.9"; do [ -e "$core" ] && break; done
    version=$(grep -aoE '[0-9]+\.[0-9]+\.[0-9]+[^ ]* (Vetinari|Otto Chriek)' "$core" 2>/dev/null | head -1 | cut -d' ' -f1)
    [ -n "$version" ] && { works_with "$version" || return; }
    if [ ! -e "$stock" ]; then
        say "This VLC has no Chromecast support. Install the package that has it first, for example"
        say "vlc-plugin-base on Debian and Ubuntu, or vlc-plugin-chromecast on other systems."
        return
    fi
    [ "$(id -u)" = 0 ] || say "Your password may be needed to add the file there."
    as_root install -m 644 "$HERE/$name/$FILE" "$to" && say "The plugin was added." && DID=1
}

linux_flatpak() { # the Flatpak can't be changed, so VLC gets one more folder to look in
    local to=$HOME/.var/app/$APP/data/chromecast-subtitles-plugin set=$HOME/.local/share/flatpak/overrides/$APP version old name
    if [ -n "$REMOVE" ]; then
        if [ -d "$to" ]; then
            rm -rf "$to"
            [ -f "$set" ] && sed -i "\|^VLC_PLUGIN_PATH=$to\$|d" "$set"
            say "The plugin was removed from the Flatpak VLC."; DID=1
        fi
        return
    fi
    say "VLC is installed as a Flatpak."
    version=$(flatpak info "$APP" | sed -n 's/^ *Version: *//p')
    [ -n "$version" ] && { works_with "$version" || return; }
    case $(flatpak info --show-ref "$APP") in
    */x86_64/*) name=linux-x86_64;;
    */aarch64/*) name=linux-arm64;;
    *) say "This VLC is not for 64-bit Intel, AMD or ARM computers. The plugin only works with VLC for those."; return;;
    esac
    old=$(flatpak override --user --show "$APP" | sed -n 's/^VLC_PLUGIN_PATH=//p')
    if [ -n "$old" ] && [ "$old" != "$to" ]; then
        say "VLC_PLUGIN_PATH is already set for this VLC, to $old. Nothing was changed."; return
    fi
    mkdir -p "$to" && install -m 644 "$HERE/$name/$FILE" "$to/$FILE" && flatpak override --user --env=VLC_PLUGIN_PATH="$to" "$APP" \
        && say "The plugin was added." && DID=1
}

linux_snap() { # the Snap can't be changed either, and sets the folder itself, so VLC gets another start command
    local to=$HOME/snap/vlc/common/chromecast-subtitles-plugin version name
    local start=$HOME/.local/share/vlc-chromecast-subtitles-plugin/vlc desktop=$HOME/.local/share/applications/vlc_vlc.desktop
    if [ -n "$REMOVE" ]; then
        if [ -d "$to" ] || [ -e "$start" ]; then
            rm -rf "$to" "${start%/*}"
            grep -qsF "$start" "$desktop" && rm -f "$desktop"
            say "The plugin was removed from the Snap VLC."; DID=1
        fi
        return
    fi
    say "VLC is installed as a Snap."
    version=$(sed -n "s/^version: *'\{0,1\}\([^']*\).*/\1/p" /snap/vlc/current/meta/snap.yaml | head -1)
    works_with "${version:-unknown}" || return
    case $(uname -m) in
    x86_64) name=linux-x86_64;;
    aarch64) name=linux-arm64;;
    *) say "This VLC is not for 64-bit Intel, AMD or ARM computers. The plugin only works with VLC for those."; return;;
    esac
    if [ -e "$desktop" ] && ! grep -qF "$start" "$desktop"; then
        say "VLC already has its own menu entry in $desktop. Nothing was changed."; return
    fi
    mkdir -p "$to" "${start%/*}" "${desktop%/*}" && install -m 644 "$HERE/$name/$FILE" "$to/$FILE" || return
    cat > "$start" <<'X'
#!/bin/sh
# Starts the Snap VLC with the Chromecast subtitles plugin
# The Snap's own start script takes VLC_PLUGIN_PATH away, so this sets it there.
exec snap run --shell vlc -c '
    start=$(sed "s|^unset VLC_PLUGIN_PATH|export VLC_PLUGIN_PATH=\"$SNAP_USER_COMMON/chromecast-subtitles-plugin\"|" "$SNAP/usr/bin/vlc-snap-wrapper.sh")
    exec bash -c "$start" vlc "$@"' vlc "$@"
X
    chmod 755 "$start"
    sed "s|/snap/bin/vlc|$start|" /var/lib/snapd/desktop/applications/vlc_vlc.desktop > "$desktop" \
        && say "The plugin was added. It works when you start VLC from the menu or by opening a video." \
        && say "In a terminal, start VLC with $start" && DID=1
}

linux() {
    local f seen=' ' real found=
    if [ -n "$FOLDER" ]; then
        [ -d "$FOLDER/stream_out" ] || { say "$FOLDER isn't VLC's \"plugins\" folder: it has no stream_out folder."; exit 1; }
        linux_folder "$FOLDER"; return
    fi
    for f in /usr/lib/*/vlc/plugins /usr/lib64/vlc/plugins /usr/lib/vlc/plugins /usr/local/lib/*/vlc/plugins /usr/local/lib64/vlc/plugins /usr/local/lib/vlc/plugins; do
        [ -d "$f/stream_out" ] || [ -d "$f/access" ] || continue
        real=$(readlink -f "$f"); case $seen in *" $real "*) continue;; esac
        seen="$seen$real "; found=1; linux_folder "$real"
    done
    if [ -n "$REMOVE" ] || { command -v flatpak >/dev/null && flatpak info "$APP" >/dev/null 2>&1; }; then found=1; linux_flatpak; fi
    if [ -e /snap/vlc/current/meta/snap.yaml ] || [ -n "$REMOVE" ]; then found=1; linux_snap; fi
    if [ -z "$found$REMOVE" ]; then say "VLC was not found on this computer. Install VLC 3.0 first."; fi
}

##### Mac

MAC_FILE=libcast_subtitles_plugin.dylib
MAC_TO="$HOME/Library/Application Support/VLC Chromecast subtitles plugin"
LABEL=com.github.36wish.vlc-chromecast-subtitles-plugin
AGENT=$HOME/Library/LaunchAgents/$LABEL.plist

mac() {
    local app version old
    if [ -n "$REMOVE" ]; then
        if [ -e "$AGENT" ] || [ -d "$MAC_TO" ]; then
            [ "$(launchctl getenv VLC_PLUGIN_PATH)" = "$MAC_TO" ] && launchctl unsetenv VLC_PLUGIN_PATH
            rm -f "$AGENT"; rm -rf "$MAC_TO"
            say "The plugin was removed."; DID=1
        fi
        return
    fi
    for app in /Applications/VLC.app "$HOME/Applications/VLC.app" "$(mdfind 'kMDItemCFBundleIdentifier == org.videolan.vlc' 2>/dev/null | head -1)"; do [ -d "$app" ] && break; done
    [ -d "$app" ] || { say "VLC was not found on this computer. Install VLC 3.0 first."; return; }
    say "VLC is in $app"
    version=$(defaults read "$app/Contents/Info" CFBundleShortVersionString)
    works_with "$version" || return
    old=$(launchctl getenv VLC_PLUGIN_PATH)
    if [ -n "$old" ] && [ "$old" != "$MAC_TO" ]; then
        say "VLC_PLUGIN_PATH is already set on this Mac, to $old. Nothing was changed."; return
    fi
    mkdir -p "$MAC_TO" "${AGENT%/*}" && cp "$HERE/mac/$MAC_FILE" "$MAC_TO/" || return
    # macOS marks downloaded files, and doesn't load a marked plugin that isn't signed by an Apple developer
    xattr -d com.apple.quarantine "$MAC_TO/$MAC_FILE" 2>/dev/null
    cat > "$AGENT" <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key><array><string>/bin/launchctl</string><string>setenv</string><string>VLC_PLUGIN_PATH</string><string>$MAC_TO</string></array>
    <key>RunAtLoad</key><true/>
</dict></plist>
X
    launchctl setenv VLC_PLUGIN_PATH "$MAC_TO" && say "The plugin was added." && DID=1
}

case $(uname) in
Linux) linux;;
Darwin) mac;;
*) say "This is for Linux and Mac. On Windows, use the installer."; exit 1;;
esac
if [ $DID = 1 ]; then
    say "If VLC is open, close it and open it again."
elif [ -n "$REMOVE" ]; then
    say "The plugin was not found."
else
    exit 1
fi
