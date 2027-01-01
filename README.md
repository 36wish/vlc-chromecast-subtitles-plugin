# Chromecast subtitles plugin for VLC

An unofficial plugin for VLC 3.0 on 64-bit Windows. When VLC converts a video for a Chromecast, the plugin draws the selected subtitle track on the picture.

It is one added file, `libcast_subtitles_plugin.dll`. None of VLC's own files are changed or replaced, and VLC goes back to its own Chromecast support when the file is removed.

[installer/README.txt](installer/README.txt) is the guide for people who use the plugin: how to add and remove it, which VLC versions it works with, its setting, known limits and how it was tested. It has not been tested on real Windows or with a real Chromecast.

## Build

The build runs on Linux and makes the Windows files with mingw-w64. It was done on Ubuntu 24.04, whose `protoc` is the 3.21.12 that is needed.

```sh
sudo apt install build-essential g++-mingw-w64-x86-64 cmake pkg-config flex bison gettext protobuf-compiler nsis curl unzip zip
./deps.sh      # once: downloads VLC 3.0.24, protobuf and libvlccore.dll into deps/
./build.sh     # out/libcast_subtitles_plugin.dll
./package.sh   # the installer and the zip, in out/
```

## What is where

| Path | What it is |
| --- | --- |
| `src/chromecast` | VLC's Chromecast output and its demux filter, with the subtitle changes. `cast.cpp` declares all the modules of the plugin. |
| `src/transcode` | VLC's transcode output, changed to give the subtitle decoder the fonts stored in the video file |
| `src/json` | The JSON parser that VLC uses |
| `installer/installer.nsi` | The installer and the uninstaller |
| `installer/README.txt` | The guide that is installed and put in the zip |

`src` comes from VLC 3.0.24. `package.sh` writes every change from it to `out/package/source/changes-from-vlc-3.0.24.diff`.

## How it fits in VLC

- The plugin answers to the same module names as VLC's own ones, `chromecast` and `cc_demux`, with a higher priority. Its inner modules have names of their own.
- Its demux filter has to keep the short name `cc_demux`, because VLC looks it up by that name.
- The Chromecast and transcode options belong to VLC's own modules. The plugin only declares `sout-chromecast-subtitles`, and leaves out options that an older VLC doesn't have, since `config_ChainParse()` never returns for an unknown one.
- VLC looks for new plugin files each time it starts, so `plugins.dat` is left alone.
- Build with `_WIN32_WINNT=0x0502`, as VideoLAN does.

## How the installer finds VLC

It tries these places and takes the first 64-bit VLC from 3.0.8 up, within 3.0:

1. the folder that the plugin was added to before
2. the folder that VLC's installer wrote in the registry
3. the registered path of `vlc.exe`, for all users and then for this user
4. VLC's entry in the list of installed apps
5. the VLC that opens files
6. the `PATH`
7. `Program Files\VideoLAN\VLC`

If it only finds a VLC that can't be used, it shows that folder and the reason. Any folder can be chosen on that page. `setup.exe /S` installs without windows, and `/S /D=C:\path\to\VLC` sets the folder, without quotes and as the last option.

## Licence

The code from VLC and the changes to it are under the GNU Lesser General Public License, version 2.1 or later: see [COPYING.LIB](COPYING.LIB), and [COPYING](COPYING) for the GPL. [THIRD-PARTY.txt](THIRD-PARTY.txt) covers the other code that ends up in the plugin. VLC is made by VideoLAN, which has no part in this plugin.
