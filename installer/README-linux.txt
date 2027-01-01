Chromecast subtitles: a plugin for VLC 3.0 (Linux)
==================================================

What it does
  When you play a video to a Chromecast from VLC, the subtitle track you
  selected is drawn on the video. VLC converts the video for that, so the
  computer works harder than when it sends the video as it is. Without a
  selected subtitle, nothing changes.

It is one file, libcast_subtitles_plugin.so. None of VLC's own files are changed
or replaced. Unofficial: not made or supported by VideoLAN.

Add it
  1. Close VLC.
  2. Open a terminal in this folder and run:
       bash install.sh
     It finds VLC and adds the plugin. If your VLC came from your Linux system's own
     packages, it asks for your password. For a Flatpak or a Snap it doesn't.
  3. Open VLC, play a video, choose the subtitle, then use Playback > Renderer to
     pick your Chromecast.

  For a Snap, VLC only has the plugin when you start it from the menu or by opening
  a video. In a terminal, use the command that install.sh shows.
  If VLC isn't found, tell it where VLC's "plugins" folder is:
       bash install.sh --folder /path/to/vlc/plugins

Remove it
  In the same folder, run:
       bash install.sh --remove

Which VLC it works with
  VLC 3.0.8 to 3.0.24 on 64-bit Intel, AMD and ARM computers, with glibc 2.29 or
  newer, which means a Linux system from 2019 or later.
  Tried with the VLC of Ubuntu 20.04, 22.04, 24.04 and 26.04, Debian 12 and 13,
  Fedora 45 and Arch, and with the Flatpak and the Snap. On ARM, tried with Ubuntu
  24.04 and Debian 12 and 13.
  - Fedora: VLC only casts with the packages vlc-plugin-ffmpeg and, from RPM Fusion,
    vlc-plugins-freeworld. That is so without this plugin too.
  - VLC 4 and VLC 3.0.7 and older: install.sh refuses.
  - A 3.0 version newer than 3.0.24: it should work, but was not tried.
  Updates of VLC leave the plugin in place.

Setting
  Tools > Preferences > Show settings: All > Stream output > Sout stream >
  Chromecast subtitles > "Subtitles in the video": Always, only if the video has
  to be converted anyway, or Never.

Good to know
  - Changing or turning off subtitles while casting restarts the stream on the
    Chromecast, at about the same place.
  - If you jump to the middle of a line, it can be missing until the next one.
  - Closed captions stored inside the video picture data are not covered.
  - Some DVD picture subtitles stay until the next line. VLC's own conversion
    did the same with the test file.

How it was tested
  With the VLC versions above and a program that stands in for the Chromecast. Not
  tested with a real Chromecast.

Source and licence
  The source is in the "source" folder, with a README.md that says how to build it.
  It is VLC 3.0.24 code with changes, listed in
  source/changes-from-vlc-3.0.24.diff. VLC's code here is under the GNU LGPL 2.1 or
  later (COPYING.LIB.txt; the GPL is in COPYING.txt). THIRD-PARTY.txt covers the
  other code inside the plugin.
