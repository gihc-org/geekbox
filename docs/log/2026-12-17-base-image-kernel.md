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

Det endelige `devuan/update_devuan.img` er nu bygget med sudo og verificeret:

```text
filstørrelse : 1.522.158.040 byte
SHA-256      : f5a01e26c3edf7ddc101cec15383e8361211f387214853b698814bf21a7e755d
RKAF crc32_rk: 20ff86f5
MD5-trailer  : 550093572e673da5baa9911523e49c47
```

Den nye boot-entry er 30.605.312 byte (14.944 2 KiB-blokke), og
`Image/rootfs.img` ligger nu på `0x2b6e000`.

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
- [udført] Brugeren kørte `sudo devuan/09_make_emmc_img.sh`.
  Alle 09-verifikationer bestod, inklusive den nye boot-entry og MD5. (00:22)
- [målt] Uafhængig kontrol bestod: filstørrelse 1.522.158.040 byte,
  SHA-256 `f5a01e26...`, `Image/ramfs.img` matcher
  `ramfs-wifi-retry-edidfix.img`, parameteren er korrekt nul-padded,
  MD5-traileren matcher, RKAF `crc32_rk` er `20ff86f5`, og DTB-kontrollerne
  viser `uboot-logo-on=1` og `disp-policy=2` i begge kopier. (00:24)
- [afventer] Et valgt base-image skal flashes i loader-tilstand og
  accepttestes. Den nuværende nye boks på `192.168.0.189` virker allerede;
  en reflash af den vil rydde rootfs og kræve ny provisioning. (00:25)
- [udført] Den aktive dokumentation er afstemt med fundene fra 16.-17. dec:
  skærmforløb, DNS/WiFi-hændelsen, EDID-forklaringen, kernebyg, flashfælden,
  udev/tty/IMGegl, lydruntime og det nye base-image-flow. Ældre SD- og
  augustafsnit er bevaret og markeret som historik. (00:28)

## Næste skridt

1. Sæt den ønskede boks i loader-tilstand og flash det allerede byggede
   base-image (relativ billedsti):

   ```bash
   sudo Linux_Upgrade_Tool_v1.23/Linux_Upgrade_Tool_v1.23/upgrade_tool \
     uf devuan/update_devuan.img
   ```

2. Start boksen normalt, find IP med `bash devuan/find_box.sh`, og
   provisionér GPU-/spilruntime hvis boksen er nyflashet:

   ```bash
   bash devuan/gpu/provision_game_box.sh <ny-ip>
   ```

3. Kør accepttesten:
   tid/NTP, stabil MAC, Ethernet/WiFi, synligt spil, lyd og input.

   Bemærk: En reflash af den allerede fungerende boks på `192.168.0.189`
   rydder dens nuværende rootfs og kræver ny provisioning.

## Relevante filer

- `devuan/repack_rkfw.py`
- `devuan/crc32_rk_host.c`
- `devuan/09_make_emmc_img.sh`
- `devuan/testflash.sh`
- `docs/boksen/flash.md` §11
- `devuan/gpu/kernelbuild/README.md`
