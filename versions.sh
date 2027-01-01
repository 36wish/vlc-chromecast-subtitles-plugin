# What the build uses. UPDATING.md says when and how to change it.
PLUGIN_VERSION=1.3

# The VLC release that src/ is based on. VideoLAN publishes the SHA-256 of the source
# next to it, as vlc-VERSION.tar.xz.sha256.
VLC_VERSION=3.0.24
VLC_SHA256=e7cab503d1d7d5849b89d2cf0e1ee60d0ef6d012407791b644b9cfc0cc225fdf
# VideoLAN's Windows package on nuget.org, for libvlccore.dll to link with. Usually the
# same release, but any earlier 3.0 release works too if that one is not there (yet).
LIBVLC_VERSION=3.0.24
LIBVLC_SHA256=3da3f37ee2b2b10e5c788d830a3b513658c36521ea1b0f966ed86eb69f41ef3c

# Has to be the version of the protoc program that is installed
PROTOBUF_VERSION=3.21.12
PROTOBUF_SHA256=930c2c3b5ecc6c9c12615cf5ad93f1cd6e12d0aba862b572e076259970ac3a53

# Linux: where linux.sh builds the plugin. The oldest glibc that the plugin works with comes from it.
LINUX_IMAGE=ubuntu:20.04@sha256:8feb4d8ca5354def3d8fce243717141ce31e2c428701f6682bd2fafe15388214
# Mac: the oldest macOS for the plugin
MAC_MINIMUM=10.13
# VideoLAN's VLC for Mac, which the tests use
VLC_MAC_ARM64_SHA256=64a89d93cdd30b0e97131743e246373db82d6826ea882d265d46d74b136da2b7
VLC_MAC_INTEL64_SHA256=1ef6c903e2dc026d4e58ddf7b2a9ed0eb6f8caf80a9a9f46f96490340b962707
# What the tests on a Mac check the videos with, from pypi.org
TEST_NUMPY=2.6.0
TEST_FFMPEG=0.8.2
