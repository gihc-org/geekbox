# Flash af næste boks - session-notat 25. nov 2026

> Agent/model: `codex` / `GPT-5`. Branch: `firefox-fps-tuning`.

## Status i ét blik

Den nye boks er flashet og booter til skrivebordet på `192.168.0.189`.
Offline provisioning er gennemført, clone3-kernen er flashet, og GPU-modulet
kan loades. WebGL når stadig ikke en kontekst: `glxtest`, `inet`, IMGegl og
x11-værktøjer er rettet, men den nye boks fik oprindeligt `vendor_root`s
198 MB `system.img` i stedet for kildens færdigpatchede 262 MB-image.

Kildens komplette GPU-runtime er nu cachet og hash-verificeret på laptoppen.
Den næste konkrete opgave er at køre den opdaterede offline provisioning mod
den nye boks og derefter verificere WebGL/fast-play.

## Aftaler og beslutninger

- [aftalt] Fortsæt med base-image, flash af den anden boks og provisioning
  ifølge handoveren. (21:15)
- [udført] Den aktuelle handover og de refererede notater er gennemlæst.
  (21:15)
- [aftalt] Kun base-imaget bygges først; fysisk loader-tilstand og flashning
  aftales, når imaget er bygget og verificeret. (21:15)
- [udført] `09_make_emmc_img.sh` og `testflash.sh` er syntaks-kontrolleret,
  og de læsbare kildefiler til stede. (21:17)
- [udført] Brugeren har bygget base-imaget med sudo-adgangskode. Alle
  image-entry'er bestod sha256-verifikationen. (21:18)
- [udført] Imaget er kontrolleret: `uboot-logo-on=1` og `disp-policy=0` i
  begge DTB-kopier. (21:28)
- [aftalt] Flash den allerede byggede og verificerede policy-image direkte
  med `upgrade_tool uf`; `testflash.sh` må ikke genbygge den med
  `DTB_PATCH=none`. (21:28)
- [udført] Den nye boks er sat i loader-tilstand. (21:33)
- [udført] USB viser Rockchip-enheden `2207:330a`. (21:33)
- [udført] Brugeren kørte flashkommandoen med sudo-adgangskode. (21:39)
- [udført] `upgrade_tool` rapporterede `Upgrade firmware ok`. (21:39)
- [udført] Brugeren tog USB/strøm fra og startede boksen normalt uden
  Update-knappen. (21:45)
- [udført] Første boot stod fast ved det blå/hvide g-logo. (21:45)
- [udført] `find_box.sh` fandt ingen dropbear-enhed; USB viser ingen
  Rockchip-enhed. Boksen nåede derfor ikke `myinit`/netværk. (21:45)
- [foreslået] Den mest sandsynlige forskel fra den kendte gode flashvej er
  DTB-ændringen `disp-policy=0`, som `skaerm.md` beskriver som uafprøvet på
  hardware. Dette er en hypotese; seriel konsol kræves for et bevis. (21:45)
- [aftalt] Genflash med `DTB_PATCH=none`, som er den tidligere anvendte og
  dokumenterede stabile boot-kæde. (21:46)
- [udført] `testflash.sh` bruger nu sysfs som fallback for Rockchip
  vendor-id `2207`, fordi værten ikke har `lsusb` installeret. (21:46)
- [udført] `testflash.sh` er syntaks-kontrolleret efter rettelsen. (21:46)
- [udført] `09_make_emmc_img.sh` bruger nu `DTB_PATCH=none` som standard;
  `policy` er fortsat tilgængelig som eksperimentel variant. (21:47)
- [udført] `skaerm.md` beskriver nu g-logo-hænget med `policy`-varianten.
  (21:47)
- [udført] Brugeren har kørt `sudo devuan/testflash.sh`; imaget blev bygget
  med `DTB_PATCH=none`. (22:07)
- [udført] Kontrollen viste `uboot-logo-on=1` og `disp-policy=2` i begge
  DTB-kopier. (22:07)
- [udført] Rollback-imaget blev flashet; `upgrade_tool` rapporterede
  `Upgrade firmware ok`. (22:07)
- [udført] Brugeren strømcyklede boksen. g-logoet forsvandt, og skærmen gik
  over i sort. Dioderne er blå, ikke lilla. (22:10)
- [udført] `find_box.sh` fandt fortsat ingen dropbear-enhed efter mere end
  et minut. (22:12)
- [udført] Skrivebordet kom frem, og boksen blev fundet som
  `192.168.0.189` med dropbear. (22:18)
- [målt] `/usr/lib/dbus-1.0/dbus-daemon-launch-helper` var `root:_ssh`
  med GID 105, mens `messagebus` er GID 106. D-Bus kunne derfor ikke
  eksekvere nogen aktiveret systemtjeneste. (22:18)
