An unofficial plugin for VLC 3.0 that draws the selected subtitles on the video when you cast it to a Chromecast.

| Your computer | Download | Then |
| --- | --- | --- |
| Windows | `vlc-chromecast-subtitles-plugin-setup.exe` | Close VLC and run it. It is not signed, so Windows may show a warning. |
| Mac | `vlc-chromecast-subtitles-plugin-mac.zip` | Unpack it, and run `bash install.sh` in its folder. It is not signed by an Apple developer. |
| Linux | `vlc-chromecast-subtitles-plugin-linux.tar.gz` | Unpack it, and run `bash install.sh` in its folder. |

`vlc-chromecast-subtitles-plugin-windows.zip` is for adding the plugin to VLC for Windows by hand. `SHA256SUMS.txt` has the checksums.

## What's new

- The plugin is now there for Mac (Apple silicon and Intel) and for Linux (64-bit Intel, AMD and ARM).
- A subtitle no longer goes missing when you pause the video around it.
- Subtitles no longer come late on a slow computer.

It was tested with real VLC files and a program that stands in for the Chromecast, not with a real one.
