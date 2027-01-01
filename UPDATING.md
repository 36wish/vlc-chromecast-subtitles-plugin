# Updating the plugin when VLC updates

The plugin holds changed copies of three parts of VLC: its Chromecast output, its transcode output and its JSON parser. It replaces VLC's own Chromecast output while it's installed. So when VideoLAN fixes something in those parts, people with the plugin don't get the fix until it's in here too.

Everything here runs on Linux. The examples go from VLC 3.0.24 to 3.0.25, which stands for whatever release is new.

## 1. Does it need an update at all?

The plugin is made for VLC 3.0, and VLC 3.0 releases all load each other's plugins. The installer also accepts any newer 3.0 release. So a new release normally works right away, and there are two questions to answer.

**Does the current plugin work with the new VLC?** Set up the repo as in [README.md](README.md), then:

```sh
sudo dpkg --add-architecture i386 && sudo apt update
sudo apt install wine wine32:i386 ffmpeg python3-numpy openssl fonts-dejavu-core
./deps.sh && ./build.sh
tests/prepare.sh 3.0.25
tests/run.sh all 3.0.25
```

`prepare.sh` gets VideoLAN's Windows files from [nuget.org](https://www.nuget.org/packages/VideoLAN.LibVLC.Windows). The package can come later than the release, and there can be a second one for the same release, like 3.0.23.1 for 3.0.23.

**Did VLC change the code that the plugin copied?** Get both sources and compare them:

```sh
cd deps    # has vlc-3.0.24 from deps.sh
curl -fLO https://download.videolan.org/pub/videolan/vlc/3.0.25/vlc-3.0.25.tar.xz
curl -fL https://download.videolan.org/pub/videolan/vlc/3.0.25/vlc-3.0.25.tar.xz.sha256
sha256sum vlc-3.0.25.tar.xz    # has to be the same
tar xf vlc-3.0.25.tar.xz
for d in stream_out/chromecast stream_out/transcode misc/webservices; do
    diff -ru vlc-3.0.24/modules/$d vlc-3.0.25/modules/$d
done
cd ..
```

