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
  1. Quit VLC.
  2. Double-click the zip file, if it isn't open yet.
  3. Open Terminal. Type bash and a space, drag install.sh from this folder into the
     Terminal window, and press Return.
     The plugin is not signed by an Apple developer, so macOS won't open
     install.sh with a double-click. This way works.
  4. Open VLC, play a video, choose the subtitle, then use Playback > Renderer to
     pick your Chromecast.

  macOS can show a message that a background item was added. That is the setting
  that tells VLC where the plugin is each time you log in. Leave it on.

What install.sh does
  - Puts the plugin in Library/Application Support/VLC Chromecast subtitles plugin
    in your home folder, and takes off the mark that macOS puts on downloads.
  - Adds Library/LaunchAgents/com.github.36wish.vlc-chromecast-subtitles-plugin.plist
    there. It sets VLC_PLUGIN_PATH to the plugin's folder when you log in.
  Only your own user account gets the plugin, and no password is needed.

Remove it
  Do step 3 again, and type a space and --remove after install.sh before you press
  Return.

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
