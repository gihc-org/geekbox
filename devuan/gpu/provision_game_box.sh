#!/bin/bash
# Provisionér en nyflashet GeekBox med den kendte GPU-/Firefox-/spilruntime.
#
# Forudsætning: basen er flashet med devuan/testflash.sh, boksen er bootet, og
# SSH virker som root.
#
# Brug:
#   bash devuan/gpu/provision_game_box.sh <ny-ip> [kilde-ip]
#
# Kør scriptet fra laptoppen. system.img og vendor-broerne tages fra
# vendor_root. Hvis kilde-IP er angivet, eksporteres game-runtime først fra
# den kendte gode boks. Uden kilde-IP bruges den eksisterende game-kit og
# source-cache, så kun den nye boks skal være på netværket.
set -euo pipefail

TARGET=${1:?brug: provision_game_box.sh <ny-ip> [kilde-ip]}
SOURCE=${2:-}
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
KEY=${SSHKEY:-$HOME/.ssh/geekbox_key}
KIT=${GAME_KIT_DIR:-$HERE/game-kit}
SSH_OPTS=(-F /dev/null -i "$KEY" -o BatchMode=yes
          -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null)
SCP_OPTS=(-F /dev/null -i "$KEY" -o StrictHostKeyChecking=no
          -o UserKnownHostsFile=/dev/null)

ssh "${SSH_OPTS[@]}" "root@$TARGET" 'test "$(id -u)" = 0'
if [ -n "$SOURCE" ]; then
    ssh "${SSH_OPTS[@]}" "root@$SOURCE" 'test "$(id -u)" = 0'
fi

echo "== 1/6: GPU-system.img og vendor-broer =="
if [ -n "$SOURCE" ]; then
    bash "$HERE/gpu_setup.sh" "$TARGET" "$SOURCE"
else
    bash "$HERE/gpu_setup.sh" "$TARGET"
fi

echo "== 2/6: brug game-runtime =="
if [ -n "$SOURCE" ]; then
    bash "$HERE/export_game_kit.sh" "$SOURCE" "$KIT"
else
    test -f "$KIT/game-runtime.tar.gz" || {
        echo "FEJL: $KIT/game-runtime.tar.gz mangler; angiv en kilde-IP" >&2
        exit 1
    }
    gzip -t "$KIT/game-runtime.tar.gz"
    echo "   bruger lokal game-kit fra $KIT"
fi

echo "== 3/6: installér game-runtime på $TARGET =="
scp "${SCP_OPTS[@]}" "$KIT/game-runtime.tar.gz" \
    "root@$TARGET:/tmp/game-runtime.tar.gz"
ssh "${SSH_OPTS[@]}" "root@$TARGET" \
    'tar --overwrite -xzf /tmp/game-runtime.tar.gz -C / && rm -f /tmp/game-runtime.tar.gz'

echo "== 4/6: installér fælles launcher og ikon =="
BOXIP=$TARGET bash "$HERE/eglplatform_x11/install_local_launcher.sh"

echo "== 5/6: installer aktuel myinit og tidsfix =="
ssh "${SSH_OPTS[@]}" "root@$TARGET" 'mkdir -p /usr/local/sbin'
scp "${SCP_OPTS[@]}" "$REPO/devuan/myinit.sh" \
    "root@$TARGET:/root/myinit.sh"
scp "${SCP_OPTS[@]}" "$REPO/devuan/clock_sync.sh" \
    "root@$TARGET:/usr/local/sbin/geekbox-clock-sync"
scp "${SCP_OPTS[@]}" "$REPO/devuan/chrony-geekbox.sources" \
    "root@$TARGET:/etc/chrony/sources.d/geekbox-fixed.sources"
scp "${SCP_OPTS[@]}" "$REPO/devuan/gpu/patch_glxtest.py" \
    "root@$TARGET:/root/patch_glxtest.py"

