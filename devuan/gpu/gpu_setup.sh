#!/bin/bash
# gpu_setup.sh — gør en NYFLASHET boks GPU-klar. KØRES PÅ LAPTOPPEN.
#
# Brug:   devuan/gpu/gpu_setup.sh <boks-ip> [kilde-boks-ip]
#
# Til en komplet spilklar boks brug hellere:
#   devuan/gpu/provision_game_box.sh <ny-ip> [kilde-ip]
# De færdigkompilerede binærer (test_triangle, system_shim.so, gpu_up.sh)
# hentes fra source-cache, hvis den findes. Ellers hentes de fra kilde-boksen.
# Dermed kan installationen køre, efter kilde-boksen er slukket og kablet
# flyttet til den nye boks.
#
# Forudsætninger: boksen er flashet med det nuværende image (09/testflash.sh) —
# parameteren har cma=128M, og myinit monterer /system automatisk når system.img
# findes. Imaget rummer IKKE selve GPU-stakken (rootfs 1,4 GB, 84 % fuld med
# firefox — system.img alene er ~200 MB); den lægges på her i stedet.
#
# Bagefter: STRØM-CYKL boksen (se DOK §5.15 — HDMI vågner kun på den måde efter
# GPU-sessioner, og myinit skal køre for at montere /system).
set -euo pipefail
BOX=${1:?brug: gpu_setup.sh <boks-ip> [kilde-boks-ip]}
SRC=${2:-}
KEY=~/.ssh/geekbox_key
SSH_OPTS=(-F /dev/null -i "$KEY" -o BatchMode=yes -o StrictHostKeyChecking=no
          -o UserKnownHostsFile=/dev/null)
SCP_OPTS=(-F /dev/null -i "$KEY" -o BatchMode=yes -o StrictHostKeyChecking=no
          -o UserKnownHostsFile=/dev/null)
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
VENDOR="$REPO/vendor_root"
HERE="$(cd "$(dirname "$0")" && pwd)"

echo "== 1. vendors system.img (~200 MB) til /usr/local/share/libhybris =="
if [ -f "$HERE/source-cache/system.img" ]; then
    SYSTEM_IMG="$HERE/source-cache/system.img"
    echo "   bruger kildens færdigpatchede system.img fra source-cache"
else
    SYSTEM_IMG="$VENDOR/usr/local/share/libhybris/system.img"
    echo "   source-cache/system.img mangler; bruger vendor_root-imaget"
fi
ssh "${SSH_OPTS[@]}" "root@$BOX" 'mkdir -p /usr/local/share/libhybris'
local_size=$(stat -c %s "$SYSTEM_IMG")
local_sha=$(sha256sum "$SYSTEM_IMG" | awk '{print $1}')
remote_size=$(ssh "${SSH_OPTS[@]}" "root@$BOX" \
    'stat -c %s /usr/local/share/libhybris/system.img 2>/dev/null || echo 0')
remote_sha=$(ssh "${SSH_OPTS[@]}" "root@$BOX" \
    'sha256sum /usr/local/share/libhybris/system.img 2>/dev/null | awk "{print \$1}"')
if [ "$remote_size" = "$local_size" ] && [ "$remote_sha" = "$local_sha" ]; then
    echo "   system.img er allerede overført og verificeret ($local_size byte)"
