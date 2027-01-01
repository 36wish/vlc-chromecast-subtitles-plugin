#!/bin/bash
# linux.sh all|quick IMAGE...: for each Docker image (ubuntu:24.04, debian:13, fedora:latest,
# archlinux:latest, ...) installs that system's own VLC, adds the plugin from out/release with
# install.sh as a normal user, casts, removes it, and checks that nothing is left.
# Needs linux.sh in the main folder and package.sh linux to have run, and ffmpeg and numpy here.
T=$(cd "$(dirname "$0")" && pwd); mode=$1; shift; mkdir -p "$T/work"; cd "$T/work" || exit 1
[ -f media/mpeg2.mkv ] && [ -f certs/key.pem ] || "$T/native.sh" /bin/true >/dev/null
rm -rf out; mkdir -p out; chmod 777 out; failed=0
cat > in-container.sh <<'X'
name=$1 mode=$2; exec 3>&1 >/tmp/setup 2>&1
if command -v apt-get; then export DEBIAN_FRONTEND=noninteractive; apt-get -qq update; apt-get -qq install -y vlc python3 sudo fonts-dejavu-core
elif command -v dnf; then
    dnf -y install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm
    dnf -y install --skip-unavailable vlc vlc-plugin-ffmpeg vlc-plugins-freeworld python3 sudo util-linux dejavu-sans-fonts tar gzip findutils
    rpm -qa | grep -i vlc
elif command -v pacman; then pacman -Syu --noconfirm vlc vlc-plugins-all python sudo ttf-dejavu protobuf
elif command -v zypper; then zypper -n install vlc vlc-codecs python3 sudo dejavu-fonts
fi
useradd -m u; echo 'u ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/u; chmod 440 /etc/sudoers.d/u
exec >&3 2>&1
[ -e /usr/bin/vlc ] && command -v su python3 >/dev/null || { tail -n 15 /tmp/setup; exit 1; }
mkdir -p /tmp/w/tests/work; cp -r /plugin/tests/*.sh /plugin/tests/*.py /tmp/w/tests/; cp /plugin/versions.sh /tmp/w/
cp -r /plugin/tests/work/media /plugin/tests/work/certs /tmp/w/tests/work/; cp /plugin/out/release/*-linux.tar.gz /tmp/w/; chown -R u /tmp/w
find / -xdev -name 'lib*vlc*' -o -xdev -path '*/vlc/plugins/*' 2>/dev/null | sort > /tmp/before
su u -c "cd /tmp/w; tar xzf *.tar.gz; cd *-linux; bash install.sh || exit 1; cd ..; tests/native.sh /plugin/out/linux-$(uname -m | sed s/aarch64/arm64/)/play >/dev/null
    CHECK=later NAME=$name tests/run.sh $mode native; CHECK=later NAME=$name tests/run.sh quick app; cp -r tests/work/out/* /out/
    cd *-linux; bash install.sh --remove"
chown -R "$OWNER" /out
find / -xdev -name 'lib*vlc*' -o -xdev -path '*/vlc/plugins/*' 2>/dev/null | sort > /tmp/after; [ "$(cat /tmp/before)" = "$(cat /tmp/after)" ] && echo "nothing left behind"
X
for image in "$@"; do
    name=$(echo "${image##*/}" | sed 's/@.*//; s/[^a-z0-9.]/_/g'); echo "== $image"
    docker run --rm -e OWNER="$(id -u):$(id -g)" -v "$T/..:/plugin:ro" -v "$PWD/out:/out" "$image" bash /plugin/tests/work/in-container.sh "$name" $mode > "log-$name" 2>&1
    tail -n 12 "log-$name"; grep -q "nothing left behind" "log-$name" && ls out/*-$name-* >/dev/null 2>&1 || { echo "FAIL: $image"; failed=1; }
done
"$T/run.sh" check || failed=1
exit $failed
