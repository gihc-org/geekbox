# Flash og accepttest af næste boks - 16. dec 2026

> Agent/model: `codex` / `GPT-5`. Branch: `firefox-fps-tuning`.

## Status i ét blik

Den nye boks på `192.168.0.189` er provisioneret fra den lokale
`devuan/gpu/source-cache` med den 262 MB store, kildeverificerede `system.img`.
Efter reboot er `/system` monteret, SHA-256 matcher, MAC er stabil, tiden er sat,
og chrony rapporterer `Leap status: Normal`.

Den gode boks på `192.168.0.188` gav først `Midlertidig fejl i navneopslag` ved
`ping gnu.org`. Efter WiFi blev afbrudt og genopkoblet, virkede ping igen, og
begge bokse var synlige på netværket.

WebGL og fast-play virker nu. Den første fejl var
`FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS`. Sammenligning mod den gode boks
viste tre mangler på den nye:

1. De fem udev-regler for `console`, `ion`, `video_state`, `pvr_sync` og
   `pvrsrvkm` manglede. Enhederne var `root:root 0600` i stedet for
   `root:tty 0660` / `root:video 0660`.
2. `kristian` manglede gruppen `tty`.
3. En gammel `/root/libIMGegl.orig` fra det tidligere 198 MB-image fik
   launchereren til at bind-mounte en forældet `libIMGegl.so` oven på det
   nye 262 MB-image.

Efter genstart med udev-reglerne, `tty`-gruppen og imagets egen
`libIMGegl.so` rapporterede spillet `GETCONTEXT ... type=webgl result=OK` og
`FAST-PLAY KLAR: 960x540`.

Skærmen viste først et firkantet billede, der ikke fyldte skærmen. Efter
korrekt opløsning stod den i 1920x1080/60, men hele billedet vibrerede i små
bølger — også Firefox og alle skrivebordselementer. Det var ikke bundet til et
bestemt HDMI-kabel eller en bestemt TV-indgang: brugeren skiftede først kabel,
derefter indgang og til sidst kablerne tilbage og prøvede begge indgange uden
rystelser i nogen af kombinationerne. Efter genstart kom fejlen tilbage.

Efter genstart fejlede EDID-læsningen igen ved boot, og den gamle kerne valgte
DVI. Kernelkoden havde en fejl i `hdmi_edid_parse_base()`: header- og
checksumfejl returnerede alligevel `SUCCESS`, fordi betingelsen
`extend_num < 1 && extend_num > 4` er ulogisk. Dermed blev de tre planlagte
EDID-genforsøg og driverens tilsigtede HDMI-fallback sprunget over.

Den rettede kerne er nu flashet på den nye boks. Ved boot fejler EDID fortsat
tre gange, men driveren logger `EDID error, assume sink as HDMI` og
`sucess output HDMI` i stedet for DVI. Skærmen er stabil uden vibrationer.
WebGL, fast-play, lyd, tid/NTP, stabil MAC og Ethernet er verificeret.
Brugeren har bekræftet accepttesten: spillet er synligt og spilbart, lyden
virker, og spillet reagerer som forventet på input.

## Aftaler og beslutninger

- [målt] Den gode boks på `192.168.0.188` gav `Midlertidig fejl i navneopslag`
  ved `ping gnu.org`. Efter WiFi blev afbrudt og genopkoblet, virkede ping
  igen, og begge bokse var synlige på netværket; den døde `eth0`-adresse på
  den gode boks var væk. Ny boks var `192.168.0.189` via Ethernet. (21:17)
- [udført] Den nye boks er provisioneret uden kilde-IP fra den lokale cache.
  `system.img.gz` blev hash-verificeret under overførslen, og den udpakkede
  `system.img` har SHA-256
  `d113fa0055aafe9f53d583df0091d175f6b3e5c346168e72935a97033328bdc3`.
  (21:19)
- [udført] Den nye boks blev genstartet og bootede med `/system` monteret,
  stabil MAC, korrekt tid og chrony `Normal`. (21:21)
