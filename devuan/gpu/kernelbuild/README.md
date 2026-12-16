# Kernel-rebuild til DDK 1.5 (3.10.79, lollipop_kernel geekbox)

> **Aktuel status (17. dec 2026):** `wifi-retry-edidfix` er den aktuelle
> bootfil til den nye boks og base-imaget (`devuan/update_devuan.img`). Den
> indeholder WiFi-retry, clone3/compat og EDID-fallback. Se afsnittet
> "Aktuel base-image-kernel" nedenfor og
> `docs/log/2026-12-17-base-image-kernel.md`. Statusafsnittet herunder er det
> historiske DDK 1.5-gennembrud fra august 2026.

## Status (26. aug 2026 — FÆRDIG OG VERIFICERET; historik)

Planens præmis om at `mmallow_kernel`/`lollipop_kernel` indeholder 1.5-KM-kilde er
målt FORKERT — begge har `drivers/gpu/rogue` = 1.4@3632228. 1.5-KM findes kun som
præbygget `.ko` (leddaz-dump + mmallow_vendor G6110_64, identiske filer):
`/tmp/ddk15_km/pvrsrvkm_leddaz.ko`, vermagic `3.10.0 SMP preempt mod_unload aarch64`,
**uden modversions** → kan loades på en genbygget kerne uden indbygget PVR-KM.

Korrigeret vej er GENNEMFØRT (26. aug): genbygget 3.10-kernel (PVR FRA, TRACING,
VT, compat-403) → boot → `insmod` 1.5-.ko → 1.5-UM → `shader_ext_test`
draw_buffers OK (ES2+ES3), WebGL OK, `GL_VERSION "OpenGL ES 3.1 build
1.5@3830101"`. "Indbygget fra kilde" kræver en 4.4→3.10-port (ayufan rock64-kernen
har 1.5-kilde, men på 4.4.83) — dagevis arbejde, ikke nødvendigt.

Byg-værktøj: `build_kernel.sh` med `CONFIG_ENABLE`/`CONFIG_DISABLE` + automatisk
compat-403-patch (se fælder). Historiske builds brugte GCC 9; på Debian 13
(Trixie) bruges GCC 12. Byggetræet ligger nu på workspace-disken under
`work/<mode>` og bruger `nproc` jobs, så `/tmp`-tmpfs ikke fyldes.

Fælder (målt): `--enable TRACING` alene virker ikke (promptløs bool) — brug
`ENABLE_DEFAULT_TRACERS`; pak ALTID med `package_bootimg.py` (Rockchip-SHA1-`id`,
ellers lilla frys); 3.10-compat mangler syscall 403 (clock_gettime64) → patchet i
scriptet; `CONFIG_ANDROID_PARANOID_NETWORK` blokerer ikke-root-sockets (inet-
gruppe 3003 på boksen; slå fra i næste byg); bcmdhd mangler (wifi).

## Byg

```bash
sudo apt-get install -y gcc-12-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  u-boot-tools device-tree-compiler bison flex
mkdir -p /tmp/kbcc && ln -sf /usr/bin/aarch64-linux-gnu-gcc-12 /tmp/kbcc/aarch64-linux-gnu-gcc
bash devuan/gpu/kernelbuild/build_kernel.sh baseline
bash devuan/gpu/kernelbuild/package_bootimg.py \
  devuan/gpu/kernelbuild/out/baseline/Image \
  extracted/Image/ramfs.img \
  devuan/gpu/kernelbuild/out/baseline/ramfs-baseline.img
```

Kun kernel-arealet skiftes; ramdisk (initramfs) og second (rk-kernel.dtb + logo)
er de ORIGINALE — dvs. ingen DTB-ændring ved testen.

## Boot-/flash-noter

- RK3368 BootROM booter eMMC først → kernen kommer altid fra eMMC's boot-partition.
- "Boot fra SD" i dette projekt = root på SD (`DI -p` med `root=LABEL=sdrootfs1`
  eller `root=/dev/mmcblk1p1`), kernel stadig fra eMMC.
- Den aktuelle base-image-vej indbygger bootfilen med `09_make_emmc_img.sh` og
  `repack_rkfw.py`, så et nyt `UF`-flash også får kernen.
- Direkte kernelflash som fallback: `upgrade_tool DI -b <ramfs>.img`
  (boot-partitionen, 32 MB) med relativ sti under 100 tegn. Originalen er gemt i
  `extracted/Image/ramfs.img` → rollback = `DI -b` med originalen.

### WiFi power-up-forsøg

`build_kernel.sh` kan overskrive bcmdhd's meget korte SDIO-vindue:

```bash
WIFI_POWERUP_MAX_RETRY=1 WIFI_POWERUP_WAIT_MS=5000 \
WIFI_TURNON_DELAY_MS=500 WIFI_TURNOFF_DELAY_MS=200 \
CONFIG_SRC="$PWD/devuan/gpu/kernelbuild/out/wifi-retry.config" \
  bash devuan/gpu/kernelbuild/build_kernel.sh wifi-retry
```

Dette ændrer kun bcmdhd-timing, ikke PVR-/modulkonfigurationen. `build_kernel.sh`
indeholder også EDID-fallback-rettelsen fra 16. dec 2026: en ugyldig EDID
returnerer nu fejl, så `hdmi_wq_parse_edid()` genprøver og derefter vælger
driverens tilsigtede HDMI-fallback i stedet for DVI. Pak altid den nye `Image`
med `package_bootimg.py`. Den aktuelle base-vej indbygger den via `09`; direkte
`DI -b` er fallback.

Testet 26. nov 2026 på den kendte boks: WiFi-retry-kernen bootede med
`Register interface [wlan0]` og `Firmware up`; WiFi-SSH virkede på
`192.168.0.188`.

### Aktuel base-image-kernel (17. dec 2026)

Den aktuelle base-image-kernel er bygget som `wifi-retry-edidfix`:

```bash
WIFI_POWERUP_MAX_RETRY=1 WIFI_POWERUP_WAIT_MS=5000 \
WIFI_TURNON_DELAY_MS=500 WIFI_TURNOFF_DELAY_MS=200 \
CONFIG_SRC="$PWD/devuan/gpu/kernelbuild/out/wifi-retry.config" \
  bash devuan/gpu/kernelbuild/build_kernel.sh wifi-retry-edidfix
python3 devuan/gpu/kernelbuild/package_bootimg.py \
  devuan/gpu/kernelbuild/out/wifi-retry-edidfix/Image \
  extracted/Image/ramfs.img \
  devuan/gpu/kernelbuild/out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img
```

`09_make_emmc_img.sh` bruger denne bootfil som standard (`KERNEL_BOOT`) og
indbygger den i `update_devuan.img` via `repack_rkfw.py`. Dermed indeholder
et nyt `UF`-flash både WiFi-retry, clone3/compat og EDID-fallback.

- MiniLoader understøtter også fuld SD-boot (ID-block @ sector 64, FW @ 8192) —
  eksperiment (ufarligt, kun SD-skrivning), hvis vi vil undgå eMMC-flash.

## Fælder løst i build-scriptet

- `scripts/gcc-wrapper.py` (python2 + -Werror-politik) fjernes — bygger med GCC 12.
- dtc shipped-filer: `YYLTYPE yylloc` duplikat-definition → lexer patchet til extern.
- kconfig genererede filer findes som `.c_shipped` → ingen bison/flex-regenerering.
