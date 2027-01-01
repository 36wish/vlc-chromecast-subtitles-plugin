Chromecast subtitles: a plugin for VLC 3.0 (Windows)
====================================================

What it does
  When you play a video to a Chromecast from VLC, the subtitle track you
  selected is drawn on the video. VLC converts the video for that, so the
  computer works harder than when it sends the video as it is. Without a
  selected subtitle, nothing changes.

It is one file, libcast_subtitles_plugin.dll. None of VLC's own files are
changed or replaced. Unofficial: not made or supported by VideoLAN.

Add it with the installer
  1. Close VLC.
  2. Run vlc-chromecast-subtitles-plugin-setup.exe. It needs administrator rights.
     It is not signed, so Windows may show a warning.
  3. Check the VLC folder. The installer looks for VLC and fills in its folder. If
     it doesn't find VLC, or you want another one, such as a portable copy, click
     Browse and choose the folder. The line under it says whether the plugin works
     with the VLC in that folder, and if it is 32-bit or 64-bit.
  4. Click Install.
  5. Open VLC, play a video, choose the subtitle, then use Playback > Renderer to
     pick your Chromecast.

  The installer keeps the plugin in one VLC folder. If you run it again and choose
  another folder, the plugin moves there. For a second VLC, add it by hand.

Remove it
  Windows Settings > Apps > "Chromecast subtitles plugin for VLC" > Uninstall.

Add it by hand instead
  1. Close VLC.
  2. Copy libcast_subtitles_plugin.dll to the plugins\stream_out folder inside your
     VLC folder. Take it from the folder that fits your VLC:
     64-bit VLC: from 64-bit, usually to
     C:\Program Files\VideoLAN\VLC\plugins\stream_out
     32-bit VLC: from 32-bit, usually to
     C:\Program Files (x86)\VideoLAN\VLC\plugins\stream_out
  3. Open VLC.
  To remove it, close VLC and delete that one file.

Which VLC it works with
  VLC 3.0.8 to 3.0.24, 32-bit and 64-bit. Both were tried with 3.0.8, 3.0.10,
  3.0.11, 3.0.12, 3.0.14, 3.0.16, 3.0.17.4, 3.0.18, 3.0.19, 3.0.20, 3.0.21,
  3.0.22, 3.0.23, 3.0.23.1 and 3.0.24.
  - 3.0.7 and older: the installer refuses. On 3.0.0, 3.0.4 and 3.0.6 a cast did
    not stop at the end of the video.
  - VLC 4 and VLC for ARM computers: the installer refuses.
  - A 3.0 version newer than 3.0.24: it should work, but was not tried.
  VLC's own updates leave the file in place, going by how VLC's installer is
  written. If subtitles stop showing after an update, run the installer again.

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
  With VideoLAN's own VLC files under Wine (a Windows emulator) on Linux, and a
  program that stands in for the Chromecast. Not tested on real Windows or with a
  real Chromecast.

Source and licence
  The source is in the "source" folder of the zip, with a README.md that says how
  to build it. It is VLC 3.0.24 code with changes, listed in
  source\changes-from-vlc-3.0.24.diff. VLC's code here is under the GNU LGPL 2.1 or
  later (COPYING.LIB.txt; the GPL is in COPYING.txt). THIRD-PARTY.txt covers the
  other code inside the plugin.