- [målt] Første spilstart fejlede med `WEBGL_EXHAUSTED_DRIVERS`. Den nye boks
  manglede fem udev-regler og gruppen `tty`, som den gode boks har. (21:27)
- [udført] De fem udev-regler er tilføjet under `devuan/gpu/udev/` og
  indbygges nu af `09`, installeres af `gpu_setup.sh`/provisioneringen og
  medtages i kittet fra `export_game_kit.sh`.
  `provision_game_box.sh` sikrer `kristian` i `video`, `tty` og `inet`, og
  `start_game_all.sh` har et idempotent rettighedsnet. (21:29)
- [målt] Først viste den nye boks et firkantet billede, der ikke fyldte
  skærmen. Efter genstart med reglerne og `tty` er skærmtimingen korrekt:
  `1920x1080-60`, 148,5 MHz/60 Hz. Brugeren præciserer, at "blink" betyder små
  bølger: hele skærmen og alle elementer, også Firefox, ryster/vibrerer.
  `dmesg` viser to HDMI-reconnects ved spilstart (90,1 s og 104,1 s efter
  boot), men ingen gentagelser efterfølgende. (21:34)
- [målt] WebGL fejlede fortsat. Den nye boks havde stadig en gammel
  `/root/libIMGegl.orig` fra det tidligere 198 MB-image og bind-mountede
  derfor en forældet patchet `libIMGegl.so` (`6450e2…`) oven på det nye
  system-image. Den gode boks bruger imagets egen fil (`6718ee…`) uden
  bind-mount. (21:34)
- [udført] Den forældede IMGegl-patch er fjernet fra `start_game_all.sh`.
  Bind-mountet er afmonteret på den nye boks, og launchereren er geninstalleret.
  (21:35)
- [udført] Ny spilstart gav `GETCONTEXT ... type=webgl result=OK` (både WebGL 1
  og 2), frames, screenshot og `FAST-PLAY KLAR: 960x540`. (21:37)
- [målt] Den nye boks har HPD, men ingen gyldig EDID. HDMI-driveren vælger
  DVI-fallback (`Max tmds clk is 0`), mens den gode boks ser en gyldig
  Samsung-EDID og kører HDMI. Der er ingen HDMI-reconnects efter selve
  spilstarten. (21:38)
- [udført] Overscan-skaleringen er slået midlertidigt fra med
  `fb_overscan.py --reset`. Billedet vises nu 1:1 i 1920x1080, så vi kan
  afgøre om VOP-scaleren forårsager bølgerne. (21:40)
- [målt] Bølgerne/rystelserne fortsatte med overscan slået fra. VOP-scaleren
  er dermed ikke årsagen; overscan er sat tilbage til 95 %. (21:42)
- [udført] Firefox er stoppet, så skrivebordet står helt stille til næste
  undersøgelse af, om rystelserne også ses uden GPU/Firefox. (21:43)
- [målt] Brugeren bekræfter, at hele skærmen og alle elementer vibrerer også
  uden Firefox. Software-rendering og VOP-skalering er dermed udelukket;
  fejlen ligger i HDMI-linket eller skærmen. (21:44)
- [udført] Brugeren skiftede først HDMI-kabel; rystelserne forsvandt. Derefter
  blev TV-indgangen skiftet, og det rystede fortsat ikke. Til sidst blev
  kablerne sat tilbage, og begge TV-indgange blev prøvet — ingen rystelser i
  nogen af kombinationerne. (21:57)
- [målt] Efter omstikning læste den nye boks gyldig Samsung-EDID med
  `Max tmds clk 340 MHz`, og driveren rapporterede `sucess output HDMI`.
  (21:57)
- [målt] En manuel `pactl`-test som `kristian` uden
  `XDG_RUNTIME_DIR=/run/user/1000` autospawnede en ekstra PulseAudio-server i
  `/tmp/pulse-...` med moderne libasound og `auto_null`. Den gjorde, at
  `ensure_audio.sh` stoppede med "en ukendt PulseAudio-proces overlevede stop".
  (21:58)
