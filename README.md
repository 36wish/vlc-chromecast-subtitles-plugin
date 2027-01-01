# Chromecast subtitles plugin for VLC

An unofficial plugin for VLC 3.0 on Windows, Mac and Linux. When VLC converts a video for a Chromecast, the plugin draws the selected subtitle track on the picture.

## Download

**[Latest release](https://github.com/36wish/vlc-chromecast-subtitles-plugin/releases/latest)**

| Your computer | File | How to add it |
| --- | --- | --- |
| Windows, 64-bit and 32-bit VLC | [Installer](https://github.com/36wish/vlc-chromecast-subtitles-plugin/releases/latest/download/vlc-chromecast-subtitles-plugin-setup.exe) or [zip](https://github.com/36wish/vlc-chromecast-subtitles-plugin/releases/latest/download/vlc-chromecast-subtitles-plugin-windows.zip) | [Windows guide](installer/README.txt) |
| Mac, Apple silicon and Intel | [Zip](https://github.com/36wish/vlc-chromecast-subtitles-plugin/releases/latest/download/vlc-chromecast-subtitles-plugin-mac.zip) | [Mac guide](installer/README-mac.txt) |
| Linux, 64-bit Intel, AMD and ARM | [tar.gz](https://github.com/36wish/vlc-chromecast-subtitles-plugin/releases/latest/download/vlc-chromecast-subtitles-plugin-linux.tar.gz) | [Linux guide](installer/README-linux.txt) |

While this repository is private, these links only work for people who have access to it.

The plugin is one added file. None of VLC's own files are changed or replaced, and VLC goes back to its own Chromecast support when the file is removed. The guides say which VLC versions it works with, its setting, known limits and how it was tested. It has not been tested on real Windows or with a real Chromecast.

When VideoLAN releases a new VLC, [UPDATING.md](UPDATING.md) says how to tell if the plugin needs an update, and how to do it.

## Build

Each system has the same three steps, with its name: `windows`, `linux` or `mac`.

| Step | What it does |
| --- | --- |
| `deps.sh` | Downloads VLC and protobuf into `deps/` and prepares them. Once, and after changing `versions.sh`. |
| `build.sh` | Builds the plugin in `out/` |
| `package.sh` | Makes the files to download, in `out/release` |

**Windows:** on Linux, with mingw-w64. It was done on Ubuntu 24.04.

```sh
sudo apt install build-essential g++-mingw-w64-x86-64 g++-mingw-w64-i686 cmake pkg-config flex bison gettext nsis curl unzip zip git
./deps.sh windows && ./build.sh windows && ./package.sh windows
```

The installer is a 32-bit program, so it runs on 32-bit and 64-bit Windows. It has both plugins in it and adds the one that fits the VLC in the chosen folder.

**Linux:** `linux.sh` does the first two steps for Intel, AMD and ARM in an Ubuntu 20.04 container, so that the plugin works with older systems too. It needs Docker.

```sh
./linux.sh && ./package.sh linux
```

**Mac:** on a Mac with Xcode's command line tools, `cmake` and `pkg-config`. The result works on Apple silicon and Intel.

```sh
./deps.sh mac && ./build.sh mac && ./package.sh mac
```

## Release

GitHub does all of it. [release.yml](.github/workflows/release.yml) builds the three versions, tests them, and publishes them with their checksums:

1. Open [Actions > Release](https://github.com/36wish/vlc-chromecast-subtitles-plugin/actions/workflows/release.yml) and press **Run workflow**.
2. Tick **Publish it as a release**, and press the green **Run workflow** button.

The version comes from `versions.sh`, and the text from `RELEASE-NOTES.md`. Without the tick, it only builds and tests. Pushing a version tag, like `v1.3`, publishes too. It doesn't run for each push, because minutes on a Mac count ten times as much as on Linux.

## Test

The tests cast videos from real VLC programs to a stand-in Chromecast, and check every picture that arrives. [UPDATING.md](UPDATING.md) says what to install for them, and what they can't show.

| Test | VLC |
| --- | --- |
| `tests/prepare.sh 3.0.24 && tests/run.sh all 3.0.24` | VideoLAN's files for Windows, 64-bit and 32-bit, in Wine |
| `tests/installer.sh 3.0.24` | The Windows installer, in Wine. After `package.sh windows`. |
| `tests/linux.sh quick debian:13 fedora:latest` | The VLC of Linux systems, in Docker. After `package.sh linux`. |
| `tests/snap-flatpak.sh` | The Snap and the Flatpak. It installs them on this computer. |
| `tests/mac.sh` | VideoLAN's VLC for Apple silicon and Intel. It replaces VLC in Applications on this Mac. |

## What is where

| Path | What it is |
| --- | --- |
| `versions.sh` | The version of the plugin, and of VLC and protobuf that it's built from |
| `src/chromecast` | VLC's Chromecast output and its demux filter, with the subtitle changes. `cast.cpp` declares all the modules of the plugin. |
| `src/transcode` | VLC's transcode output, changed to give the subtitle decoder the fonts stored in the video file |
| `src/json` | The JSON parser that VLC uses |
| `src/pb` | Made by `protoc` from `src/chromecast/cast_channel.proto` |
| `installer/installer.nsi` | The installer and the uninstaller for Windows |
| `installer/install.sh` | Adds and removes the plugin on Linux and Mac |
| `installer/README*.txt` | The guides for Windows, Linux and Mac |
| `RELEASE-NOTES.md` | The text of the next release |
| `merge-vlc.sh` | Brings the changes of a new VLC release into `src` |
| `tests` | The tests |

`src` comes from VLC 3.0.24. `package.sh` writes every change from it to `out/source/changes-from-vlc-3.0.24.diff`, which is also in the files to download.

## How it fits in VLC

- The plugin answers to the same module names as VLC's own ones, `chromecast` and `cc_demux`, with a higher priority. Its inner modules have names of their own.
- Its demux filter has to keep the short name `cc_demux`, because VLC looks it up by that name.
- The Chromecast and transcode options belong to VLC's own modules. The plugin only declares `sout-chromecast-subtitles`, and leaves out options that an older VLC doesn't have, since `config_ChainParse()` never returns for an unknown one.
- VLC looks for new plugin files each time it starts, so `plugins.dat` is left alone.
- Windows: build with `_WIN32_WINNT=0x0502`, as VideoLAN does.
- Linux: the plugin has its own copies of protobuf and the C++ library and hides them, so that they don't get mixed up with the system's. It answers to `vlc_entry__3_0_0f` and to `vlc_entry__3_0_0ft64`, the name that Debian and Ubuntu use since 2024.
- Mac: the plugin stays outside the VLC app, and VLC finds it through `VLC_PLUGIN_PATH`. A file inside the app breaks its signature, and then macOS doesn't open a VLC that was just downloaded. VLC allows plugins that VideoLAN didn't sign.

## How the Windows installer finds VLC

It tries these places and takes the first VLC from 3.0.8 up, within 3.0. The registry has a 64-bit and a 32-bit part, and it looks in both, the 64-bit one first.

1. the folder that the plugin was added to before
2. the folder that VLC's installer wrote in the registry
3. the registered path of `vlc.exe`, for all users and then for this user
4. VLC's entry in the list of installed apps
5. the VLC that opens files
6. the `PATH`
7. `Program Files\VideoLAN\VLC`, then `Program Files (x86)\VideoLAN\VLC`

If it only finds a VLC that can't be used, it shows that folder and the reason. Any folder can be chosen on that page. `setup.exe /S` installs without windows, and `/S /D=C:\path\to\VLC` sets the folder, without quotes and as the last option.

## Licence

The code from VLC and the changes to it are under the GNU Lesser General Public License, version 2.1 or later: see [COPYING.LIB](COPYING.LIB), and [COPYING](COPYING) for the GPL. [THIRD-PARTY.txt](THIRD-PARTY.txt) covers the other code that ends up in the plugin. VLC is made by VideoLAN, which has no part in this plugin.
