# Base-image med rettet kernel - 17. dec 2026

> Agent/model: `codex` / `GPT-5`. Branch: `firefox-fps-tuning`.

## Status i ét blik

Den nye boks fra 16. december er færdigtestet og accepteret. Arbejdet er
committet som `4d9aeeb`, og base-image-flowet er derefter committet som
`cbac54c`.

Base-image-flowet er nu omlagt, så et nyt `UF`-flash indeholder den rettede
3.10-kernel (`wifi-retry-edidfix`: WiFi-retry, clone3/compat og
HDMI-EDID-fallback) i stedet for vendor-kernel #168 eller den ældre
clone3-kernel:

- `devuan/repack_rkfw.py` repakker RKFW-imaget strømmende.
- `devuan/crc32_rk_host.c` beregner RKAF'ens 4-byte `crc32_rk`.
- `devuan/09_make_emmc_img.sh` tager kernel-bootfilen fra `KERNEL_BOOT` og
  indbygger den sammen med Devuan-rootfs, parameter og resource.

Repakkeren er testet to gange:

1. Uden erstatninger gav den en byte-identisk kopi af den originale
   `update.img`.
2. Med den nye kernel og eksisterende rootfs/resource/parameter gav den et
   image, hvor alle 10 dataentries matchede kilderne, MD5-traileren var
   korrekt, og RKAF `crc32_rk` var `9125ec10`.

Det endelige `devuan/update_devuan.img` er endnu ikke bygget, fordi
`09_make_emmc_img.sh` skal køres med sudo.

## Aftaler og beslutninger

- [udført] Ændringerne fra 16. december er committet som `4d9aeeb`
  (`fix: gør ny GeekBox spillbar og stabil med EDID-fallback`) med
  `Co-authored-by: Codex/GPT-5 <noreply@openai.com>`. (00:02)
- [målt] RKFW/RKAF-formatet: 0x800-alignede dataentries, offset i entry
  +0x60, 2 KiB-blokantal i +0x68, størrelse i +0x6c, 4-byte little-endian
  `crc32_rk` sidst i RKAF og 32 ASCII-hex MD5 sidst i filen. (00:05)
- [udført] `repack_rkfw.py` og `crc32_rk_host.c` er skrevet og testet.
  No-op-repakningen er byte-identisk med originalen. (00:07)
- [udført] `09_make_emmc_img.sh` bruger nu som standard
  `devuan/gpu/kernelbuild/out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img`
  og repakker med den nye kernel. Den nye bootfil er 30.605.312 byte
  (14.944 2 KiB-blokke) og passer i den 32 MiB store boot-partition. (00:09)
- [målt] Testrepakning med den nye kernel flytter `Image/rootfs.img` fra
  `0x29ae000` til `0x2b6e000`; `update.img` bliver 1.522.158.040 byte.
  Alle entries, MD5 og `crc32_rk` bestod verifikationen. (00:10)
- [udført] `testflash.sh`, `provision_game_box.sh`, `docs/boksen/flash.md`
  §11 og `kernelbuild/README.md` er opdateret til det nye flow. (00:12)
- [udført] Base-image-flowet er committet som `cbac54c`
  (`feat: indbyg rettet kernel i base-image-flowet`) med
  `Co-authored-by: Codex/GPT-5 <noreply@openai.com>`. (00:14)
- [afventer] Brugeren skal køre `sudo devuan/09_make_emmc_img.sh`, fordi
  agenten ikke kan indtaste sudo-adgangskoden. (00:12)
- [afventer] Derefter verificeres det færdige `devuan/update_devuan.img`,
  og et nyt base-image kan flashtes og accepttestes. (00:12)

## Næste skridt

1. Kør:

   ```bash
   sudo devuan/09_make_emmc_img.sh
   ```

2. Kontrollér at 09's indbyggede verifikation består (alle entries og
   MD5-trailer), at `Image/ramfs.img` har SHA-256
   `2869aec98b7d99709f304614e407658579d78dd68e574d343f194918416fd2c6`,
   og at repakkerens `crc32_rk`-kontrol er korrekt.

3. Flash et nyt base-image og kør accepttesten:
   tid/NTP, stabil MAC, Ethernet/WiFi, synligt spil, lyd og input.

## Relevante filer

- `devuan/repack_rkfw.py`
- `devuan/crc32_rk_host.c`
- `devuan/09_make_emmc_img.sh`
- `devuan/testflash.sh`
- `docs/boksen/flash.md` §11
- `devuan/gpu/kernelbuild/README.md`