| Tests pass | VLC changed those files | What to do |
| --- | --- | --- |
| yes | no | Nothing has to be rebuilt. Add the version to the list of tried versions in `installer/README.txt` at the next release. |
| yes | yes | Update, steps 2 to 6, so that people get VLC's fixes. |
| no | either | Find the cause first. [Traps](#traps) has the ones met so far. Then update. |

## 2. Bring in VLC's changes

Commit what you have first, so that the merge can be undone.

1. In `versions.sh`, set `VLC_VERSION` to the new release and `VLC_SHA256` to its checksum. Set `LIBVLC_VERSION` and `LIBVLC_SHA256` for the nuget.org package: that site shows no SHA-256, so download the file, run `sha256sum` on it, and use that. If the package isn't there yet, leave these two as they are.
2. Run `./deps.sh`. It keeps the old source in `deps/`, which the merge needs. If `deps/` is empty, run it once with the old `versions.sh` first.
3. Run the merge, with the old release first:

   ```sh
   ./merge-vlc.sh 3.0.24 3.0.25
   ```

   For each file it takes the difference between the two VLC releases and puts it into ours, so our changes stay. It lists what it merged, new and removed files, conflicts, and changes in how VLC compiles these files.
4. Solve the conflicts. In the files they are marked with `<<<<<<< plugin`, `||||||| old VLC`, `=======` and `>>>>>>> new VLC`. Keep our version, and add to it what changed between "old VLC" and "new VLC".
5. Read `git diff`. A merge without conflicts can still be wrong.

What to look for in the result:

- **A new option** in the module descriptor in `src/chromecast/cast.cpp` always gives a conflict, because our descriptor replaced VLC's. Keep ours, without the option. VLC's own module already declares it, and two can't. If the code reads the option, its name has to be in `ppsz_sout_options`.
- **A new file** is copied into `src/`. `build.sh` compiles every `.c` and `.cpp` file in those folders, so check that VLC does too.
- **New names for modules.** Our inner modules are `cast_subtitles_proxy`, `cast_subtitles_http` and `cast_subtitles_transcode`. If VLC's code starts to use `chromecast-proxy`, `chromecast-http` or `transcode` in a new place, change it there.
- **A new library** in VLC's build of these parts has to go in `build.sh` and `deps.sh`.

### What our changes are

`./package.sh` writes them all to `out/package/source/changes-from-vlc-VERSION.diff`. That file is the best way to see what has to survive a merge. In short:

- `cast.cpp` takes the subtitle track, puts it in the conversion to H.264 or VP8 so that it's drawn on the picture, holds back audio and video for up to a second so that no subtitle comes too late, and remembers the current subtitle when the stream restarts.
- `chromecast_demux.cpp` and the other Chromecast files keep that restart at the right place, and work with older VLC releases.
- `transcode/` gives the subtitle decoder the fonts that are stored in the video file.

## 3. Build

```sh
./build.sh
```

It makes the 64-bit and the 32-bit plugin. Always release both. If it says that something "was not declared", VLC renamed it or moved it: search the new source for it.

**protobuf:** the installed `protoc` and `PROTOBUF_VERSION` in `versions.sh` have to be the same version, and `deps.sh` stops if they aren't. When the build computer gets a newer `protoc`, change `PROTOBUF_VERSION` and its checksum with it. This has nothing to do with the protobuf in VLC.

## 4. Test

```sh
tests/prepare.sh 3.0.8 3.0.11 3.0.16 3.0.20 3.0.25    # after each build, since it also copies the new plugin
tests/run.sh all 3.0.25
tests/run.sh quick 3.0.8 3.0.11 3.0.16 3.0.20
./package.sh
tests/installer.sh 3.0.25
```

| Script | What it does |
| --- | --- |
| `tests/prepare.sh` | Gets VLC files, makes the test videos and sets up Wine, all in `tests/work` |
| `tests/run.sh` | Casts from VLC under Wine to a stand-in Chromecast, 32-bit and 64-bit. `all` covers the kinds of subtitles and things like seeking, switching, pausing and recasting. |
| `tests/installer.sh` | Installs, moves and uninstalls on a 64-bit and a 32-bit Windows folder |
| `tests/chromecast.py` | The stand-in Chromecast, which saves the video that arrives |
| `tests/check.py` | Checks on every picture of that video whether the right subtitle is on it |
| `tests/media.py`, `tests/play.c` | Make the test videos, and play them with VLC's library |

When a cast fails, its folder in `tests/work/out` has VLC's log (`vlc`), what the Chromecast saw (`log`) and the videos.

These tests can't show everything. They don't cover finding a Chromecast on the network, how a real one behaves, real Windows, or the installer's windows. So before a release, also:

- run the installer on Windows, and look at its pages
- cast a video with subtitles to a real Chromecast, then seek, switch subtitles and stop
- check that the video stops by itself at the end

## 5. Change the version and the texts

| Where | What |
| --- | --- |
| `versions.sh` | `PLUGIN_VERSION`. The installer, the list of apps and the file's properties take it from there. |
| `installer/README.txt` | The VLC versions that were tried, "newer than 3.0.24", and the VLC release that the source is based on |
| `README.md` | The VLC release that `src` comes from |
| `installer/installer.nsi` | Only if the range of VLC versions changes: the check and its messages are in the function `LookAtVlc` |

There is also a page outside the repo with all the texts that people see. Change it along with them.

## 6. Release

```sh
./package.sh
git add -A && git commit && git push
```

`out/` then has the installer and the zip. The zip has the source in it, which the licence asks for, so hand out both.

## Traps

Each of these cost time once.

- **Casting hangs at the start.** `config_ChainParse()` never returns for an option that VLC doesn't know. `device-name` only exists from 3.0.24, so the plugin asks VLC which options it has before it uses them. Keep that code.
- **A crash, or no connection, on old releases.** `struct pollfd` has 32-bit fields in VLC up to at least 3.0.11 and 16-bit ones by 3.0.16. `chromecast_communication.cpp` has a union that fits both.
- **`_WIN32_WINNT` has to stay `0x0502`**, the value VideoLAN builds 3.0 with. A higher one changes `struct pollfd` again.
- **VLC ignores the plugin.** It needs the priority above VLC's own module, and the demux filter has to keep the short name `cc_demux`, because VLC looks it up by that name.
- **Don't touch `plugins.dat`.** VLC finds new plugin files each time it starts.
- **3.0.7 and older are refused on purpose.** With 3.0.0, 3.0.4 and 3.0.6 a cast didn't stop at the end. 3.0.0 did that without the plugin too.
- **The nuget.org packages from 3.0.21 on have no x264 encoder**, which the normal VLC does have. `prepare.sh` copies it from 3.0.20. Without it, the tests try something that people don't have.
- **Wine has no Arial**, which VLC draws subtitles with. `prepare.sh` puts another font in its place, otherwise no text shows up.
- **Wine crashes with some environment variables set**, so the scripts start it with an empty environment.
- **The installer and 32-bit Windows.** `SetRegView 64` made writing to the registry fail there, so the uninstall entry was missing. Use the `RegView64` macro.
- **Quotes disappear in `$INSTDIR`.** NSIS takes them out, so read paths from the registry into another variable first.

## VLC 4

This plugin can't be updated to VLC 4 by merging. VLC 4 only loads plugins that are made for it, and the code around these parts is different: the clock, the way modules are declared, and the stream output itself. Our installer refuses VLC 4 for that reason.

It would be a new port:

- VLC's development code has this feature half written in its Chromecast output, switched off with `CC_ENABLE_SPU`. That's the place to start, rather than from `src/` here.
- The branch `chromecast-subtitles` of `36wish/vlc` has the feature for VLC 4 as a change to VLC itself. It also changes code outside the Chromecast and transcode parts. A plugin can't do that, so someone has to check first if it's possible without those changes.
- Until VLC 4 is released, its plugin interface can change at any time, and then the plugin has to be built again.
- The installer's version check has to change too. Keep the 3.0 plugin next to it, for people who stay on VLC 3.0.

## Has this been tried?

Yes, on 1 January 2027, with releases that were already out. The plugin was taken back from 3.0.24 to 3.0.20, built, and tried with VLC 3.0.20. Then steps 2 to 4 took it from 3.0.20 to 3.0.24. Eight files merged by themselves. `cast.cpp` had one conflict, in the module descriptor, from the new option `device-name`. The result was the same code as the plugin that was written for 3.0.24, and it passed the tests.

Going back needed one change by hand, because 3.0.20 doesn't have `VLC_TICK_FROM_SEC`. Not tried: a release newer than 3.0.24, a change of protobuf version, downloading from download.videolan.org (that site was blocked there, so VLC's source came from Ubuntu, and its checksum wasn't compared with VideoLAN's), and anything for VLC 4.