- [udført] Helperen er rettet til `4754 root:messagebus` på boksen.
  `polkitd` og `wpa_supplicant` blev derefter startet korrekt via D-Bus.
  (22:18)
- [udført] `09_make_emmc_img.sh` og `provision_game_box.sh` håndhæver nu
  helperens ejer, gruppe og mode. (22:19)
- [udført] `lxpolkit` er genstartet, så den gamle fejldialog er lukket.
  (22:19)
- [målt] Tid er korrekt, chrony er `Leap status: Normal` med cirka 0,1 ms
  systemoffset, og den serielt afledte MAC matcher `02:af:05:8e:e0:b7`.
  (22:19)
- [målt] Root er udvidet til 15 GB, 2 GB swap er aktiv, og `kristian` er i
  grupperne `sudo`, `audio`, `video`, `input` og `netdev`. (22:19)
- [udført] Den forældede nødadresse `192.168.1.50` og metric-100-ruten er
  fjernet fra den kørende boks. `myinit` logger og venter nu op til 15 min
  på DHCP-oprydningen. (22:19)
- [udført] Første kontrol viste, at den kendte kildeboks ikke svarede på
  `192.168.0.152`; den blev efterfølgende tændt. (22:19)
- [udført] Den kendte boks er nu oppe og bekræftet på `192.168.0.152`.
  (22:25)
- [udført] Game-runtime er eksporteret fra kilden; arkivet er 6,2 MB, og
  `gzip -t` bestod. (22:26)
- [udført] Den nye boks var igen uden netværksrute, og der var ikke kabler
  nok til at holde begge bokse tilsluttet. Det udløste offline-strategien.
  (22:26)
- [aftalt] Skift til provisioning via laptoppen som mellemstation, så kun
  den nye boks behøver netværk under installationen. (22:28)
- [udført] `test_triangle`, `system_shim.so` og `gpu_up.sh` er hentet fra
  kilden til `devuan/gpu/source-cache`. (22:29)
- [udført] `provision_game_box.sh` bruger nu lokal game-kit og source-cache,
  når kilde-IP udelades. (22:30)
- [udført] `gpu_setup.sh` kan hente binærerne fra source-cache uden en
  kørende kildeboks. (22:30)
- [udført] Provisioningens launcher-sti er rettet til
  `eglplatform_x11/install_local_launcher.sh`. (22:30)
- [udført] Script-syntaks og offline-preflight bestod: game-kit, gzip,
  system.img og alle tre ARM-binærer er lokalt tilgængelige. (22:30)
- [udført] Kablet blev flyttet, og den nye boks kom op på
  `192.168.0.189` uden fejldialog. (22:35)
- [udført] Første provisioning stoppede i launcher-installationen, fordi
  scriptet forsøgte at installere filer oven på sig selv. Rettet til
  `chmod`/`chown`. (22:37)
- [udført] Næste genkørsel stoppede ved to `scp`-kald uden `root@`; rettet.
  (22:38)
- [udført] Offline provisioning gennemførte alle seks trin. `system.img`,
  runtime, launcher, tidsfix og D-Bus-rettelse er installeret. (22:39)
- [udført] `system.img` blev genkendt som allerede overført, og gentagne
  provisioning-kørsler springer nu den 198 MB store fil over. (22:39)
- [udført] Boksen blev strømcyklet, og `/system` blev monteret korrekt.
  X, PolicyKit, NTP og swap kører. (22:42)
- [udført] Første spilstart stoppede, fordi `xdpyinfo` mangler i base-imaget.
  X-kontrollen bruger nu X-socket og `Xorg`-processen i stedet. (22:46)
- [målt] Næste spilstart stoppede ved GPU-modulet:
  `insmod ... pvrsrvkm_leddaz.ko: Unknown symbol in module`. (22:49)
- [målt] Base-imaget booter med vendor-kernen `3.10.0 #168`, men GPU-modulet
  kræver den genbyggede clone3-kernel. Den kendte boks kører den
  genbyggede kernel, og den testede fil er
  `devuan/gpu/kernelbuild/out/clone3fix/ramfs-clone3fix.img`
  (`e3122c46...`). (22:49)
- [udført] Original bootpartition er gemt som
  `devuan/gpu/kernelbuild/out/backup/ramfs-vendor-168.img`
  (`7ed27b39...`). (22:49)
- [aftalt] Provisioning kræver nu, at GPU-modulet kan loades; ellers stopper
  scriptet med en klar kernelbesked. (22:50)
- [udført] Clone3-kernen er flashet og verificeret:
  `3.10.0 #1 SMP PREEMPT Sun Sep 6 22:12:06 CEST 2026`. GPU-modulet kan
  loades. (23:02)
- [målt] Spilstart stoppede på `xdpyinfo`, derefter `xwininfo`; `x11-utils`
  er installeret og føjet til basispakkerne. (23:05)
