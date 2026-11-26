# WiFi på den gode boks - session-notat 26. nov 2026

> Agent/model: `codex` / `GPT-5`. Branch: `firefox-fps-tuning`.

## Status i ét blik

WiFi-regressionen er løst med den byggede retry-kernel. Den gode boks har
været gennem to kolde starter med `Register interface [wlan0]` og
`Firmware up`; Subway Surfers startede også fra skrivebordsikonet.

Efter Ethernet-kablet blev flyttet til den nye boks, opstod en anden fejl:
den nu carrierløse `eth0` beholdt sin IP og en primær default-rute. WiFi
ruten med lavere prioritet blev derfor ikke brugt, og DNS/internet svigtede.
En manuel sletning svarede `No such process`, fordi ruten allerede var
forsvundet; den aktuelle rute-/DNS-tilstand er ikke endeligt verificeret.

## Aftaler og beslutninger

- [aftalt] Den gode boks skal have fungerende WiFi, før arbejdet med den nye
  boks fortsætter. (00:10)
- [målt] Seneste boot 26. nov kl. 00:07 giver fortsat SDIO-timeout efter en
  ny strømtilslutning. (00:07)
- [målt] `bcmdhd` er bygget med `POWERUP_MAX_RETRY = 0` og
  `POWERUP_WAIT_MS = 2000`. (00:08)
- [foreslået, forkastet] Stærkere 5 V-forsyning var en indledende hypotese;
  brugeren vurderede, at den eksisterende 2,4 A-forsyning har virket stabilt
  længe. (00:10)
- [udført] WiFi-retry-kernen blev bygget med længere power-up-vindue.
  (02:29)
- [udført] Brugeren vurderer, at den eksisterende 2,4 A-forsyning ikke er
  årsagen; den har virket stabilt længe. Strøm er derfor ikke primær
  hypotese længere. (00:10)
- [udført] WiFi-retry-kernen er bygget isoleret med GCC-9:
  `WIFI_POWERUP_MAX_RETRY=1`, `WIFI_POWERUP_WAIT_MS=5000`,
  `WIFI_TURNON_DELAY_MS=500` og `WIFI_TURNOFF_DELAY_MS=200`. (02:29)
- [udført] Bootfil:
  `devuan/gpu/kernelbuild/out/wifi-retry/ramfs-wifi-retry.img`,
  30.638.080 byte, SHA-256
  `4f392e16e965e20d2431ad3e6d3a304dfe5fcd9a3f17877679d675fba6f42376`.
  (02:29)
- [udført] Bootfilen har `uboot-logo-on=1` og `disp-policy=2`; ramdisk og
  DTB-adresser er uændrede fra originalen. (02:29)
- [aftalt] Bootpartitionen blev testflashet med `DI -b`; rollback er
  `devuan/gpu/kernelbuild/out/clone3fix/ramfs-clone3fix.img`. (02:35)
- [udført] WiFi-retry-kernen bootede, og `wlan0` kom op med DHCP-adresse
  `192.168.0.188`. (02:36)
- [udført] SSH virker direkte over WiFi-adressen. (02:36)
- [målt] `dmesg` viser `Register interface [wlan0]`,
  `Final fw_path=/system/etc/firmware/fw_bcm4354a1_ag.bin` og
  `Firmware up`; ingen `CMD52`-timeout. (02:36)
- [udført] En ekstra kold start virkede også: `wlan0` fik fortsat
  `192.168.0.188`, `Register interface [wlan0]` og `Firmware up` kom uden
  `CMD52`-timeout. (02:44)
- [udført] Brugeren startede Subway Surfers fra skrivebordsikonet; både
  WiFi og spillet virkede. `geekbox-start-game.log` viser
  `FAST-PLAY KLAR: 960x540`. (02:44)
- [aftalt] Den gode boks er dermed klar som kilde, og Ethernet/HDMI kan
  flyttes til den nye boks mens den gode bliver på WiFi. (02:44)
- [målt] Efter Ethernet-kablet blev flyttet, blev `eth0` stående `DOWN` med
  IP `192.168.0.152`. Den primære default-rute pegede fortsat på den døde
  `eth0`; `wlan0` havde en fungerende default-rute med `metric 600`, som
  derfor ikke blev valgt. Det gav DNS-fejlen. (03:01)
- [udført] `myinit.sh` har fået en eth0-link-watchdog, der fjerner DHCP-IP
  og default-rute ved carrier-tab og genstarter DHCP ved carrier-retur.
  (03:03)
- [målt] Selv `sudo ip route ...` stoppede, fordi sudo ville slå
  maskinnavnet `geekbox` op gennem den nu døde DNS-forbindelse. (03:05)
- [udført] `09` tilføjer nu `127.0.1.1 geekbox` til `/etc/hosts`, så lokale
  rootkommandoer ikke afhænger af netværks-DNS. (03:05)
- [afventer] Verificér den aktuelle `ip route`/DNS på den gode boks.
  Rutesletningen gav `No such process`, så ruten var allerede væk. (03:07)

## Næste skridt

1. Kontrollér `ip route`, `ip -4 addr show eth0`, DNS og internet på den
   gode boks.
2. Hvis `192.168.0.152` stadig står på `eth0`, fjern adressen med
   `sudo -h 127.0.0.1 ip addr flush dev eth0`.
3. Fortsæt med fuld GPU-runtime og accepttest på den nye boks.

## Nøglekommandoer

```bash
ip link show wlan0
dmesg | grep -E 'Launching Wi-Fi|failed to power up DHD|Register interface|CMD52'
```
