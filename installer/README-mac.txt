Chromecast subtitles: a plugin for VLC 3.0 (Mac)
================================================

What it does
  When you play a video to a Chromecast from VLC, the subtitle track you
  selected is drawn on the video. VLC converts the video for that, so the
  computer works harder than when it sends the video as it is. Without a
  selected subtitle, nothing changes.

It is one file, libcast_subtitles_plugin.dylib, for Apple silicon and Intel. The
VLC app is not changed. Unofficial: not made or supported by VideoLAN.

Add it
  Quit VLC, then:

    cd ~/Downloads
    unzip vlc-chromecast-subtitles-plugin-mac.zip   # if Safari hasn't already
    cd vlc-chromecast-subtitles-plugin-mac
    bash install.sh

  In VLC, play a video, choose the subtitle, and pick the Chromecast in Playback >
  Renderer.

Remove it
    bash install.sh --remove

What install.sh does
  No sudo. It only changes your own user account:
  - Copies the plugin to
    ~/Library/Application Support/VLC Chromecast subtitles plugin/
  - Removes com.apple.quarantine from that copy. The plugin isn't signed by an Apple
    developer, so macOS wouldn't load it otherwise.
  - Runs launchctl setenv VLC_PLUGIN_PATH with that folder, and adds a login agent
    that does the same each time you log in:
    ~/Library/LaunchAgents/com.github.36wish.vlc-chromecast-subtitles-plugin.plist
    macOS can show a message about a new background item. That is this agent.
  If VLC_PLUGIN_PATH is already set to another folder, it changes nothing.

  Shells that were already open don't have VLC_PLUGIN_PATH. Start VLC from there with
  open -a VLC, or export it first.

Which VLC it works with
  VideoLAN's VLC 3.0.8 to 3.0.24, on macOS 10.13 or newer (11 on Apple silicon).
  Tried with 3.0.24 for Apple silicon and for Intel, on a Mac with macOS 15 and
  Apple silicon. Older versions should work, but were not tried.
  - VLC 4 and VLC 3.0.7 and older: install.sh refuses.
  - A 3.0 version newer than 3.0.24: it should work, but was not tried.
  Updates of VLC leave the plugin in place, because it isn't inside the app.

Setting
  VLC > Settings > Show All > Stream output > Sout stream > Chromecast subtitles >
  "Subtitles in the video": Always, only if the video has to be converted anyway, or
  Never.

Good to know
  - Changing or turning off subtitles while casting restarts the stream on the
    Chromecast, at about the same place.
  - If you jump to the middle of a line, it can be missing until the next one.
  - Closed captions stored inside the video picture data are not covered.
  - Some DVD picture subtitles stay until the next line. VLC's own conversion
    did the same with the test file.

How it was tested
  With the VLC versions above on a Mac in GitHub's data centre, and a program that
  stands in for the Chromecast. Not tested with a real Chromecast.

Source and licence
  The source is in the "source" folder, with a README.md that says how to build it.
  It is VLC 3.0.24 code with changes, listed in
  source/changes-from-vlc-3.0.24.diff. VLC's code here is under the GNU LGPL 2.1 or
  later (COPYING.LIB.txt; the GPL is in COPYING.txt). THIRD-PARTY.txt covers the
  other code inside the plugin.