- [udført] Den ekstra PulseAudio-PID blev stoppet; den rigtige server på
  `/run/user/1000` havde fortsat `/opt/alsa-da` og `alsa_output.dmixer`.
  Manuelle `pactl`-kald skal sætte `XDG_RUNTIME_DIR`. (21:58)
- [udført] Den samlede startkæde er kørt igen: NTP `Normal`, stabil MAC,
  netværk, `alsa_output.dmixer`, WebGL `result=OK`, screenshot og
  `FAST-PLAY KLAR: 960x540`. Firefox kører fortsat. (22:01)
- [afventer] Brugeren skal bekræfte synligt, stabilt spil, lyd og input.
  (22:01)
- [udført] Brugeren bad om en genstart for at teste reproducerbarhed. Efter
  genstart fejlede EDID-læsningen igen ved 2,7 s og 92 s, og driveren valgte
  DVI. Vibreringerne kom tilbage. (22:07)
- [målt] En software-reconnect med `echo 0/1 > HDMI/enable` genlæste EDID,
  men den fejlede stadig, og driveren blev i DVI. (22:10)
- [målt] Kernelkilden indeholder en EDID-fejl: i `hdmi_edid_parse_base()`
  returnerer betingelsen `(rc != SUCCESS) && (extend_num < 1 && extend_num > 4)`
  altid `SUCCESS`. Header-/checksumfejl når derfor aldrig de tre genforsøg
  eller HDMI-fallbacken i `hdmi_ouputmode_select()`. (22:12)
- [udført] `build_kernel.sh` er patchet til at returnere parsefejlen korrekt.
  Den nye kerne er nødvendig, fordi den nye boks rammer parserfejlen og ellers
  vælger DVI; den gode boks er ikke berørt og virker fortsat, fordi dens
  EDID-læsning lykkes ved boot. (22:14)
- [afventer] Cross-compileren mangler i miljøet, og `sudo apt-get` kræver
  adgangskode. (22:14)
- [målt] Værten kører Debian 13 (Trixie). `gcc-9-aarch64-linux-gnu` findes
  ikke i Trixie; `gcc-12-aarch64-linux-gnu` er tilgængelig, og `bison`,
  `flex`, `dtc` og `mkimage` mangler også. (22:17)
- [udført] Brugeren installerede GCC 12 og de øvrige byggeværktøjer.
  (22:20)
- [udført] `build_kernel.sh` bruger nu workspace-disken til byggetræet og
  `nproc` jobs, så en 2-core-maskine ikke oversubscribes og `/tmp`-tmpfs
  ikke fyldes. (22:25)
- [udført] Den nye kerne er bygget med GCC 12.4.0, WiFi-retry og EDID-fix:
  `3.10.0 #1 SMP PREEMPT Wed Dec 16 23:34:56 CET 2026`. Konfigurationen
  matcher `out/wifi-retry.config`, og `POWERUP_MAX_RETRY=1`,
  `POWERUP_WAIT_MS=5000`, `TURNON=500`, `TURNOFF=200`. (23:35)
- [målt] Disassembly af `hdmi_edid_parse_base` viser, at EDID-headerfejl nu
  returnerer fejlkoden 2 i stedet for 0. Ramdisk og second/DTB i
  boot-imaget er byte-identiske med `extracted/Image/ramfs.img`. (23:36)
- [udført] Rollback til den tidligere kerne er
  `out/clone3fix/ramfs-clone3fix.img`. (23:36)
- [udført] Den nye boks er sat i loader-tilstand og ses som USB
  `2207:330a` på `/dev/bus/usb/001/006`. (23:40)
- [udført] `sudo -n` krævede adgangskode, så brugeren kørte flashkommandoen.
  Første `DI -b`-forsøg med absolut sti til `ramfs-wifi-retry-edidfix.img`
  fejlede; intet blev skrevet. (23:44)