else
    ssh "${SSH_OPTS[@]}" "root@$BOX" \
        'mountpoint -q /system && umount /system || true'
    SYSTEM_IMG_GZ="$HERE/source-cache/system.img.gz"
    if [ -f "$SYSTEM_IMG_GZ" ]; then
        local_gz_sha=$(sha256sum "$SYSTEM_IMG_GZ" | awk '{print $1}')
        scp "${SCP_OPTS[@]}" "$SYSTEM_IMG_GZ" \
            "root@$BOX:/tmp/geekbox-system.img.gz"
        remote_gz_sha=$(ssh "${SSH_OPTS[@]}" "root@$BOX" \
            'sha256sum /tmp/geekbox-system.img.gz | awk "{print \$1}"')
        [ "$remote_gz_sha" = "$local_gz_sha" ] || {
            echo "FEJL: komprimeret system.img blev korrupt under overførslen" >&2
            exit 1
        }
        remote_sha=$(ssh "${SSH_OPTS[@]}" "root@$BOX" \
            'gzip -dc /tmp/geekbox-system.img.gz > \
                /usr/local/share/libhybris/system.img.tmp &&
             sha256sum /usr/local/share/libhybris/system.img.tmp |
                 awk "{print \$1}"')
        [ "$remote_sha" = "$local_sha" ] || {
            echo "FEJL: udpakket system.img har forkert hash" >&2
            exit 1
        }
        ssh "${SSH_OPTS[@]}" "root@$BOX" \
            'mv -f /usr/local/share/libhybris/system.img.tmp \
                   /usr/local/share/libhybris/system.img &&
             rm -f /tmp/geekbox-system.img.gz'
        echo "   system.img overført, udpakket og hash-verificeret"
    else
        scp "${SCP_OPTS[@]}" "$SYSTEM_IMG" \
            "root@$BOX:/usr/local/share/libhybris/"
        remote_sha=$(ssh "${SSH_OPTS[@]}" "root@$BOX" \
            'sha256sum /usr/local/share/libhybris/system.img | awk "{print \$1}"')
        [ "$remote_sha" = "$local_sha" ] || {
            echo "FEJL: system.img blev korrupt under overførslen" >&2
            exit 1
        }
        echo "   system.img overført og hash-verificeret"
    fi
fi

echo "== 2. hybris-broer til /opt/hybris =="
GPU_LIBS="$HERE/source-cache/gpu-libs.tar.gz"
if [ -f "$GPU_LIBS" ]; then
    echo "   bruger kildens færdigpatchede GPU-biblioteker fra source-cache"
    scp "${SCP_OPTS[@]}" "$GPU_LIBS" "root@$BOX:/tmp/geekbox-gpu-libs.tar.gz"
    ssh "${SSH_OPTS[@]}" "root@$BOX" \
        'tar --overwrite -xzf /tmp/geekbox-gpu-libs.tar.gz -C / &&
         rm -f /tmp/geekbox-gpu-libs.tar.gz'
else
    echo "   source-cache/gpu-libs.tar.gz mangler; bruger vendor_root"
    STAGE=$(mktemp -d)
    cp -a "$VENDOR/usr/local/lib"/libhybris-common.so* \
          "$VENDOR/usr/local/lib"/libEGL.so* \
          "$VENDOR/usr/local/lib"/libGLESv1_CM.so* \
          "$VENDOR/usr/local/lib"/libGLESv2.so* \
          "$VENDOR/usr/local/lib"/libhybris-hwcomposerwindow.so* \
          "$VENDOR/usr/local/lib"/libhybris-eglplatformcommon.so* \
          "$VENDOR/usr/local/lib"/libandroid-properties.so* \
          "$VENDOR/usr/local/lib"/libhardware.so* \
          "$VENDOR/usr/local/lib"/libsync.so* \
          "$STAGE/"
    cp -a "$VENDOR/usr/local/lib/libhybris" "$STAGE/"
    python3 "$HERE/patch_hwc_usage.py" \
        "$STAGE/libhybris-hwcomposerwindow.so.1.0.0"
    ssh "${SSH_OPTS[@]}" "root@$BOX" \
        'mkdir -p /opt/hybris /usr/local/lib/libhybris'
    scp "${SCP_OPTS[@]}" -r "$STAGE"/* "root@$BOX:/opt/hybris/"
    ssh "${SSH_OPTS[@]}" "root@$BOX" \
        'cp /opt/hybris/libhybris/*.so /usr/local/lib/libhybris/'
    rm -rf "$STAGE"
fi

echo "== 2b. udev-regler for GPU-enheder =="
ssh "${SSH_OPTS[@]}" "root@$BOX" 'mkdir -p /etc/udev/rules.d'
for rule in "$HERE/udev/"*-webgl.rules; do
    [ -f "$rule" ] || continue
    scp "${SCP_OPTS[@]}" "$rule" "root@$BOX:/etc/udev/rules.d/"
done
ssh "${SSH_OPTS[@]}" "root@$BOX" \
    'chmod 644 /etc/udev/rules.d/99-*-webgl.rules &&
     udevadm control --reload-rules 2>/dev/null || true'

echo "== 3. headere (kun nødvendige hvis der skal BYGGES på boksen) =="
TAR=$(mktemp)
(cd "$VENDOR/usr/local/include" && tar czf "$TAR" .)
ssh "${SSH_OPTS[@]}" "root@$BOX" 'mkdir -p /usr/local/include'
ssh "${SSH_OPTS[@]}" "root@$BOX" 'tar xzf - -C /usr/local/include' < "$TAR"
rm -f "$TAR"

echo "== 4. færdige binærer fra kilde-boksen =="
SOURCE_FILES=(test_triangle system_shim.so gpu_up.sh)
use_cache=1
for f in "${SOURCE_FILES[@]}"; do
    [ -f "$HERE/source-cache/$f" ] || use_cache=0
done
if [ "$use_cache" = 1 ]; then
    echo "   bruger lokal source-cache"
    for f in "${SOURCE_FILES[@]}"; do
        scp "${SCP_OPTS[@]}" "$HERE/source-cache/$f" "root@$BOX:/root/$f"
    done
elif [ -n "$SRC" ]; then
    echo "   source-cache er ufuldstændig; henter fra $SRC"
    for f in "${SOURCE_FILES[@]}"; do
        scp "${SCP_OPTS[@]}" "root@$SRC:/root/$f" "root@$BOX:/root/"
    done
else
    echo "FEJL: source-cache mangler $HERE/source-cache og ingen kilde-IP er angivet" >&2
    exit 1
fi
ssh "${SSH_OPTS[@]}" "root@$BOX" \
    'chmod 755 /root/test_triangle /root/system_shim.so /root/gpu_up.sh'

echo "== 5. sikr at myinit monterer /system (idempotent — ældre images) =="
scp "${SCP_OPTS[@]}" "$HERE/diagnostik/patch_myinit.py" "root@$BOX:/root/"
ssh "${SSH_OPTS[@]}" "root@$BOX" 'python3 /root/patch_myinit.py'

echo
echo "FÆRDIG. Strøm-cykl nu boksen — ved næste boot monterer myinit /system selv."
echo "Bagefter (X skal stoppes under GPU-brug):"
echo "  ssh -i $KEY root@$BOX 'sh /root/gpu_up.sh'"
echo "  ssh -i $KEY root@$BOX 'service nodm stop'"
echo "  ssh -i $KEY root@$BOX 'LD_PRELOAD=/root/system_shim.so LD_LIBRARY_PATH=/opt/hybris EGL_PLATFORM=hwcomposer /root/test_triangle'"
echo "Husk: hwc og X kan ikke deles om skærmen — HDMI kræver strøm-cyklus bagefter (DOK §5.15)."