- [målt] Firefox kunne først ikke åbne IPv4-sockets, fordi `kristian` manglede
  gruppen `inet`. Gruppen er tilføjet i drift, `09` og provisioning. (23:06)
- [målt] WebGL fejlede med `FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS`.
  `glxtest` var ikke patchet i base-imaget. (23:10)
- [målt] Den kendte boks bruger den dokumenterede bytepatch på offset `0x2777`:
  `18 00 51 e3` -> `18 00 51 10`. En semantisk patch af den nærmeste byte
  gav ikke WebGL; kildebinæren er derfor facit. (23:20)
- [udført] Patchværktøjet genskaber kildens patchede glxtest byte-for-byte
  med SHA-256 `a998ccd570c11d8b9a99035c8cc1298b16f94ecceb0bf2dfd1f5b69688332486`.
  (23:21)
- [udført] Den verificerede glxtest er installeret på den nye boks.
  (23:24)
- [målt] Firefox får stadig `FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS`.
  glxtest alene er derfor ikke årsagen. (23:25)
- [målt] `libIMGegl.so` manglede minor2-patch. Disassemblering bekræftede
  `bhi.w` ved `0x9194`; bring-up patcher nu råbytes `00 f2 2c 82` til
  `00 bf 00 bf` med bind-mount. (23:27)
- [målt] WebGL fejler stadig efter IMGegl-patchningen. Næste mistanke er
  kildens patchede `system.img` eller Hybris-biblioteker, som ikke var med i
  det 6,2 MB store game-kit. (23:29)
- [målt] Kildens `system.img` er 262 MB med SHA-256 `d113fa00...`, mens
  `vendor_root`-imaget er 198 MB med `94fcf491...`. Det forklarer, at den nye
  boks ikke har samme GPU-runtime. (23:47)
- [udført] Kildens 262 MB-image er overført komprimeret, udpakket og
  hash-verificeret til `devuan/gpu/source-cache/system.img`. (23:49)
- [udført] Kildens komplette Hybris-biblioteker er gemt som
  `source-cache/gpu-libs.tar.gz` og hash-verificeret. (23:49)
- [udført] `gpu_setup.sh` foretrækker nu source-cache-image og GPU-libs og
  verificerer store filer med SHA-256 under overførslen. (23:50)
- [målt] WiFi-regressionen er ikke en `/system`-mountrækkefølge. `bcmdhd`
  slår strøm til AP6354 og starter SDIO-detektion på `mmc2`, men kortet
  svarer ikke: `CMD52` ender i timeout (`-110`), og driveren opgiver efter
  sit ene forsøg. (23:47, korrigeret 23:55)
- [målt] Samme kernel havde 16. nov en vellykket boot med `Register
  interface [wlan0]` og `Firmware up`; 25. nov fejler flere boots med
  `failed to power up DHD generic adapter`. Fejlen er derfor intermittent
  hardware-init/SDIO, ikke en ændret WiFi-profil. (23:55)
- [målt] En ny boot 26. nov kl. 00:07 viser fortsat samme fejl efter kold
  start: AP6354 svarer ikke på SDIO, og `CMD52` timer ud efter 8 sekunder.
  (00:07)
- [målt] `bcmdhd` er bygget med `POWERUP_MAX_RETRY = 0` og
  `POWERUP_WAIT_MS = 2000`: der er kun ét to-sekundersforsøg. Ved timeout
  afregistreres WiFi-driveren for resten af booten. Kilde:
  `lollipop_kernel_src/.../bcmdhd/dhd.h` og `dhd_linux_platdev.c`. (00:08)
- [udført] WiFi-retry-kernen blev bygget og flashet på den gode boks;
  WiFi virkede over to kolde starter, og Subway Surfers startede fra
  skrivebordsikonet. (26. nov 02:44)
- [afventer] Kør provisioning igen på den nye boks med kildens 262 MB
  `system.img` og GPU-biblioteker fra `devuan/gpu/source-cache`. (02:50)

## Næste skridt

1. Kør `bash devuan/gpu/provision_game_box.sh 192.168.0.189`; kilden er
   cachet og behøver ikke være online.
2. Strømcykl den nye boks og bekræft `/system` fra det 262 MB store image.
3. Start Subway Surfers og kræv `GETCONTEXT ... result=OK` samt
   `FAST-PLAY KLAR: 960x540`.
4. Hvis WebGL stadig fejler, sammenlign de resterende runtime-filer mod
   kilden, før der bygges mere.
5. Integrér clone3-/WiFi-retry-kernen i den fremtidige base-image-proces.

## Kommandoer

```bash
sudo devuan/09_make_emmc_img.sh
sudo Linux_Upgrade_Tool_v1.23/Linux_Upgrade_Tool_v1.23/upgrade_tool \
  uf devuan/update_devuan.img
bash devuan/find_box.sh
bash devuan/gpu/provision_game_box.sh <ny-ip>
```