- [målt] `upgrade_tool` v1.23 er den rigtige version og matcher arkivets
  SHA-256 `ad584e61...`. Men den kopierer billedstien med `__strcpy_chk` til
  en 100-byte buffer i `handle_command()` (`main.cpp:3370`). Den absolutte sti
  var 108 tegn og udløste `*** buffer overflow detected ***`; den relative sti
  er 74 tegn. (23:44)
- [udført] Fælden er dokumenteret i `README.md`; boksen ses fortsat som USB
  `2207:330a` i loader-tilstand. Intet blev skrevet af det fejlede forsøg.
  (23:45)
- [udført] Flash af bootpartitionen med relativ billedsti (`DI -b`) lykkedes, og
  boksen genstartede med den nye kerne. Brugeren bekræfter, at skærmen ikke
  længere flimrer. (23:49)
- [målt] Ny kerne: `3.10.0 #1 SMP PREEMPT Wed Dec 16 23:34:56 CET 2026`.
  Ved 2,74/2,81/2,88 s fejler EDID tre gange; derefter logger driveren
  `EDID error, assume sink as HDMI` og `sucess output HDMI`. Samme forløb
  gentages ved X-start, fortsat med HDMI-output. Ingen DVI-valg efter
  flash. (23:49)
- [målt] `fbset` er 1920x1080-60 (148,5 MHz/60 Hz), NTP er `Normal`,
  MAC er `02:af:05:8e:e0:b7`, `eth0` er `192.168.0.189`, og
  `alsa_output.dmixer` er aktiv. (23:49)
- [udført] Spillet startede via launchereren: WebGL 1/2 `result=OK`,
  `FAST-PLAY KLAR: 960x540`, screenshot gemt, Firefox kører. (23:50)
- [udført] Brugeren bekræfter synligt og spillbart spil, fungerende lyd og
  korrekt inputreaktion. Accepttesten er bestået. (23:55)

## Målinger

```text
God boks, 192.168.0.188:
  fbset:      1920x1080-60, 148.500 MHz, 67.500 kHz, 60.000 Hz
  /dev/ion, video_state, pvr_sync, pvrsrvkm: root:video 0660
  /dev/console: root:tty 0660
  kristian:    inkl. video, tty, inet
  EDID:        gyldig Samsung-EDID / HDMI

Ny boks, 192.168.0.189, efter flash af den rettede kerne:
  fbset:      1920x1080-60, 148.500 MHz, 67.500 kHz, 60.000 Hz
  /dev/ion, video_state, pvr_sync, pvrsrvkm: root:video 0660
  /dev/console: root:tty 0660
  kristian:    inkl. video, tty, inet
  libIMGegl:   imagets 6718ee... (virkende)
  WebGL:       GETCONTEXT type=webgl result=OK
  fast-play:   FAST-PLAY KLAR: 960x540
  EDID:        fejler 3 forsøg ved boot; HDMI-fallback bruges
```

## Næste skridt

1. (udført 17. dec) Integrér den nye kerne i base-image-flowet, så fremtidige
   `UF`-flash ikke efterlader vendor-kernel #168 — se
   `docs/log/2026-12-17-base-image-kernel.md`.
2. (afventer) Flash det færdige base-image på en valgt boks og kør
   accepttesten.

## Artefakter

```text
Image:
  devuan/gpu/kernelbuild/out/wifi-retry-edidfix/Image
  SHA-256 88ba0f312fc39b62c0b768d0bd178d8e1e51e496b8f305c2b09f45376c97925a

Boot-image:
  devuan/gpu/kernelbuild/out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img
  30.605.312 byte
  SHA-256 2869aec98b7d99709f304614e407658579d78dd68e574d343f194918416fd2c6

Rollback:
  devuan/gpu/kernelbuild/out/clone3fix/ramfs-clone3fix.img
  SHA-256 e3122c46b63082228fae5c5ad7585b4db35d17b2b61927a2eb4bd8575fb54366
```