ssh "${SSH_OPTS[@]}" "root@$TARGET" '
set -e
chmod 755 /root/myinit.sh /usr/local/sbin/geekbox-clock-sync
python3 /root/patch_glxtest.py /usr/lib/firefox-esr/glxtest \
    --backup /root/glxtest.orig
python3 /root/patch_glxtest.py /usr/lib/firefox-esr/glxtest --check
getent group inet >/dev/null || groupadd -g 3003 inet
usermod -g inet _chrony
usermod -aG video,tty,inet kristian
service chrony restart
geekbox-clock-sync sync || true
chown -R kristian:kristian /home/kristian/ffprof
chmod 755 /root/start_game_all.sh /root/play_fast_game.sh \
    /root/start_cyan_probe.sh /root/ensure_audio.sh /root/kill_firefox.sh \
    /root/kill_bidi.sh /root/x_resize /root/gpu_up.sh
chmod 755 /usr/local/lib/libhybris/eglplatform_x11.so
messagebus_gid=$(getent group messagebus | cut -d: -f3)
test -n "$messagebus_gid"
chown root:messagebus /usr/lib/dbus-1.0/dbus-daemon-launch-helper
chmod 4754 /usr/lib/dbus-1.0/dbus-daemon-launch-helper
test "$(stat -c "%u:%g:%a" /usr/lib/dbus-1.0/dbus-daemon-launch-helper)" = \
    "0:$messagebus_gid:4754"
visudo -cf /etc/sudoers.d/geekbox-game >/dev/null
flock -n /run/lock/geekbox-subway-surfers.lock true
'

echo "== 6/6: verifikation =="
ssh "${SSH_OPTS[@]}" "root@$TARGET" '
set -e
date "+tid: %F %T %Z"
test -f /usr/local/share/libhybris/system.img
test -x /root/start_game_all.sh
test -x /usr/local/bin/subway-surfers
test -f /usr/local/lib/libhybris/eglplatform_x11.so
test -f /usr/local/lib/firefox-webgl/system_shim.so
test -f /home/kristian/ffprof/user.js
test "$(id -g _chrony)" = 3003
id kristian | grep -q "(video)"
id kristian | grep -q "(tty)"
id kristian | grep -q "(inet)"
for rule in console ion pvr_sync pvrsrvkm video_state; do
    test -f "/etc/udev/rules.d/99-$rule-webgl.rules"
done
python3 /root/patch_glxtest.py /usr/lib/firefox-esr/glxtest --check
messagebus_gid=$(getent group messagebus | cut -d: -f3)
test "$(stat -c "%u:%g:%a" /usr/lib/dbus-1.0/dbus-daemon-launch-helper)" = \
    "0:$messagebus_gid:4754"
if ! lsmod | grep -q "^pvrsrvkm"; then
    if ! insmod /root/pvrsrvkm_leddaz.ko; then
        echo "FEJL: GPU-modulet kan ikke loades på denne kernel." >&2
        echo "Flash den rettede kerne devuan/gpu/kernelbuild/out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img" >&2
        echo "med upgrade_tool DI -b (relativ sti), eller flash et nyt base-image." >&2
        exit 1
    fi
fi
echo "runtime installeret"
'

cat <<EOF
FÆRDIG.

Næste skridt:
  1. Klik "Subway Surfers" på skrivebordet, eller kør:
       runuser -u kristian -- env HOME=/home/kristian USER=kristian \
         LOGNAME=kristian DISPLAY=:0 XDG_RUNTIME_DIR=/run/user/1000 \
         LANG=da_DK.UTF-8 /usr/local/bin/subway-surfers
  2. Ved næste reboot sætter myinit stabil MAC fra CPU-serial og gendanner/
     synkroniserer tiden via gatewayens HTTP-Date.

Diagnostik på den nye boks:
  /tmp/geekbox-start-game.log
  /root/clock-sync.log
EOF
