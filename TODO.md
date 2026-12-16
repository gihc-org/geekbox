# TODO: Nyere Linux på GeekBox (RK3368)

> **Aktuel status (17. dec 2026):** Den nye boks på `192.168.0.189` er
> provisioneret og accepteret med `wifi-retry-edidfix`-kernen (EDID-fallback
> til HDMI, stabil skærm, WebGL, fast-play, lyd og input). Et nyt base-image
> med samme kernel er bygget og verificeret i `devuan/update_devuan.img`.
> Næste skridt er at flashe en valgt boks og køre accepttest. Se
> `docs/log/2026-12-17-base-image-kernel.md` og
> `docs/log/2026-12-16-flash-ny-boks.md`.

## Spor A (aktivt): Devuan Excalibur på genbygget 3.10-kernel — ny boks og base-image klar

Moderne userspace (Devuan Excalibur/Trixie-base, armhf) på vendor-kernens
3.10.79-kilde, genbygget med PVR fra, TRACING, VT, clone3/compat, WiFi-retry
og EDID-fallback.
Bevarer HDMI/GPU/WiFi. Boot-strategi: uændret boot-kæde på eMMC; root på eMMC
(begge bokse) — parameter med `root=/dev/mmcblk0p6` + `init=/root/myinit.sh`.
Ny boks flashes direkte fra laptop i loader-tilstand: `09` bygger en modificeret
update.img med Devuan-rootfs, eMMC-parameter OG den rettede kernel-bootfil bagt
ind; `repack_rkfw.py` flytter offsets og opdaterer størrelser, CRC og MD5.
Derefter er `UF` det eneste skridt; hverken SD-kort, DI -b/-p eller dd er
nødvendig (se docs/boksen/flash.md §11). Scripts i `devuan/`:

- [x] Udpak update.img (rkfwtools) — analysér boot-flow: monolitisk kernel, initramfs mounter via LABEL
- [x] Verificér parameter-format mod vendor U-Boot-kilde (`lollipop_u-boot`): sector 0, PARM+crc32_rk
- [x] 01: debootstrap Devuan rootfs (kræver Devuans egen debootstrap pga. cron-daemon-common/systemd)
- [x] 02: skriv rootfs til SD — ext4 SKAL laves med `^64bit,^metadata_csum` (ellers "error loading journal" på 3.10)
- [x] 03: flash modificeret parameter via `DI -p` (tekstfil-format; 04 gendanner)
- [x] Bevis SD-vejen: Lubuntu rootfs fra SD booter fint (findmnt viser /dev/disk/by-label/sdrootfs1)
- [x] chroot-test: Excalibur-userspace kører på 3.10
- [x] OpenSSH 10 virker IKKE på 3.10 (seccomp-sandbox dræber preauth; syscall 397/403 mangler) → **dropbear** bruges i stedet (06)
- [x] Boot-hæng løst: 14.04-initramfs flytter ikke /proc,/sys,/dev ind i nyt root → sysvinit hænger i rcS. Løsning: **`myinit.sh` som PID1-shim** (init=/root/myinit.sh) der mounter selv, starter netværk+dropbear, logger til kortet, og exec'er /sbin/init
- [x] **Ren uovervåget boot til runlevel 2 med ssh verificeret** (aug 2026)

### Chromium-sporet (parkeret 4. nov 2026)

- **Parkeret midlertidigt 4. nov 2026. Aktiv spilvej er Firefox/FPS-sporet.**
  Chromium kan afspille spillets lyd og logik, men 3D-verdenen mangler, og
  rendereren crasher i både Maglev-, JITless- og compositor-stier. En native
  `glClearBufferfv`-test renderede korrekt, men efterlod GPU-processen i
  `D`-tilstand. Beslutningen og kriterierne for genoptagelse står i
  `docs/log/2026-11-04-chromium-fps.md` under "Beslutning: hvorfor Chromium
  parkeres midlertidigt".

- **God start i en ny session (Chromium-sporet, 4. nov 2026) — PARKERET:**
  *"Læs `docs/log/2026-11-04-chromium-fps.md` (HELE notatet), Chromium-afsnittet
  i `TODO.md` og `OVERBLIK.md`. Branch er `chromium-fps`. Ny laptop: SSH virker,
  men `pass` mangler i PATH. Boksen nås via `bash devuan/find_box.sh`; husk at
  sætte uret. uBOL Complete og `<all_urls>` er allerede aktive. Spillet når
  titelskærmen og kan starte gameplay med lyd og stigende score; det udløser
  stadig `PokiSDK.commercialBreak()`, men det blokerer ikke længere forløbet.
  Manglende 3D-verden er bekræftet som depth-state-fejl: depth-off gør
  geometrien synlig. `glClearBufferfv(GL_DEPTH)` renderede Halloween-banen
  korrekt, men efterlod GPU-processen i `D`-tilstand. Kendt god proxy er
  `/root/egl_proxy_chromium_2d66a43c.so.bak`. gdb fangede V8 Maglev
  `TaggedEqual::GenerateCode`; `--no-maglev` og `--jitless` crashede også.
  Næste: gør depth-clear stabil uden GPU-wedge, og kør en gdb-fanget test.
  Hvis det ikke lykkes, parkér
  Chromium og brug den Firefox-vej der er bekræftet spilbar. Fælder og
  kommandoer står i session-notatet."*

- **God start i en ny session (Chromium-sporet, 7. okt 2026) — AFLØST 4. nov:**
  *"Læs `docs/log/2026-10-06-chromium-fps.md` (HELE notatet — især "Status i
  ét blik", "Hvad vi ved (målt 6. okt)" og "(målt 7. okt)", "Næste skridt" og
  "Fælder"), Chromium-afsnittet i `TODO.md` og `OVERBLIK.md`. Branch er
  `chromium-fps`; nyeste commits er `d72d307` (uBOL-politik), `e96d9c2` (uBOL
  installeret), `939bf8e` (frekvens-hypotesen afvist), `aaef372` (rodårsagen er
  V8) og `2f99d32` (zero-copy-rettelsen var ufuldstændig).
  STATUS 7. okt 2026: boksen kører og nås med `bash devuan/find_box.sh` (IP
  skifter ved hver boot — senest 192.168.0.135). **Boksen nulstiller sit ur til
  2013 ved hver boot** — sæt det først, ellers er logs og dump-tællinger
  misvisende. Der er **to uafhængige blokader**:

  (1) **Pokis reklame-pause står foran spillet.** Med annoncer blokeret (uBlock
  Origin Lite 2026.1006.1931, MV3, installeret i
  `/home/kristian/ublock-origin-lite`) starter spillet ALDRIG: siden venter på
  sin ad-break ("We'll be back after this short break / Preparing..."), og
  spillets egen JS kører ikke (0 `Cache size`-beskeder). Uden blocker loader
  annoncen, og nogle gange starter spillet — hvorefter rendereren crasher.
  Spillet kan ikke loades uden om Poki-siden: `games.poki.com` svarer
  "has moved", og `gdn.poki.com`-bygget afvises af Cloudflare.
  FØRSTE OPGAVE: kør Chromium i vinduestilstand én gang (ikke `--kiosk`) og få
  brugeren til at give uBOL adgang til alle sider i dens UI (fysisk klik), så
  "complete"-mode med scriptlets kan slå reklame-pausen fra. En politik-fil
  ligger allerede som forsøg (`/etc/chromium/policies/managed/ubol.json` med
  `defaultFiltering: complete`) — den alene var ikke nok.
  Alternativ: find reglen/scriptlet'en fra Firefox-profilens klassiske uBO og
  læg den ind som brugerfilter i uBOL.

  (2) **Renderer-crashet er det egentlige problem.** Det er V8's
  hukommelseshåndtering (GC-markering `ConcurrentMarking` /
  `UnifiedHeapMarkingVisitorBase`, Maglev-JIT og glibc `stack smashing` i
  worker-tråde), symboliseret via Debians debuginfod. Det sker uanset annoncer,
  CPU-frekvens (1,2 GHz og 816 MHz), `--no-concurrent-marking`,
  `--single-threaded` og `--jitless`. NÆSTE: gør
  `devuan/gpu/eglplatform_x11/v8_gc_stress.html` tungere og mere spillignende
  (teksturer, readbacks, større canvas, mange flere draw-kald) og kør A/B
  mellem hardware-EGL (`--use-angle=gles-egl`) og `--use-angle=swiftshader`;
  crasher kun hybris-vejen, er det vores EGL-/hybris-stak. Alternativt: samme
  kørsel på boks 2 (hardware vs. software).

  IKKE længere åbne spor: zero-copy-spørgsmålet fra 2. okt (den hårdkodede
  `--enable-zero-copy` er fjernet; kan ikke besvares mens rendereren dør) og
  termik (boksens selv-nedlukning er kernens eget `orderly_poweroff` ved 120 °C
  under alle-kerner-last — målt, ikke en brownout; forsyningen ser fin ud).

  Fysisk fra brugeren: give uBOL tilladelser i dens UI, holde øje med skærmen
  under spilkørsler, og tænde/slukke boksen.

  Bring-up (uden `bringup_after_power.sh`, så EGL-lappen bevares):
  `bash devuan/find_box.sh` → `NOW=$(date +%s); BOXIP=<ip> bash devuan/box.sh
  "date -s @$NOW"` → `BOXIP=<ip> bash devuan/box.sh 'lsmod | grep -q "^pvrsrvkm"
  || insmod /root/pvrsrvkm_leddaz.ko; sh /root/gpu_up.sh; chmod 666
  /dev/sw_sync'` → `BOXIP=<ip> bash
  devuan/gpu/eglplatform_x11/patch_android_bindapi.sh` → læg
  `devuan/gpu/eglplatform_x11/start_chromium_probe.sh` over på boksen.
  START: `CHROMIUM_LD_PRELOAD= CHROMIUM_USE_GL=angle CHROMIUM_USE_ANGLE=gles-egl
  CHROMIUM_EXTRA_FLAGS='--load-extension=/home/kristian/ublock-origin-lite|--disable-extensions-except=/home/kristian/ublock-origin-lite'
  CHROMIUM_URL=https://poki.com/en/g/subway-surfers nohup
  /root/start_chromium_probe.sh > /root/chromium_launch.log 2>&1 &` → tunnel
  `ssh -f -N -L 9223:127.0.0.1:9223 root@<ip>` → `python3
  devuan/gpu/eglplatform_x11/chromium_cdp.py eval
  "document.body.innerText.slice(0,300)"` viser om siden står i reklame-pausen.
  Crash-jagt: `devuan/gpu/eglplatform_x11/capture_renderer_crash.sh <client-id>`
  (gdb på rendereren), `devuan/templog.sh` (sort boks for temperatur), og
  `addr2line` mod den debuginfod-hentede `chromium.debug`.
  FÆLDER (kort): sæt uret først; `/dev/fb0` kan kun læses til 1920x540 (2 MB)
  selvom alt andet siger 1080p; brug python-zipfile ved store overførsler
  (tar gav trunkeret udpakning); `pkill -f <mønster>` dræber din egen
  ssh-session; kernens termiske trip kan slukke boksen under alle-kerner-last."*

- **God start i en ny session (Chromium-sporet, 2. okt 2026) — AFLØST 7. okt:**
  *"Læs `docs/log/2026-10-01-chromium-fps.md` (HELE notatet — især
  "Status i ét blik" for begge sessioner, "Opfølgning ~00:35" og "Fælder"),
  Chromium-afsnittet i `TODO.md` og `OVERBLIK.md`. Branch er `chromium-fps`;
  seneste commits er `d0384c6` (depth-clear + HDMI-genoptagelse), `b129651`
  (ren hardware-EGL-kørsel) og `128d190` (1. okt-verifikation).
  STATUS 2. okt 2026 ~00:45: **boksen er slukket af brugeren** (skulle bruges
  til en anden maskine), så intet kan verificeres før den er tændt igen.
  Chromium-vejen virker teknisk: hardware-EGL (ANGLE `gles-egl` mod hybris) giver
  WebGL 2.0 på PowerVR G6110, 0 `GPU process exited`, 0 watchdog-hits og 0
  `CONTEXT_LOST`, og præsentationen til fb0 er farvekorrekt (verificeret med
  farvebånd og en statisk WebGL-canvas). Spillet loadede, men skærmen stod
  fast på logoet; årsagen er fundet: **`--enable-zero-copy`** fik compositoren
  til at læse en forældet canvas-buffer (spil-canvas' område på fb0 havde SAMME
  hash i 12 s, mens Chromiums egen gengivelse ændrede sig). Uden flaget
  opdaterer området hvert par sekunder — men om spillet nu når forbi intro til
  gameplay, og om dreng/skinner/tog er synlige, er IKKE bekræftet (brugeren
  slukkede boksen under testen).
  FØRSTE OPGAVE: bring boksen op igen UDEN `bringup_after_power.sh` (den lægger
  vnext12 tilbage og fjerner Chromium-EGL-lappen) — kør i stedet linjerne under
  "Gendan boksen efter genstart" i `docs/log/2026-10-01-chromium-fps.md` (ur,
  `pvrsrvkm` + `gpu_up.sh`, bindapi-lap med `BOXIP`), læg
  `devuan/gpu/eglplatform_x11/start_chromium_probe.sh` over på boksen (defaults
  er nu hardware-EGL + software-compositing + `--disable-gpu-watchdog` +
  `CYAN_DEPTHCLEAR=1` + zero-copy FRA), og start en ren kørsel på
  `https://poki.com/en/g/subway-surfers`. Bekræft med
  `chromium_cdp.py probe 8` og ved at hashe fb0's canvas-rektangel to gange
  (skal give FORSKELLIGE hashes). Klik derefter spillet i gang og afgør sammen
  med brugeren, om dreng/skinner/tog er synlige og spillet spilbart; mål først
  derefter fps (rAF + `fb_fps`). Vær opmærksom på: HDMI-udgangen kan blive slået
  fra ved Chromium-nedlukning (`echo 1 > /sys/class/display/HDMI/enable` giver
  billedet tilbage — scriptet gør det nu selv), og `--enable-zero-copy` skal
  være slået fra på denne stak."*

- **God start i en ny session (Chromium-sporet, 1. okt 2026) — AFLØST 2. okt:**
  (prompten nedenfor blev kørt; se "Ren kørsel med `--disable-gpu-watchdog`"
  længere nede og `docs/log/2026-10-01-chromium-fps.md` for den aktuelle status)
  *"Læs `docs/log/2026-09-30-chromium-fps.md` (HELE notatet, især
  "Status i ét blik", "Aftaler og beslutninger", "Gennembrud" og
  "Bruger-rapport"), Chromium-afsnittet i `TODO.md` og `OVERBLIK.md`.
  Branch er `chromium-fps`; seneste commits er `bb0e07f` (software-compositing),
  `ae025db` (hardware-EGL-lappen) og `7d2d17e` (første Chromium-spor).
  STATUS 1. okt 2026: brugeren ser Subway Surfers-intrografikken, men spillet
  er **ikke loadet/spilbart**. Hardware-EGL-init og WebGL 2.0 virker med
  EGL-proxyens `EGL_PROXY_CONFIG_FIX=1` + `EGL_PROXY_FAKE_VISUAL=0x21`;
  software-compositing-varianten giver 0 `GPU process exited` og `fb_fps`
  ~10,4/s. Det er uvist om regnbuen er væk, om spillet blot står i
  intro/loading, eller om `x11ws`-presenten stadig har format-/stride-fejl.
  FØRSTE OPGAVE: verificér boksens aktuelle Chromium-proces/flags og skærm;
  kør IKKE `bringup_after_power.sh` blindt, for den genskaber den gamle
  vnext12-proxy og fjerner EGL-lappen. Tag derefter en ren kørsel uden
  `--v=1`/trace, sammenlign et Chromium-screenshot med fb0, og afgør om fejlen
  ligger i Chromium-GPU-rasteren, i `x11ws`-presenten eller i spillets
  loading/netværk. Mål først fps når billedet er stabilt. Dokumentér i en ny
  `docs/log/2026-10-01-chromium-fps.md`, og opdatér TODO/OVERBLIK samme time."*

- [x] **Branch `chromium-fps` oprettet fra `cyan-polish`** (`17d0bc9`) —
  Chromium prøves som alternativ browser-vej. Alle FPS-/hybris-værktøjer følger
  med fra `cyan-polish`; `trunk` er ancestor og mangler dem.
- [x] **Chromium 150.0.7871.181 installeret på boksen** sammen med
  `start_chromium_probe.sh` og `chromium_cdp.py`. Den foreslåede
  `--use-gl=egl`-kommando er forkert for Chromium 150: buildet tillader kun
  `--use-gl=angle` med en ANGLE-backend.
- [x] **Første målinger:** hardware-ANGLE (`gles-egl`) fejler med
  `No suitable EGL configs found`; `gl-egl` fejler med
  `EGL_NOT_INITIALIZED`. SwiftShader giver WebGL 2.0 på en simpel testside, men
  spillets kontekst går tabt (`CONTEXT_LOST_WEBGL`, 37442), mens lyden kører.
  uBlock Origin 1.67 er MV2 og kan ikke indlæses i Chromium 150.
- [x] **Hardware-EGL-lappen virker (30. sep ~02:40):** EGL-proxyen filtrerer
  configs, matcher/aliaser `EGL_CONFIG_ID` og rapporterer X-visual `0x21`.
  Chromium holder GPU-processen på `--use-gl=angle --use-angle=gles-egl`,
  WebGL-testen giver `WebGL 2.0`, og Poki-spillet loades uden
  `GPU process exited`.
- [x] **Regnbue-fejl afkræftet og skærm verificeret (1. okt 2026):** Rå mmap-dump
  af fb0 (`fb_full.png`) viser 100 % skarpt billede uden farveforvrængning.
  Subway Surfers-intrologoet vises korrekt centreret i Poki-rammen.
  Årsag til fastfrysning/manglende gameplay fundet: Chromiums GPU-watchdog
  dræbte GPU-processen under tung load (`gpu-watchdog-crashed-in-gpu-init`, exit
  512), hvorefter WebGL gik tabt og Chromium faldt tilbage til `--use-gl=disabled`.
- [x] **Ren kørsel med `--disable-gpu-watchdog` (2. okt 2026 ~00:00):** boksen var
  genstartet (ny IP 192.168.0.103, ur 2013, `pvrsrvkm` ikke indlæst, bindapi-lap
  væk, en efterladt SwiftShader-Chromium på 310 % CPU). EGL-lappen var intakt
  (`2d66a43c`), og `bringup_after_power.sh` blev IKKE kørt; ur + `pvrsrvkm` +
  `gpu_up.sh` + bindapi-lap blev lagt på i hånden. Ren Chromium-kørsel uden
  `--v=1`/trace på `--use-gl=angle --use-angle=gles-egl` + software-compositing:
  **0 `GPU process exited`, 0 watchdog, 0 `CONTEXT_LOST`**, spillet loadet med
  WebGL 2.0 på `ANGLE (…, PowerVR Rogue G6110, OpenGL ES 3.1)`, rAF 3,0-3,6/s,
  skærmen 5,2 opdateringer/s. Farvetest mod fb0 afkræfter format-/stride-fejl i
  presenten. Detaljer: `docs/log/2026-10-01-chromium-fps.md`.
- [x] **Depth-clear-lap og HDMI-fald (2. okt 2026 ~00:35):** proxyen ER
  vnext15-kilden (md5 `54133609` = repoets `egl_proxy.c`), men
  `CYAN_DEPTHCLEAR` manglede i Chromium-starten; den er nu standard, og proxyen
  logger én `force-depth-clear` pr. frame i spillets fbo (fbo=23, 1031x580).
  Samtidig slog en hardware-EGL-Chromium HDMI-udgangen fra ved nedlukning
  (`hdmi remove from lcdc0`, `enable=0` → sort TV, mens X kørte fint);
  `echo 1 > /sys/class/display/HDMI/enable` gav billedet tilbage, og
  `start_chromium_probe.sh` tænder nu udgangene igen efter nedlukning og 8 s
  efter start (`restore_display`).
- [x] **ÅRSAG til det frosne spilbillede fundet (2. okt 2026 ~00:45):**
  **`--enable-zero-copy`**. Med flaget stod spil-canvas' område på fb0 stille
  (identisk md5 i 12 s), mens Chromiums egen gengivelse ændrede sig ved hvert
  CDP-screenshot — altså en forældet canvas-buffer i compositoren, ikke en
  fejl i spillets logik. Uden `--enable-zero-copy` skifter fb0's canvas-område
  hash hvert par sekunder (målt 4 forskellige hashes på 12 s). Flaget er nu
  slået FRA som standard i `start_chromium_probe.sh`.
- [ ] **6. okt 2026: Chromium-vejen crasher i rendereren — to nye fund.**
  (1) Fejl i 2. okt-rettelsen: `start_chromium_probe.sh` havde stadig en
  hårdkodet `--enable-zero-copy`, så zero-copy var ALDRIG slået fra i
  "uden flaget"-kørslen; linjen er fjernet (script md5 `297429ac`).
  (2) To rene kørsler med frisk profil endte begge i "Aw, Snap!": første kørsel
  med et PVR/RGX-firmware-fault (`BIF0 - FAULT` + `Guilty Lockup`, samme klasse
  som Firefox-sporet 26. aug) og SIGSEGV i rendereren; anden kørsel UDEN
  GPU-fault, hvor rendereren i stedet døde af glibc's
  `stack smashing detected` (SIGABRT) under spillets asset-load — samme
  renderer begge gange (`--renderer-client-id=5`). **RODÅRSAG (6. okt ~21:55):
  det er V8.** Crashpad-dumperne er symboliseret via Debians debuginfod
  (build-id `f0e2662b…`): crashene ligger i V8's GC-markering
  (`ConcurrentMarking::RunMajor`, `UnifiedHeapMarkingVisitorBase::Visit`) og i
  Maglev-JIT-kompileren, plus glibc `stack smashing detected` i en
  renderer-worker-tråd. Fire isolationskørsler crashede alle igen:
  annoncedomæner blokeret, `--js-flags=--no-concurrent-marking
  --no-parallel-marking`, `--js-flags=--single-threaded` og
  `--js-flags=--jitless`. Spillet *renderer* fint (grønt spilbillede på fb0)
  indtil JS-motoren dør. GPU-stakken er ikke årsagen (kun den første kørsel
  havde et PVR-fault). **7. okt:** dertil kommer at Pokis reklame-pause
  blokerer for spillet når annoncerne er blokeret (uBlock Origin Lite er nu
  installeret i `/home/kristian/ublock-origin-lite`), og at boksens
  selv-nedlukning er kernens termiske trip ved 120 °C under alle-kerner-last.
  Næste: (1) få uBOL i "complete"-mode via et fysisk klik i dens UI, (2) lav en
  tungere spillignende stress-side og kør A/B mellem hardware-EGL og
  SwiftShader, (3) ellers samme kørsel på boks 2 for at skelne hardware fra
  software — eller parkér Chromium-sporet og gå tilbage til Firefox-vejen.
  Detaljer: `docs/log/2026-10-06-chromium-fps.md`.
- [ ] **Næste (ny session, 2. okt):** boksen skal tændes igen. Bring den op uden
  `bringup_after_power.sh` (se prompten øverst i Chromium-afsnittet), start en
  ren kørsel og afgør med brugeren: er dreng/skinner/tog synlige og spillet
  spilbart med zero-copy slået fra? Derefter: (a) mål fps (rAF + `fb_fps`) —
  bemærk at 5,2 skærm-opdateringer/s blev målt MED zero-copy, så tallet skal
  tages om, (b) angrib fps-loftet med 720p eller mindre vindue, (c) sæt en
  MV3-adblocker ind (uBlock Origin Lite) for fair sammenligning med Firefox,
  (d) integrér EGL-lappen + hardware-EGL-starten i `bringup_after_power.sh`
  (i dag overskriver den EGL-lappen med vnext12).

Videre (prioriteret rækkefølge, aftalt aug 2026):
- [x] **Kernel-rebuild-regression: WiFi mangler — løst (16. nov 2026)** — den
  aktuelle kernel har `bcmdhd`. Efter at `myinit` har monteret `system.img`,
  indlæses firmwaren, `wlan0` får DHCP og virker sammen med Ethernet.
- [x] **Tid uden RTC — NTP og HTTP-fallback (16. nov 2026):** NTP virker fra
  både laptop og boks. Den oprindelige chrony-fejl var `socket(AF_INET) =
  EACCES`, fordi `_chrony` manglede primær GID `3003/inet`; supplerende grupper
  ryddes ved privilege-drop. `_chrony` bruger nu `inet` som primær gruppe, og
  numeriske kilder i `/etc/chrony/sources.d/geekbox-fixed.sources` gør NTP
  uafhængig af tidlig DNS. `geekbox-clock-sync` er beholdt som fallback og
  gendanner seneste epoch fra eMMC.
- [x] **Golden game-runtime til nye bokse (16. nov 2026):**
  `devuan/gpu/export_game_kit.sh` eksporterer GPU-platform, Firefox-shims,
  hjælpescripts og en minimal spilprofil (6,2 MB). `provision_game_box.sh`
  installerer vendor-`system.img`, Hybris-broer, runtime, launcher, ikon,
  sudo-regel, aktuel `myinit.sh` og tidsfix på en nyflashet boks.
- [ ] **Byg og test næste spilklare image:** kræver sudo-adgangskode til
  `devuan/09_make_emmc_img.sh`; derefter fysisk loader-tilstand til
  `devuan/testflash.sh` og provisioning af den nye boks. Se
  `docs/log/2026-11-16-boot-stability.md`.
- [x] Sikkerhed: ssh strammet (dropbear `-s` = kun nøgler), bruger `kristian` oprettet (sudo-gruppe, nøgle-login), OpenSSH-service disabled
- [ ] Skift kodeord: `passwd` (root) og `passwd kristian` på boksen — gøres af ejeren selv
- [x] WiFi: VIRKER (aug 2026) — nl80211 + wpa_supplicant, wlan0 får DHCP ved boot via /etc/network/interfaces. Bemærk: `wext` virker ikke på denne bcmdhd, brug `nl80211`. Kræver `isc-dhcp-client` + `wireless-tools` (installeret på boksen)
- [ ] NetworkManager til wifi: script `devuan/08_network_manager.sh` skrevet (aug 2026) — NM + nm-applet styrer wlan0 (nye netværk vælges i LXDE-bakken eller med `nmtui`), eth0 bliver på ifupdown/myinit så ssh-debugstien er uændret. Scriptet migrerer kendte netværk fra wpa_supplicant.conf til NM-nøglefiler, så boksen ikke falder af nettet ved skiftet. **Afventer test på boksen** — kør `sudo devuan/08_network_manager.sh /dev/sdX1` med kortet i læseren
- [x] Grafisk miljø: VIRKER (aug 2026) — X + LXDE via **fbdev** med **nodm** autologin som `kristian`. Vigtige fælder løst: (1) fb0 rapporterer tilfældig bpp ift. reel buffer (EDID-race) → myinit normaliserer med fbset + vælger DefaultDepth 24/16 efter målt bufferstørrelse; (2) `xserver-xorg-legacy` + `allowed_users=anybody` kræves da der ikke er KMS; (3) bruger skal være i `input`-gruppen for at X kan åbne /dev/input/event*; (4) lightdm erstattet af nodm (lightdm's logind-seat-detektion virkede ikke her); (5) `systemd-sysusers` fejler på 3.10 (EINVAL på lock) → divert'ed væk så postinsts bruger adduser-stien; (6) adwaita-icon-theme .deb kunne ikke xz-dekomprimeres på boksen → ompakket til gzip på PC'en
- [x] Desktop: VIRKER (X+LXDE via fbdev, nodm autologin, mus/tastatur)
- [x] Lyd: VIRKER (aug 2026) — HDMI-lyd via YouTube verificeret. Tre lag af problemer: (1) trixies libasound2t64 bruger 64-bit-time ioctls som 3.10 ikke kender (ENOTTY ved open) → løst med **libasound2 fra Devuan daedalus** (32-bit time) i `/opt/alsa-da` + `LD_LIBRARY_PATH` via `/etc/profile.d/alsa-legacy.sh`; (2) vendor-driverens almindelige write-sti er i stykker (hw_ptr=0) — kun **mmap via dmix** virker → vendor's `/etc/asound.conf` (fra vendor_root) giver default-enheden `dmixer`; (3) PA's udev-detect lavede direkte hw-sinks (tavse) → `/etc/pulse/default.pa` bruger nu eksplicit `load-module module-alsa-sink device=dmixer`. NB: disse ændringer ligger på kortet, ikke i byggescripts — dokumenteres hvis kort genbygges
- [x] Boks 2 på eMMC (aug 2026) — flashet direkte fra laptop: `09` (in-place patch af update.img) + `UF`, parameter via dd-metoden. Fælder løst undervejs: forældet myinit i rootfs, carrier-guard på down-interface, fb stride/bpp-mismatch, truncerede lxde-configs efter hårde slukninger. Se docs/boksen/flash.md §10. Øvrige bokse: samme fremgangsmåde
- [x] lxterminal som standard i eMMC-imaget (aug 2026) — `devuan/extra_packages.sh` samler ekstra rootfs-pakker i en EXTRA_PACKAGES-liste (pt. lxterminal, locales, console-setup, chrony), bevidst uden om 07 der kun er desktop+lyd. 09's preflight-vagt stopper bygningen hvis pakkerne mangler i rootfs'en
- [x] Dansk tastatur helt (æ/ø/å) + dansk tidszone i eMMC-imaget (aug 2026) — æ/ø/å blev slugt ved indtastning i X fordi rootfs'en manglede et UTF-8-locale (den er bygget før 01 fik locales-pakken, så 01's locale-blok aldrig kørte her): i C-localet kan XLookupString ikke konvertere ikke-ASCII-keysyms. Fix: `locales`+`console-setup` (sidstnævnte giver også dansk tastatur på tty1-6; /etc/default/keyboard dækker kun X) via extra_packages.sh, som nu også genererer da_DK.UTF-8 og skriver /etc/default/locale (nodm's pam_env læser den, så LXDE-sessionen får LANG). Tidszone: /etc/localtime→Europe/Copenhagen + /etc/timezone. Verificeret på begge bokse: danske menuer, æøå kan tastes, LANG=da_DK.UTF-8 i sessionen
- [x] **Sort skærm efter flash (kun muse-markør, panelet væk) — LØST 18. aug 2026.** Årsagen var to trivielle ting oven i hinanden, ikke vendor-driveren: (1) skrivebordsbaggrunden manglede (`/etc/alternatives/desktop-background` ejes af desktop-base, som vi ikke installerer) → helt sort skrivebord; (2) **TV'et beskærer ~2,3 % på alle fire kanter** (~25 linjer top/bund, ~48 px i siderne) → lxpanel på 26 px nederst forsvandt helt, og menu-ikonet på x=0-40 med det. Displayet var aldrig i stykker: boksen tegnede et korrekt 1920x1080-billede helt ud i kanterne (verificeret ved at hente framebufferen ned som billede). Fix: tapet-symlink + `devuan/fb_overscan.py` (skrumper til 95 % centreret via fb-var'ens grayscale/nonstd, da kernens egen `rk_fb_disp_scale()` er død kode) hængt op i lxsession-autostart. Begge dele i 07 og 09. Verificeret på boks 3. NB: beskæringen sker **ikke** hver gang — fire boots samme aften: klippede/fin/klippede/fin, afhængigt af HDMI-forhandlingen. Det er hele forklaringen på "første boot sort, næste boot fin". NB2: brugeren skal være i gruppen `video`, ellers kan sessionens script ikke åbne `/dev/fb0` og fejler TAVST i autostart (rettet i 07 ved useradd + vagt i 09). **Alle fælder og blindgyder: docs/boksen/skaerm.md** — især at `/dev/mem` på `fb0/phys_addr` er en IOVA og ikke framebufferen, hvilket hele "kun de øverste 950 linjer"-teorien byggede på. Gammel erfaringsliste (stadig gyldig om DPMS og kernens timing-init):
  1. **DPMS-blank-stien er brød** (solid dokumentation: dmesg "hdmi remove from lcdc0" + "blank mode:4" præcis 10 min efter X-start; billedet vågnede ikke igen — kun hw-markøren tilbage). Fix: ServerFlags BlankTime/StandbyTime/SuspendTime/OffTime=0 i fbdev.conf (07 + imaget).
  2. **Rodårsag fundet (18. aug 2026): U-Boot-logo-overdragelsen i DTB'en.** Symptomet var, at kun de øverste ~950 linjer nåede skærmen (panelet i bunden væk) selvom fb-indholdet var komplet i RAM (`/dev/mem`) og X renderede fint (`xwd`) — praktisk taget altid på FØRSTE boot efter flash, og kureret af en strømcyklus. Forklaringen ligger i vendor-kilden: med `/fb/rockchip,uboot-logo-on = <1>` + `rockchip,disp-policy = <2>` (BOX_TEMP) kalder kernen **aldrig** `load_screen()` på den primære LCDC (rk3368_lcdc.c:2239) — den læser `screen->mode` ud af U-Boots registre (rk3368_lcdc.c:401-415) og reprogrammerer først timingen hvis HDMI'ens opløsning tilfældigvis afviger (rk_fb.c:3543-3561). Flaget ryddes kun af Androids `RK_FBIOSET_CONFIG_DONE`-ioctl (rk_fb.c:2856), som X/fbdev aldrig kalder → kernen stoler på loaderen for evigt. NB: målt på en dårlig boks er win0 selv helt korrekt (`x_act/y_act/dsp_x/dsp_y = 1920/1080/1920/1080`, 1:1) — afkortningen sidder i de timing-registre `disp_info` ikke viser, og som kun `load_screen()` skriver. Samme rodårsag forklarer at DPMS-blank ikke kan vågne igen, og fb'ens bpp/stride-inkonsistens som myinit lapper på. **Fix-forsøg 1 FEJLEDE: `uboot-logo-on = <0>` gør at boksen IKKE BOOTER** (målt 18/8: LED lilla, aldrig blå). Flaget styrer også U-Boots egen display-init via `board_fbt_preboot()`, hvis definition mangler i vores U-Boot-kildetræ — kunne ikke læses ud af kilden, måtte måles. Rollback: `patch_uboot_logo.py <image> --value 1` + reflash. **Fix-forsøg 2 (ikke afprøvet): `rockchip,disp-policy` 2 (BOX_TEMP) → 0 (SDK)** — gør rk_fb.c:3559's tredje betingelse sand, så `load_screen()` kører ved HDMI-connect, uden at røre loaderen. `devuan/patch_uboot_logo.py` (nu med `--prop`) + `09` med `DTB_PATCH=policy|logo|none`. Runtime-test af teorien uden reflash: skriv en ANDEN opløsning til `/sys/class/display/HDMI/mode` og tilbage igen. **Beviskæde, kildehenvisninger og diagnostik: docs/boksen/skaerm.md**
  3. ~~Manglende fontconfig-cache~~ var en FEJLSLUTNING som årsag til det sorte skærm (den nye boks havde varm cache i imaget og kom alligevel sort op). `fc-cache -f` i extra_packages.sh beholdes — det forkorter reelt første boot, men det var ikke synderen.
  4. dmesg-flood der ødelægger boot-beviser: 3.10-kernens compat-lag logger et komplet register-dump for HVERT kald til clock_gettime64 (armhf-syscall 403, som 3.10 ikke kender → ENOSYS) — glibc 2.41/t64 kalder det konstant fra alle 32-bit processer. Harmløst, men drukner alt andet i dmesg.
- [x] Desktop-baggrunden var sort efter flash — pcmanfm's wallpaper peger på /etc/alternatives/desktop-background, som desktop-base ikke er installeret til at eje. Fix: symlink til /usr/share/lxde/wallpapers/lxde_blue.jpg (07 + boksens eMMC)
- [x] Efter-flash-efterbehandling scriptet (aug 2026) — `devuan/emmc_first_boot.sh` (resize2fs + 2 GB swapfil; swapfilen kan ikke ligge i det faste image — se docs/boksen/flash.md §10 "Efter første eMMC-boot"). Samme session: 09's verifikation gjort OOM-sikker (hashing i 8 MiB-bidder) — se docs/boksen/flash.md §10 fælde 7
- [ ] **Beslutning: skal overscan-kompensationen køre altid?** Ligger nu i autostart med 95 % — panelet forsvinder aldrig, men prisen er permanent sort kant (~27 px top/bund, ~48 px i siderne) og let blødere skrift. Alternativ: tag linjen ud og kør `fb_overscan.py` manuelt på de ~50 % af boots hvor panelet mangler. Pænest af alt: slå overscan fra i TV'ets menu (Billedstørrelse → Skærmtilpasning, eller omdøb HDMI-indgangen til "PC") og drop kompensationen helt
- [x] **Boks 4 flashet og verificeret (19. aug 2026)** — første boot var rigtig: blåt tapet, synligt panel, overscan-kompensationen kørte af sig selv (`vindue 1824x1026 på 48,27`), chrony havde sat uret. Det krævede TRE rettelser, ikke én: tapet-symlink, `fb_overscan.py` i autostart, og brugeren i `video`-gruppen — uden den sidste fejlede kompensationen **tavst**. Se docs/boksen/skaerm.md §11 for kæden. Nye fund: `sudo` var slet ikke installeret (kun gruppen — nu i `extra_packages.sh` + vagt i 09), og boksen har ingen MAC i sin IDB, så den får en tilfældig ved hver boot (ny IP hver gang; brug `devuan/find_box.sh`)
- [x] **Mus/tastatur og lyd døde tavst — to udevd'er (19. aug 2026)** — initramfs'ens `udevd --resolve-names=never` overlever ind i rootfs'en, rcS starter endnu en, og udev-databasen bliver aldrig skrevet (`/run/udev/data` tom). Følge: X får INGEN input-enheder (kun linjen "The server relies on udev..." i Xorg.0.log, ingen fejl) OG PulseAudios ALSA-sink falder tilbage til `auto_null`, så lyden er væk. Fix: `pkill -9 udevd` i `myinit.sh` før `exec /sbin/init`. Se docs/styresystemet/devuan.md §5.4b. Lydens **anden** halvdel: PA skal startes med daedalus-libasound — `Exec=env LD_LIBRARY_PATH=/opt/alsa-da/... start-pulseaudio-x11` i `/etc/xdg/autostart/pulseaudio.desktop`. NB: `/etc/profile.d` og `/etc/environment` rækker IKKE (kun login-shells / nodm's session får dem ikke), og en `Xsession.d`-snippet er direkte farlig: det gamle bibliotek mangler symboler nyere programmer kræver (`aplay`: `undefined symbol: snd_pcm_subformat_value`), så hele sessionen kan dø
- [x] **Automatisk udvidelse af rodfilsystemet (19. aug 2026)** — `myinit.sh` sammenligner nu filsystemets størrelse med partitionens og kalder `resize2fs` hvis der mangler over 5 %. Stateless (ingen markør-fil), og kører som PID 1 før init, hvor ingen andre skriver på disken. Baggrund: imaget har et 1,4 GB filsystem, browser-cache fyldte det på en aften, og en **fuld disk dræber X-sessionen TAVST** — tom `.xsession-errors`, ingen logs, ser ud som en helt anden fejl. Fælde fundet undervejs: `/proc/mounts` har to poster for `/` (initramfs' `rootfs` først, den rigtige `/dev/mmcblk0p6` bagefter) — tag den SIDSTE `/dev`-post, ellers springer guarden alt over. `emmc_first_boot.sh` beholdes til swapfilen. **`df` hører i de første tre kommandoer man kører, når noget uforklarligt går i stå**
- [x] **syslog-daemon i imaget (19. aug 2026)** — `sysklogd` i `extra_packages.sh` + vagt i 09. Uden den gik nodms fejlbeskeder i ingenting, og både den fulde disk og det døde udev var usynlige
- [x] **Hele kæden verificeret på en frisk flash (19. aug 2026, boks 6)** — ved FØRSTE boot, uden manuelle efter-trin: `resize2fs` kørte selv (`/root/resize.log`: "now 3799552 (4k) blocks long", 15 GB), præcis én udevd med 204 poster i databasen (mus + tastatur virker), rsyslog kører, tapet, overscan-kompensation, `sudo`, dansk locale og ur via chrony. Lyden manglede først, fordi PA's Exec-patch kun lå i `07`, som ikke var genkørt — **en rettelse i et script der ikke bliver kørt igen, er ikke en rettelse**. Derfor ligger den nu også i `09` med vagter, ligesom tapet-symlinket og `video`-gruppen. Regel fremover: alt hvad 07 sætter op, og som en boks ikke kan undvære, skal have et sikkerhedsnet i 09, fordi 09 altid kører før en flash
- [x] Nye scripts fra aug 2026 nævnt i `docs/boksen/vaerktoejer.md`: `testflash.sh`, `find_box.sh`, `rollback.sh`, `fb_overscan.py`, `patch_uboot_logo.py` (25. sep 2026 udvidet med §6.1: FPS-/cyan-måleværktøjerne, herunder `devuan/box.sh`, `s1_variants.sh`, `s1_snapshot.sh`)
- [x] **Swapfil laves automatisk (19. aug 2026)** — `myinit.sh` laver en 2 GB swapfil ved første boot hvis der ikke er nogen, efter dropbear så ssh virker imens (dd'en tager 1-2 min). Baggrund: firefox med YouTube dør uden swap på 2 GB RAM — men **maskinen bliver ved at køre**, det er firefox' egen proces der lukkes, og der er INGEN "Killed process" i kernens log. Beviset ligger i `~/.mozilla/firefox/*/minidumps/*.dmp`. Fælde i fælden: test ikke med `[ -s /proc/swaps ]` — procfs rapporterer altid størrelse 0, så testen er altid sand. **`emmc_first_boot.sh` er dermed kun til ældre bokse**; nye får både resize og swap af sig selv
- [x] **rsyslog druknede i syscall-403-floden (19. aug 2026)** — 3.10 dumper alle registre ved hvert `clock_gettime64`-kald, hvilket blev ~30 MB/time skrevet til eMMC'en (syslog + kern.log) så snart rsyslog var installeret. Dumpet er KERN_WARNING, så prioritet kan ikke bruges. `09` lægger nu et indholdsfilter i `/etc/rsyslog.d/`. Målt: fra ~950 linjer/45 s til 0, mens `logger` stadig kommer igennem. NB: rsyslogs `regex` er POSIX BRE (`+` er et almindeligt tegn, `(a|b)` virker ikke) — brug `ereregex`
- [x] **Grafisk wifi (19. aug 2026)** — `network-manager` + `network-manager-gnome` i pakkelisten (16 MiB inkl. 16 afhængigheder). Den ikke-oplagte del er polkit: standardreglerne kræver en "aktiv session", og nodm laver ikke en, så uden en gruppebaseret regel kan man SE netværkene men ikke tilslutte sig. `09` sætter `netdev`-gruppen + `/etc/polkit-1/rules.d/50-nm-netdev.rules`. eth0 bliver bevidst `unmanaged` (ssh-vejen skal ikke afhænge af NM); wlan0 må ikke stå i `/etc/network/interfaces`, ellers lader NM den være. Verificeret: nm-applet i bakken, wifi-liste, tilsluttet. NB: er både boks og laptop på wifi, kan routerens client isolation blokere ssh mellem dem — brug kablet
- [x] **Firefox afbrydes med "stack smashing detected" (19. aug 2026) — dæmpet, ikke løst.** Ægte hukommelseskorruption (SIGABRT fra glibcs stak-canary), IKKE pladsmangel: swappen urørt, 1 GiB fri. Ramte både hovedprocessen og isolerede indholdsprocesser (kernen: `Comm: Isolated Web Co`, `potentially unexpected fatal signal 6`), på både youtube.com og dr.dk. **Sporet er lukket på denne boks:** vendor-kernen er bygget uden `CONFIG_COREDUMP` (`/proc/sys/kernel/core_pattern` findes ikke) og firefox' egen minidump-generering fejler — ingen af de to veje til et stakspor virker. Arbejdshypotese (ubevist): firefox' seccomp-sandkasse emulerer systemkald kernen mangler, og `clock_gettime64` kaldes tusindvis af gange i minuttet. Fire indstillinger i `/etc/firefox-esr/firefox-esr.js` (lagt ind af 09): `security.sandbox.content.level=0`, `fission.autostart=false`, `dom.ipc.processCount=1`, `browser.sessionstore.resume_from_crash=true`. Derefter 7 min YouTube uden nedbrud, og procestypen der crashede findes ikke længere. **Vi isolerede IKKE hvilken indstilling der var afgørende** — én test ville afgøre det: sæt sandkassen tilbage til 2 og se om nedbruddene vender tilbage; virker det, kan site-isolation tændes igen. Se docs/faeller.md fælde 14
- [x] Diagnostik til næste gang: `myinit.sh` sætter nu
  `/proc/sys/debug/exception-trace=1` og
  `/proc/sys/kernel/print-fatal-signals=1` ved hver boot (16. nov 2026).
- [ ] `passwd` for kristian + root på alle bokse (07 sætter midlertidigt `geekbox`)
- [ ] Genkør `sudo devuan/extra_packages.sh` så `sudo` kommer i bygge-rootfs'en før næste image
- [x] **Stabil eth0-MAC udledt fra CPU-serien (16. nov 2026):** `myinit.sh`
  beregner en lokalt administreret MAC som `02` plus fem bytes fra
  `sha256(/proc/cpuinfo Serial)`. Hver boks får dermed en stabil, unik adresse
  uden en manuel identitetsfil. Efter strømcyklus blev `02:fe:f1:8b:9f:77`
  verificeret på den aktuelle boks.
- [ ] Boks 1: opdatér `/root/myinit.sh` til repoets nuværende version ved lejlighed (`ssh -i ~/.ssh/geekbox_key root@<ip> 'cat > /root/myinit.sh' < devuan/myinit.sh`) — dens ældre myinit virker i dag, men kun fordi dens PHY-timing og EDID-race tilfældigvis opfører sig (se docs/boksen/flash.md §10, fælde 3+4)
- [x] **RTC/tid: endeligt arbejdsfix (16. nov 2026)** — boksen har stadig
  intet RTC-batteri og starter i 2013. Chrony/NTP virker nu med `_chrony` i
  primær GID 3003/inet og numeriske kilder. `clock_sync.sh` gendanner seneste
  epoch fra eMMC og synker via gatewayens HTTP-Date som fallback. Se
  `docs/log/2026-11-16-boot-stability.md`.
- [x] **GPU bragt til live (20. aug 2026)** — GLES 3.1 på PowerVR G6110 via hybris-stakken: vendors system.img loop-montet ved /system (myinit), logd+servicemanager+pvrsrvctl (`devuan/gpu/gpu_up.sh`), `cma=128M` i parameteren (ellers EPERM på 2. CMA-buffer), system()-shim mod glibc-2.41-EFAULT. Eget test-program renderer 500 frames (docs/grafik/gpu-historien.md §5.15, `devuan/gpu/test_triangle.cpp`). NB: X kan ikke køre samtidig med hwcomposer-præsentationen — testen kører med nodm stoppet
- [x] **WebGL-frysen i spil — historisk fejlsøgning (25.-26. aug 2026; afsluttet 16. dec):** WebGL 2.0 + hele UI'et virker med Basic-kompositoren, men Subway Surfers (poki.com) frøs efter første frame (0 fps; main ~118 % CPU; content-clock_gettime-storm ~3,8 kHz; SoftwareVsyncThread-spin ~1,8 kHz; ingen GPU-proces). **`layers.acceleration.disabled=false` (GL-layers, webrender stadig false) får spillet til at animere i vinduet** (70–168k px/2–4 s; present #250+), og efter genstart virker den simple testside end-to-end (root 518k px + fb0 329k px/2 s) — **men skærmen opdaterer IKKE for spillet** (første frame når root, derefter 0; to svigtmønstre: GPU-proces-DeviceReset midt i kørslen ELLER blot sænket present-rate ~5 fps). To spil-kørsler tog boksen ned. **Stress-siden er bygget + kørt uden måle-læsninger (run C, 25. aug nat): GPU-proces DeviceReset WR_POST_UPDATE ~1 min inde; derefter renderer WebRender SORTE frames ind i EGL-overfladen — rAF/FPS/presents kører videre, vinduet er sort på skærmen, resten af skærmen har fine farver; gdb viser presents kører; xrefresh hjælper ikke; ingen CONTEXT_LOST. REVIDERET KONKLUSION: frysen = render-fejl efter GPU-genstart, IKKE present-/kompositeringsfejl; fb-driverens read-wedge (XGetImage/fb0 i D-state) er et separat måle-artefakt.** Run D (gfx:5): reset allerede ved present #2–3; MOZ_LOG=gfx:5 giver intet output. **Standalone GLES-loop UDFØRT (300 swaps uden fejl, 2,2 fps): vendor-stakken overlever — fejlen er Firefox/WebRender-samspillet; test_client-artefakt (fmt=4 RGB_565 vs hårdkodet RGBA8888-konvertering) skal rettes.** Run E+F (scale=1 og 0,5): begge overlevede 800+ presents / 0 reset → **reset'et er flaky (~50 % af kørslerne), ikke canvas-afhængigt**; Firefox-kompositor-kadence ~1,4 Hz uafhængig af canvas-størrelse (vsync-problematik). **PRIMÆR HYPOTESE (buffer-race):** Firefox laver 1×1→resize-dansen; `destroyBuffers()` sletter busy-buffere → use-after-free → sporadisk GL-fejl → WR_POST_UPDATE-reset; standalone-klienten laver ikke dansen og reseter aldrig. **Næste:** fiks buffer-lifecycle (retire, slet aldrig busy), genbyg eglplatform_x11.so, mål reset-raten over 4-6 kørsler → derefter swap/queue-fejllogning, kompositor-verifikation (WebRender vs. gammel GL-layers), resize-reproduktion, kadence (~1,4 Hz) → til sidst test spillet + andre WebGL-sider (Shadertoy, aquarium/three.js, Basemark sidst). Detaljer: docs/grafik/gpu-historien.md §5.15d, `docs/log/2026-08-25-gl-layers.md`, værktøjer i `devuan/gpu/eglplatform_x11/` (webgl_stress.html, wedge_capture.sh, capture_stress.sh, stall_capture.sh, xdump.c, rootdiff.c, x32probe1-4.c, start_game.sh). **STATUS 23:45:** buffer-fixet (retired, slet aldrig busy, md5 409af875) er bygget + installeret, men reset'et skete stadig (run 1, 98 s/#100, 0 retire-hændelser) — hypotesen er ikke bekræftet; `gfx.webrender.force-disabled=true` ændrer intet (Firefox 128 har kun WebRender når acceleration er til — 25 WR*-tråde i GPU-processen). **`gl_reset_probe` UDFØRT (23:41): 300 frames 1280×720, glGetError/eglGetError pr. frame → 0 afvigelser** (bevis: `devuan/gpu/beviser/gl_reset_probe-2026-08-25.log`) — vendor-GL ren, reset'et er WebRender-intern. **Bugzilla-signaturmatch:** 1989579 (dup af 1986254 → 1667748) viser præcis vores sekvens (`WR_POST_UPDATE` efter `Failed to compile vertex shader` → `Handling webrender error 2`); desktop-rodårsag der var dma-buf-fd uden CLOEXEC arvet af child-processer. **RUN G (00:1x): RUST_LOG virker på ESR; ALLE shaders kompilerede Success (inkl. 1989579-shaderne), men reset kom alligevel ved #950 / ~11 min — UDEN shader-/GL-fejl og uden dmesg-signatur → shader-hypotesen AFKRÆFTET; reset kan komme sent; ~1,4 Hz er sandsynligvis transfer-cap ~2M px/s på fuld-vindue-presents.** **GENNEMBRUD 26. aug morgen — GPU-MMU-fault:** dmesg viser PVR-kernens `BIF0 - FAULT` (TPUA_USC læser fra umappet 0x0102FF9540) + `Innocent Lockup`-recovery → kontekst ødelagt → WR_POST_UPDATE. **`gfx.webrender.precache-shaders=true` gør shader-fejlen (`cs_border_segment` ved warmup) + reset DETERMINISTISK (målt 3×, #50–#150 / ~1–3 min); uden precache kompilerer shaderen Success og reset er flaky.** gdb fangede SIGSEGV i Renderer-tråden efter reset. **BUFFER-FIX INSTALLERET (01:1x, md5 4ba7a90d): `destroyBuffers()` flytter ALLE buffere til retired-kø (frigøres efter 3 presents) — PVR-MMU-faulten er VÆK (0 i dmesg), stress-kørslen stabil (#350–450 uden reset mod tidligere #2–#150 flaky; ét sent reset ved ~#450); FPS ~1,5 (2,7 kun med gdb-breakpoint på eglMakeCurrent — skjult flaskehals, ikke produktionsløsning).** **SUBWAY SURFERS FRYS FORKLARET (01:5x): spillets Unity-shaders kræver #extension GL_EXT_draw_buffers + GL_EXT_frag_depth, og driver-kompileren afviser begge — GL_EXT_draw_buffers står i GL_EXTENSIONS men kompilerer ikke (målt ES2+ES3 med shader_ext_test.c); GL_EXT_frag_depth mangler helt. Spillet kan derfor ikke rendere → frys. Dette er den egentlige spil-blokade, separat fra buffer/GPU-reset-sporet.** **WEBGL1-TVANG AFKRÆFTET (02:1x): webgl.enable-webgl2=false + driver-patch (GL_EXT_draw_buffers fjernet fra udvidelseslisten via bind-mount) — spillet fejler stadig: Unitys egne shaders kræver MRT-direktivet, og kompileren afviser det uanset udvidelseslisten (målt med trivial_test.c). Konklusion: MRT-blokaden er en 2016-æra driver-begrænsning, ikke konfigurationsfejl. Reverse-engineering/erstatning af bloben er urealistisk (lukket USC-firmware; flerårigt driverprojekt).** **Næste:** research nyere PowerVR-DDK til RK3368 (draw_buffers) som afgrænset spor, ELLER find spil uden MRT-shaders; buffer-fixet beholdes; dmesg-overvågning i start_game.sh. Detaljer: docs/grafik/gpu-historien.md §5.15e, `docs/log/2026-08-26-gpu-fault-gennembrud.md`, beviser i `devuan/gpu/beviser/`.**
  - **DDK-SPORET (26. aug 02:3x–04:0x): DDK 1.5@3830101 fundet (leddaz-dump-stash, Android 6.0.1) og PRØVEINSTALLERET med NEGATIVT resultat:** 1.5-userspace (32-bit) + Android 6.0-libc (`__register_atfork` mangler i 5.1-libc) hænger boksens indbyggede KM **hårdt ved EGL-init (2× wedge, anden gang på rent filsystem)**. **KM'en er bygget ind i kernen** ("Rogue L 0.22", tom /proc/modules, insmod "Invalid module format", rmmod "not supported") → 1.5-KM kræver kernel-rebuild, ikke .ko-bytte. Dumpets pvrsrvctl er 64-bit (ubrugbar på 32-bit-stakken). Restore til 1.4 gennemført og verificeret (baseline bekræftet); `/system`-image forstørret 192→254 MB (var 100 % fuldt). **Spor-videre (foreslået):** (a) 1.5-KM via kernel-rebuild (stort), (b) spil uden MRT-shaders, (c) accept. **LØSNINGEN ER DOKUMENTERET (26. aug ~04:2x):** `docs/log/2026-08-26-ddk15-kernel-rebuild-loesning.md` beskriver den fulde vej — 3.10-kernel-rebuild med 1.5-KM fra `geekboxzone/mmallow_kernel` (gren `geekbox`, `drivers/gpu/rogue`) + løsning af blokaderne (`__register_atfork` via shim/patch, 64-bit `pvrsrvctl` via dumpets 64-bit-runtime). **→ OVERTAGET: hele vejen er GENNEMFØRT + verificeret (næste entry).** Detaljer: `docs/log/2026-08-26-ddk-proeveinstallation.md`, plan i `docs/log/2026-08-26-ddk-handover.md`.**
  - **DDK 1.5 KØRER NU (26. aug ~15:3x, gennemført):** kernel-rebuild-vejen er
    FULDFØRT og verificeret på boks 1: genbygget 3.10-testkernel (PVR fra +
    TRACING + VT) booter; 1.5-KM `.ko` (Rogue_DDK_Android 1.5@3830101) insmod'et;
    1.5-UM (32-bit) + 64-bit pvrsrvctl + frisk 6.0-libc installeret;
    `pvrsrvctl-exit=0`; **`shader_ext_test` = draw_buffers OK (ES2+ES3)**; **Firefox
    WebGL = OK**; **GL_VERSION = "OpenGL ES 3.1 build 1.5@3830101"** (gl_version_probe).
    **MEN Subway Surfers fryser STADIG (26. aug ~16:0x):** spillet kræver også
    `GL_EXT_frag_depth` (ES2-probe: "Extension GL_EXT_frag_depth not supported" →
    WebGL context lost — bevis `/tmp/ff_poki.log`); 1.5's ES2-sti mangler både
    udvidelsen og `gl_FragDepthEXT` (kun ES3-kernens `gl_FragDepth` virker;
    `frag_depth_test.c`). → draw_buffers var nødvendigt men ikke nok.
    Restpunkter: (a) næste kernel-byg: `CONFIG_ANDROID_PARANOID_NETWORK` FRA
    (blokerede ikke-root-sockets; fixet på boksen med inet-gruppe 3003) + bcmdhd
    (wifi mangler); (b) bindapi-patchen er bind-mount og genkøres efter reboot;
    (c) chrony/NTP blev oprindeligt afvist ("No suitable source") — **løst 16.
    nov 2026** med primær GID 3003/inet og numeriske kilder; HTTP-ur-sync er kun
    fallback; (d) cs_blur-WR-shaderstøj i Firefox-loggen (blokerer ikke
    WebGL); (e) spil-blokaden: **BESLUTTET (26. aug): gralloc-lock-sporet
    forfølges** (præsentation i GPU-processen); Spor B/accept fravalgt. Detaljer:
    `docs/log/2026-08-26-ddk15-baseline-flashtest.md`.
- [x] **Subway Surfers: 3D-scenen renderer cyan — LØST 8. sep 2026 (vnext12):**
  spillet er SPILBART (dreng, tog, bygninger; input virker). Rodårsag:
  (1) driverens depth-clear-værdi er ikke 1 selv efter glClearDepthf(1) fra
  spillet (1.5-quirk) → verdens-draws fejler LEQUAL mod ≈0-depth → proxy
  rydder depth ÉN gang pr. frame med EKSPLICIT rgl_glClearDepthf(1) før clear
  (env CYAN_DEPTHCLEAR=1); (2) UI-draws med depthtest=0+depthmask=1 skriver
  depth (depthmask-lap); (3) præsentationssymptom (spilområde forsvinder ved
  play) løst med alpha-shim/preload (alpha:true+premultipliedAlpha:true).
  Rest: blå glitches + lav fps (instrumentering/software-layers). Opskrift:
  `docs/log/2026-09-08-cyan-scene.md` (21:40-22:00).
  Historik + målinger: `docs/log/2026-09-08-cyan-scene.md`,
  `docs/log/2026-08-27-cyan-scene-handover.md` (virkende konfiguration).
- [x] **Lav fps: 17. sep-konklusionen var "driveren, ikke proxyen" — RETTET
  20. sep 2026 (areal-testen).**
  Konklusionen holdt ikke.
  Loftet er **arealbestemt præsentation**: en kontrolside der gentegner hele
  vinduet hver frame giver 2,4 skærm-opdateringer/s ved 1920x1054 og 10,3/s i
  et 1000x600-vindue (4,4x for 3,4x areal, ~0,2 µs/pixel). Spillets 2,4-2,6 fps
  ved 1080p ER altså præsentationsloftet, ikke driveren. Målefælderne der
  skjulte det: `fb_fps` med 200 ms poll kan ikke måle over ~2-5/s,
  `x_focus` blev aldrig kørt (0700-`/root` + `runuser -u kristian`), og et
  maksimeret vindue kan ikke skaleres med `XMoveResizeWindow` (brug
  `xulstore.json`). Se `docs/faeller.md` fælde 49-51 og
  `docs/log/2026-09-20-cyan-fps.md`.
  **KØRT 25. sep 2026 (brugerens valg: spillet i mindre vindue): areal-modellen
  holder for kontrolsiden, men ikke for spillet.** Kontrolsiden i et
  1280x720-vindue gav 6,0/s (som forudsagt) — spillet gav **1,8-1,9/s** i
  samme vindue (2 kørsler) og **4,2-4,8/s** i et 640x360-vindue. Spillets
  canvas (læst af proxyens log) var 836x470 i 720p-vinduet og 640x360 i
  640x360-vinduet, så hverken vindues- eller canvas-arealet forklarer
  rækkefølgen. Under 1080p-kørslen crashede Firefox' indholdsproces
  (`Bad mode in Synchronous Abort`, `PC=0x2`, ingen PVR-MMU-fault).
  Se `docs/log/2026-09-25-cyan-fps.md`.
  **Vigtigt (25. sep):** "720p gjort rigtigt" forventes IKKE at hjælpe — et
  maksimeret 720p-vindue ser ud til at give præcis den canvas-konfiguration
  (836x470) der måler 1,8-1,9/s i dag.

- [ ] **FPS-loftet er inde i Firefox' kompositor (målt 25. sep 2026).**
  `memcpy` til `/dev/fb0` = **3,1 ms** for et helt 1080p-frame (1.285 MB/s);
  X'ens egen `XPutImage`-vej = **11,4 ms/frame** ved 1920x1054 (87,8 fps);
  CPU ramper 312 -> 1200/1296 MHz under last; Firefox' vindue er depth 16
  (matcher roden) og der kører ingen compositing manager. Alligevel leverer
  Firefox kun **2,4/s** og logger `Over max pending transaction limit when
  trying to paint, skipping` — altså backpressure fra browserens kompositor.
  Firefox kører den ældste vej: `gfx.webrender.enabled=false`,
  `gfx.webrender.force-disabled=true`, `layers.acceleration.disabled=true`.
  **S1 er KØRT 25. sep 2026 sen aften — NEGATIVT RESULTAT:** de tre nye
  kompositor-veje blev målt på både kontrolside og spil ved 1080p (se
  `docs/log/2026-09-25-cyan-fps.md`, afsnittet om S1-sessionen). Kort:
  V1 baseline 2,6/s (kontrolside) og 0,8-1,0 fps (spil);
  V2 SWGL 2,2/s og 0,8-0,9 fps (ingen gevinst, første 10-15/10s var
  scenevariation); V4 (uden GPU-proces) 2,0/s og 0,6-0,9 fps;
  **V3 (WebRender på GPU) og V5 (samme uden GPU-proces) FEJLER** — GPU-processen
  (hhv. hovedprocessen) dør med `DeviceReset DRIVER_ERROR ::WR_POST_UPDATE` /
  `WaitFlushedEvent … is delayed`, giver 0,9-1,0/s og maler ikke chrome (sort
  skærm med et farvet felt). Alle software-veje ligger inden for støj omkring
  baselinen, så **kompositor-vejen er ikke vejen frem**; WebRender på GPU er en
  blindgyde på DDK 1.5 + hybris (fælde 55).
  **Næste (ikke aftalt):** S2 profilér kompositoren (Gecko-profiler;
  `MOZ_LOG=Compositor/LayerManager/WebRender` er tavse i denne build, fælde 53)
  og S3 canvas-nedskalering via BiDi-preload — S3 er den eneste vej der hidtil
  er målt til at give ~2x uden at røre driver eller display. Fuld analyse med
  spor S1-S6 og 4.4-kernens revurdering:
  `docs/grafik/fps-analysen-2026-09-25.md`.
  **Strøm-cyklus + ren baseline (25. sep ~22:26, aftalt med brugeren):** boksen
  blev lukket pænt ned og strøm-cyklet. Bring-up gik rent (nyt script
  `devuan/gpu/eglplatform_x11/bringup_after_power.sh`; `GL_VERSION = OpenGL ES
  3.1 build 1.5@3830101`, bindapi-lap aktiv, værktøjer md5 = repoet, X nu på
  **tty7**). Ren baseline: kontrolside **2,3/s** (rAF 20-22/10s), spil
  **0,5/s på skærmen / rAF 7-9/10s (~0,85 fps)**, canvas 1031x580. Dvs.
  spillets fald fra 2,4-2,6 fps (19.-20. sep) **overlever en fuld strøm-cyklus**
  — det er ikke driver-/SoC-tilstand efter V3/V5. Kontrolsiden er uændret
  (2,3 vs 2,4/s), så merprisen sidder i WebGL-canvas'ets vej til kompositoren
  (`RemoteTexture ready timeout`), ikke i spillets JS (rafwork ~8 ms/frame).
  **Opdateret 25. sep ~23:05 (efter test med brugeren):**
  (a) **Netværksfejl fundet og rettet** — boksen fik efter genstarten både
  `192.168.1.50` (myinit-fallback) og `192.168.0.171` (DHCP) og havde
  default-ruten på det **forkerte** net (`via 192.168.1.254`), så DNS og
  internet var dødt; spillet svarede "Game failed to load due to network
  problems", og uret blev stående på 2013. Rettet i drift og i `myinit.sh`
  (fallback-ruten har nu `metric 100`; rettet fil lagt på boksen med backup).
  Se `docs/faeller.md` fælde 57. (b) **Netværket var IKKE fps-årsagen:** ny
  kørsel med fungerende net gav samme 0,8/s og rAF 8-9/10s. (c) **Play er
  heller ikke forskellen:** brugeren trykkede play midt i en kørsel — rAF var
  fladt 8-10/10s før og efter (~0,95 fps i gameplay). (d) **GPU/readback er
  uændret** (`readback_probe`: 33,5 ms @836x470, 171,7 ms @1080p = som 17./19.
  sep). Tilbage som hovedmistanke: **canvas→kompositor-overdragelsen**, bl.a.
  fordi spillets canvas i dag er 1031x580 (0,60 Mpx) mod 836x470 (0,39 Mpx) i
  8. sep-referencen i samme maksimerede vindue. Derfor: **S3 (tving canvas
  mindre via preload) og S2 (profilering) er de næste skridt.**
  **S2 kørt 25. sep 23:33-23:41 (profileren virker nu):** Gecko-profileren
  kørte med spillet i ~150 s (66 MB profil, `/root/prof_S2_20260925.json` på
  boksen, hentet til `/tmp/prof_S2_20260925.json` på laptoppen). **Resultat:
  alle Firefox-tråde venter** — indholdsprocessens `GeckoMain` 86,7 % i
  `PollWrapper`, parent-`GeckoMain` 64,7 % i `PollWrapper`, `Compositor` 98,2 %
  i `ThreadEventQueue::GetEvent::Wait`, `CanvasRenderer` 68,9 % samme vent.
  Kun ~145 ms main-tråds-CPU pr. frame, derefter ~950 ms i `poll()`.
  ⇒ **Loftet er frame-planlægningen (~1 Hz), ikke CPU- eller GL-arbejde.**
  Hypotesen er refresh-driver-throttling / transaction-confirmation (samme
  `Over max pending transaction limit … skipping` som før). WebGL-arbejdet
  kører i parent-processen. Nye værktøjer: `prof_top.py` (læser profilen) og
  `bidi_cyan.py close` (pæn lukning — SIGTERM springer profil-dumpet over).
  Fælder: 58-59. Næste: hvorfor kører refresh-driveren ~1 Hz? Og overvej en
  `-dbgsym`-libxul (Debian stripper libxul, så frames vises som
  `libxul.so+0x…`).
  `CYAN_LIGHT=1` (al måle-instrumentering fra) måler identisk med den tunge
  udgave (1,5 fps, ~380-400 GL-draws/s), og et mindre vindue (1010x610)
  ændrede intet — **den måling er ugyldig, vinduet blev aldrig mindre (fælde
  51)**. Målt med nye prober: draw-kald koster **0,098 ms**
  (`glDrawElementsInstanced`, primcount=1) / 0,140 ms (`glDrawElements`), og
  spillet laver ~2.000-2.700 kald pr. frame → 250-370 ms pr. frame alene på
  kald; dertil software-compositing (1080p-readback = 173 ms, 836x470 = 34 ms).
  `eglSwapBuffers` kaldes aldrig → fps måles via rAF/`fb_fps`.
  "Spilområdet forsvinder" = browseren får ikke afleveret frames (to
  byte-identiske skærmdumps med musemarkøren kørende).
  Detaljer + værktøjer: `docs/log/2026-09-17-cyan-fps.md`,
  `docs/faeller.md` fælde 44-45. **Næste (ikke aftalt):** blå glitches,
  selvstart af alpha-shim + depth-clear, evt. fullscreen-/720p-test.
- [x] **Gralloc-lock-EINVAL LØST (26. aug):** /dev/sw_sync 0600 root:root →
  EACCES i lock'ens sync-fence-sti; chmod 666 (myinit-retry). x11ws usage
  0x80→0x3. Poki-load-crash LØST: glesv2-proxyen brød WebGL1/ES1 → behold
  original libGLESv2.
- [ ] **Sorte Firefox-chrome (26. aug aften, løst med software-layers):** med
  `layers.acceleration.disabled=true` vises chrome + side normalt (bekræftet).
- **25. nov 2026: Første flash af næste boks stoppede ved g-logo (historisk;
  afsluttet 16. dec).** Boksen
  nåede ikke netværk/dropbear. Imaget var bygget med `DTB_PATCH=policy`
  (`disp-policy=0`). Varianten er nu dokumenteret som ikke sikker på hardware.
  Rollback med `DTB_PATCH=none` booter til skrivebordet på `192.168.0.189`.
  En PolicyKit-fejl skyldtes forkert gruppe på D-Bus' launch-helper; den er
  rettet i drift, i `09` og i provisioning. Tid/NTP, MAC, disk, swap og
  brugergrupper er verificeret. Offline provisioning via laptop-cache er
  gennemført på `192.168.0.189`, og spilstart nåede GPU bring-up. Det
  afslørede, at base-imaget har vendor-kernel #168, mens 1.5-GPU-modulet
  kræver clone3-kernen. Clone3-kernen er nu flashet. WebGL-fejlen skyldes
  ikke kun `glxtest`: selv kildens verificerede glxtest og IMGegl-minor2-patch
  giver `WEBGL_EXHAUSTED_DRIVERS`. Næste skridt var at sammenligne den fulde
  GPU-runtime. Forskellen er fundet: kildens `system.img` er 262 MB mod
  `vendor_root`-imaget på 198 MB. Kilde-imaget og Hybris-bibliotekerne er nu
  cachet og hash-verificeret; næste skridt var at installere dem på den nye
  boks, hvilket blev gennemført 16. dec. Detaljer:
  `docs/log/2026-11-25-flash-naeste-boks.md`.
- **25. nov 2026: WiFi på den kendte boks fejlede intermittent ved boot
  (historisk; løst 26. nov).**
  `bcmdhd` tænder AP6354, men SDIO `CMD52` på `mmc2` timer ud, hvorefter
  driveren opgiver uden retry. Samme kernel har tidligere bootet med
  `Register interface [wlan0]` og `Firmware up`. Kold start 26. nov gav
  fortsat timeout. Driveren er bygget med `POWERUP_MAX_RETRY=0` og kun
  2000 ms ventetid. En retry-kernel løste problemet 26. nov. Det var separat
  fra GPU-provisioneringen.
- [x] **26. nov 2026: WiFi-retry-kernel på den gode boks.**
  Brugeren har tidligere løst lignende problemer ved at gå fra 5 V/2 A til
  5 V/2,4 A, men vurderer ikke længere, at den nuværende 2,4 A-forsyning er
  årsagen. WiFi-retry-kernen er flashet via `DI -b` og virker over to kolde
  starter: `wlan0` fik `192.168.0.188`, og Subway Surfers nåede
  `FAST-PLAY KLAR: 960x540` fra skrivebordsikonet. Den gode boks er dermed
  klar som kilde. Detaljer:
  `docs/log/2026-11-26-god-boks-wifi.md`.
- [x] **26. nov 2026: Død eth0-defaultrute efter kabeludtræk — verificeret
  16. dec 2026.** Efter
  Ethernet blev flyttet, stod `eth0` som `DOWN/NO-CARRIER` med gammel IP og
  metric-0-defaultrute, så WiFi-ruten med metric 600 ikke blev brugt.
  Rutesletning svarede `No such process`, så ruten var allerede væk. Ved den
  næste fælles test var den døde `eth0`-adresse væk; efter WiFi blev afbrudt
  og genopkoblet, virkede `ping gnu.org`, og begge bokse var synlige.
  `myinit` har fået en link-watchdog, og `09` tilføjer
  `127.0.1.1 geekbox` til `/etc/hosts`.
- [x] **16. dec 2026: Ny boks flashet, provisioneret og stabil.**
  Den nye boks på `192.168.0.189` kører nu `wifi-retry-edidfix`-kernen
  (`3.10.0 #1 SMP PREEMPT Wed Dec 16 23:34:56 CET 2026`). EDID-læsningen
  fejler fortsat tre gange ved boot, men kernelrettelsen aktiverer
  genforsøg og HDMI-fallback: `EDID error, assume sink as HDMI` →
  `sucess output HDMI` i stedet for DVI. Skærmen er stabil uden vibrationer.
  WebGL (`GETCONTEXT ... result=OK`), `FAST-PLAY KLAR: 960x540`, lyd
  (`alsa_output.dmixer`), NTP `Normal`, stabil MAC og Ethernet er verificeret.
  Manglende udev-regler, `tty`-gruppe og en forældet IMGegl-bind-mount blev
  også rettet. Brugeren har bekræftet accepttesten: spillet er synligt og
  spilbart, lyden virker, og input reagerer som forventet. Detaljer:
  `docs/log/2026-12-16-flash-ny-boks.md`.
- **God start i en ny session (flash og accepttest af nyt base-image,
  17. dec 2026) — NUVÆRENDE:**
  *"Læs `OVERBLIK.md` (det aktuelle statusafsnit),
  `docs/log/2026-12-17-base-image-kernel.md` (HELE notatet),
  `docs/log/2026-12-16-flash-ny-boks.md` (HELE notatet),
  `docs/boksen/flash.md` §11, `docs/faeller.md` fælde 72 og 75-80 samt
  `devuan/gpu/kernelbuild/README.md`. Branch er `firefox-fps-tuning`;
  dokumentationsrevisionen er committet som `3dc51f3`. Base-image-flowet er
  committet som `cbac54c`, og det byggede image er registreret i `7d0674c`.

  STATUS 17. dec 2026 ~00:31: Den nuværende nye boks på `192.168.0.189` er
  provisioneret og accepteret med `wifi-retry-edidfix`-kernen: stabil skærm,
  WebGL, `FAST-PLAY KLAR: 960x540`, lyd, input, NTP `Normal`, stabil MAC og
  Ethernet. Den gode boks på `192.168.0.188` er urørt. Det færdige
  `devuan/update_devuan.img` indeholder Devuan, udev-regler og
  `wifi-retry-edidfix` via `repack_rkfw.py`; størrelse 1.522.158.040 byte,
  SHA-256 `f5a01e26...`, RKAF `crc32_rk=20ff86f5`, MD5-trailer `55009357...`.

  NÆSTE: Få brugeren til at vælge hvilken boks der skal flashes igen, tilslutte
  USB i OTG-porten og sætte den i loader-tilstand. Flash det allerede byggede
  image direkte fra repo-roden:

  ```bash
  sudo Linux_Upgrade_Tool_v1.23/Linux_Upgrade_Tool_v1.23/upgrade_tool \
    uf devuan/update_devuan.img
  ```

  Start boksen, find dens IP med `bash devuan/find_box.sh`, og kontrollér ved
  første boot at `myinit.sh` selv har udvidet rodfilsystemet og oprettet 2 GB
  swap, at EDID fejler tre gange og derefter vælger `sucess output HDMI`, og at
  skærmen er stabil. Provisionér derefter GPU-/spilruntime:

  ```bash
  bash devuan/gpu/provision_game_box.sh <ny-ip> <kendt-god-ip>
  ```

  Hvis begge bokse ikke kan være på nettet samtidig, brug den lokale
  `devuan/gpu/source-cache` og `devuan/gpu/game-kit/game-runtime.tar.gz`, og
  kør provisioning uden kilde-IP; eksportér om nødvendigt kittet først med
  `export_game_kit.sh`. Genstart og kør accepttesten: tid/NTP, stabil MAC,
  Ethernet/WiFi, `/system` monteret, GPU-modul, WebGL `result=OK`, synligt og
  spillbart spil ved `FAST-PLAY KLAR: 960x540`, lyd og input. Opdatér samme
  time `TODO.md`, `OVERBLIK.md` og et nyt dagsdateret notat i `docs/log/`.

  FÆLDER: Reflash af `192.168.0.189` rydder dens rootfs og kræver ny
  provisioning. Brug aldrig den absolutte sti som `09` printer; hold
  billedstien under 100 tegn (`upgrade_tool` v1.23 har en 100-byte stibuffer).
  `myinit` klarer resize og swap; `emmc_first_boot.sh` er kun fallback til
  ældre images. Sæt `XDG_RUNTIME_DIR=/run/user/1000` ved manuelle
  `pactl`-kald. Kernelbyg kræver GCC 12 (ikke GCC 9), byggetræ på
  workspace-disken og `JOBS=$(nproc)`; host-`cc` bruges til `crc32_rk_host.c`.
  Kendte untracked filer (`devuan/gpu/source-cache/`, `.claude/`,
  `AGENTS-GOOGLE.md`, `dmesg-mmc/`, `fb0.png`, `fb0.raw.gz`) må ikke tilføjes
  ukritisk. Fortsæt ikke med Subway-specifik FPS-tuning, før det nye base-image
  er accepteret på hardware; Chromium-sporet er parkeret."*
- **God start i en ny session (base-image med rettet kernel, 17. dec 2026)
  — TIDLIGERE:**
  *"Læs `docs/log/2026-12-17-base-image-kernel.md` (HELE notatet),
  `docs/log/2026-12-16-flash-ny-boks.md`, `docs/boksen/flash.md` §11 og
  `devuan/gpu/kernelbuild/README.md`. Branch er `firefox-fps-tuning`.

  STATUS 17. dec 2026 ~00:14: Tidligere arbejde er committet som `4d9aeeb`, og
  base-image-flowet som `cbac54c`. `09_make_emmc_img.sh` indbygger den rettede
  `wifi-retry-edidfix`-kernel via `repack_rkfw.py`, og alle offsets,
  entrystørrelser, blokantal, RKAF `crc32_rk` og MD5 opdateres. Repakkeren er
  testet byte-identisk uden erstatninger og med et fuldt 1,5 GB testimage med
  ny kernel.

  Det endelige `devuan/update_devuan.img` er bygget og uafhængigt verificeret:
  1.522.158.040 byte, SHA-256 `f5a01e26...`, RKAF `crc32_rk=20ff86f5`,
  MD5-trailer `55009357...`; boot-entryen er 30.605.312 byte, og alle
  DTB-/entry-kontroller bestod.

  NÆSTE: sæt den ønskede boks i loader-tilstand og flash
  `devuan/update_devuan.img` med `upgrade_tool uf` (relativ billedsti).
  Start bagefter boksen, find IP og provisionér den; kør accepttesten.
  Bemærk at reflash af den fungerende boks på `192.168.0.189` rydder dens
  rootfs og kræver ny provisioning. FÆLDER: `upgrade_tool` v1.23 har en fast
  100-byte stibuffer — brug relativ billedsti; host-GCC (`cc`) kræves til
  `crc32_rk`-hjælperen."*
- **God start i en ny session (ny boks stabil og base-image, 16. dec 2026)
  — TIDLIGERE:**
  *"Læs `docs/log/2026-12-16-flash-ny-boks.md` (HELE notatet), `README.md`
  afsnittet om `upgrade_tool` v1.23, `docs/boksen/flash.md` §11 og
  `devuan/gpu/kernelbuild/README.md`. Branch er `firefox-fps-tuning`;
  læs `git status`/`git diff` og overskriv intet; kendte untracked filer som
  `devuan/gpu/source-cache/` må ikke tilføjes ukritisk.

  STATUS 16. dec 2026 ~23:51: Den nye boks kører den nye kerne med
  WiFi-retry + clone3/compat + EDID-fallback og er stabil uden flimmer.
  EDID fejler fortsat ved boot, men driveren vælger korrekt HDMI-fallback.
  WebGL, fast-play, synligt spil, lyd og input er verificeret og accepteret.
  Den gode boks er urørt.

  NÆSTE: integrér `wifi-retry-edidfix`-kernen i base-image-flowet
  (`09_make_emmc_img.sh`/`testflash.sh`), så en ny `UF` ikke efterlader
  vendor-kernel #168 eller den ældre clone3-kernel. Byg derefter nyt
  base-image og gentag flash/accepttest. FÆLDER: `upgrade_tool` v1.23 har
  en fast 100-byte stibuffer — brug relativ billedsti; GCC 12 på Trixie;
  kernelbyggetræet skal ligge på workspace-disken, ikke `/tmp`-tmpfs."*
- **God start i en ny session (fuld GPU-runtime og WiFi-robusthed, 26. nov
  2026) — TIDLIGERE:**
  *"Læs `docs/log/2026-11-26-god-boks-wifi.md` (HELE notatet),
  `docs/log/2026-11-25-flash-naeste-boks.md` (HELE notatet),
  `docs/faeller.md` fælde 71-74 og
  `devuan/gpu/kernelbuild/README.md` om `wifi-retry`. Branch er
  `firefox-fps-tuning`. Arbejdstræet er **uncommitted** med mange ændringer;
  læs `git diff` og nulstil eller overskriv intet.

  STATUS 26. nov 2026 ~03:10: Den gode/ældste boks kører den nye WiFi-retry
  kernel (`3.10.0 #1 ... Wed Nov 25 23:50:15 UTC 2026`) og har været gennem
  to kolde starter med `Register interface [wlan0]` og `Firmware up`.
  Subway Surfers startede fra skrivebordsikonet og nåede `FAST-PLAY KLAR:
  960x540`. Efter Ethernet blev flyttet til den nye boks, blev den gamle
  `eth0`-lease og metric-0-defaultrute hængende på den nu carrierløse
  `eth0`; DNS svigtede. En manuel rutesletning gav `No such process`, så
  ruten var allerede væk, men internet/rute/DNS blev ikke endeligt
  verificeret før sessionsstop. `myinit.sh` har fået en eth0-link-watchdog,
  og `09` tilføjer `127.0.1.1 geekbox` til `/etc/hosts`; disse rettelser er
  endnu ikke testet på hardware.

  Den nye boks er `192.168.0.189` over Ethernet. Den booter til desktop,
  `/system` monteres, clone3-kernen er flashet, GPU-modulet kan loades,
  `kristian` er i `inet`, og `glxtest`/IMGegl er patchet. Men WebGL gav
  stadig `FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS`, fordi boksen fik
  `vendor_root`s 198 MB `system.img`. Kildens fulde 262 MB runtime er nu
  cachet lokalt:
  `devuan/gpu/source-cache/system.img` (SHA-256 `d113fa00...`),
  `system.img.gz` (`5a062ae6...`),
  `gpu-libs.tar.gz` (`314218e6...`),
  kildens patchede `glxtest` (`a998ccd5...`) og de tre ARM-binærer.
  `gpu_setup.sh` foretrækker nu denne cache og SHA-256-verificerer store
  filer.

  FØRSTE OPGAVE: verificér den gode boks' aktuelle netværk med `ip route`,
  `ip -4 addr show eth0`, `cat /etc/resolv.conf`, `ping -c1 1.1.1.1` og
  `ping -c1 gnu.org`. Hvis `192.168.0.152` stadig står på `eth0`, fjern
  adressen med `sudo -h 127.0.0.1 ip addr flush dev eth0`. `-h
  127.0.0.1` er nødvendig, når hostname-DNS er brudt.

  NÆSTE HOVEDOPGAVE: kør
  `bash devuan/gpu/provision_game_box.sh 192.168.0.189` **uden kilde-IP**;
  laptoppen bruger den eksisterende cache. Scriptet unmount'er `/system`,
  overfører/udpakker/verificerer 262 MB-imaget og installerer kildens
  GPU-biblioteker. Strømcykl derefter boksen. Verificér:
  `findmnt /system`, SHA-256 af boksens
  `/usr/local/share/libhybris/system.img`, GPU-modul, `glxtest`-patch,
  hash af `eglplatform_x11.so`, og start spillet via skrivebordsikonet.
  ACCEPTTEST: `GETCONTEXT ... type=webgl result=OK`,
  `FAST-PLAY KLAR: 960x540`, synligt spil, lyd og input. Hvis WebGL stadig
  fejler, sammenlign resterende runtime-filer mod kilden; FPS-tuning er
  fortsat ikke næste skridt.

  Når den nye boks virker: integrér clone3-/WiFi-retry-kernen i
  base-image-flowet, så et nyt `UF` ikke efterlader vendor-kernel #168.
  Genkør `sudo devuan/extra_packages.sh` (x11-utils er tilføjet), byg `09`
  og gentag flash/accepttest. `DTB_PATCH=none` er nu standard. FÆLDER:
  direkte 262 MB `scp` kan give korrupt data med samme størrelse — brug
  gzip + hash; `system.img` må ikke overskrives mens `/system` er monteret;
  D-Bus-helper skal være `4754 root:messagebus`; `kristian` skal have inet;
  brug ikke `pkill -f firefox`; source-cache er 366 MB uversioneret data og
  må ikke `git add`-es ukritisk."*
- **God start i en ny session (flash og spillbar boks 2, 18. nov 2026
  ~21:24) — TIDLIGERE:**
  *"Læs `docs/log/2026-11-18-dokumentationsrevision.md` først, derefter
  `docs/log/2026-11-16-boot-stability.md` (hele notatet), den nyeste
  del af `docs/log/2026-11-16-launcher.md` og
  `docs/boksen/flash.md` §11. Branch er `firefox-fps-tuning`; de nyeste
  tekniske commits er `f5c70ed` (chrony/NTP) og `1edee7a`
  (boot/tid/spilruntime), efterfulgt af dokumentationsrevisionen.
  STATUS 18. nov 2026 ~21:24: Boksen har kørt stabilt efter strømcyklus.
  Tiden var korrekt ved skrivebordet, Subway Surfers startede via
  skrivebordsikonet, og chrony er fortsat synkroniseret med
  `Reference ID 91.229.203.9`, `Leap status: Normal` og cirka 50 us offset.
  Stabil eth0-MAC er `02:fe:f1:8b:9f:77`, Ethernet er `192.168.0.152`, og
  WiFi/DHCP er også verificeret. NTP virker fordi `_chrony` har primær GID
  3003/inet; supplerende grupper ryddes ved privilege-drop. Numeriske kilder
  ligger i `/etc/chrony/sources.d/geekbox-fixed.sources`.
  FØRSTE OPGAVE: byg base-imaget med
  `sudo devuan/09_make_emmc_img.sh`. Agent-sessionen kan mangle sudo-adgang,
  så brugeren kan blive bedt om at køre kommandoen. Sæt derefter den anden
  boks i fysisk loader-tilstand og flash med `sudo devuan/testflash.sh`.
  Efter første boot: find IP med `bash devuan/find_box.sh`, og gør boksen
  spilklar med
  `bash devuan/gpu/provision_game_box.sh <ny-ip> 192.168.0.152`.
  ACCEPTTEST: korrekt tid før skrivebordet, NTP Normal, stabil MAC,
  Ethernet/WiFi, `Subway Surfers` starter med lyd og input, og en fejlet
  launcher bliver stående med logsti. FÆLDER: chronyd rydder supplerende
  grupper; DNS kan mangle tidligt i boot; `system.img` er ikke i base-imaget;
  `sudo` kan kræve adgangskode; `wlan0` kommer først efter firmware-load."*

- **God start i en ny session (generalisering af Subway-POC, 12. nov 2026
  ~22:15) — TIDLIGERE HOVEDSPOR, stadig milepæl:**
  *"Læs `docs/log/2026-11-12-stability.md` (hele notatet),
  `docs/log/2026-11-11-stability.md`, `docs/grafik/fps-analysen-2026-09-25.md`
  §0 og `docs/faeller.md` fælde 41-68. Branch er `firefox-fps-tuning`.
  Seneste tekniske commit er `ad6411e` (`perf: skalér spilcanvas automatisk
  til 0,75`).
  STATUS 12. nov 2026 ~22:15: Subway Surfers-POC'en er afsluttet. Spillet er
  stabilt, spillbart og kan startes lokalt fra skrivebordsikonet efter
  genstart. Fast-play bruger 960x540 og automatisk canvas 0,75 efter 20
  sekunders stabilt game-canvas. Målt produktion: cirka 8,0
  skærmopdateringer/s og 69-79 rAF/10 s. Fuld canvas giver cirka 5,9/s.
  Canvas 0,5 er forkastet som tydeligt pixeleret. 640x360 som ydre vindue
  giver kun 5,2/s og kræver scroll.
  Den største nyere gevinst kom fra fælles EGL/X11-arbejde: fence-fd-lækagen
  er lukket, og NEON plus fire konverteringstråde reducerede RGB565-
  præsentationen fra cirka 261 til 29 ms. Cirka 56 % af den målte
  fps-fremgang er generel præsentation; cirka 44 % kommer fra
  webspil-specifik canvas-nedskalering.
  NÆSTE, AFTALT: Generalisér POC'en i tre lag: (1) fælles GPU/X11-platform,
  (2) Firefox/WebGL-runner, (3) versionsstyret spilprofil. Platformen må ikke
  indeholde hårde Subway/Poki-navne eller selectors.
  FØRSTE OPGAVE: Definér en spilprofil med mindst URL, canvas-host/selector,
  game-frame-selector, cookie-overlay-selector, canvasfaktor,
  canvas-settle-tid og depth-clear. Opret en tilsvarende Subway-profil, så
  nuværende adfærd og 8 opdateringer/s bevares. Udskil derefter en generisk
  `start-browser-game.sh --profile ...`; `start_game_all.sh` skal kun stå for
  fælles bring-up.
  ACCEPTTESTE, i rækkefølge: (a) Subway kører uændret gennem profilen med
  lyd, input og ét-kliks start; (b) en helt lokal WebGL-testside kan køre
  gennem samme runner uden Poki; (c) et andet WebGL-spil kan startes med kun
  profilændringer; (d) en native 3D-opgave kan bruge GPU-/X11-platformen
  uden browserlaget.
  START PÅ BOKSEN: `RESTART=1 bash /root/play_fast_game.sh`; fuld canvas:
  `CYAN_CANVAS_LIVE_SCALE=1 RESTART=1 bash /root/play_fast_game.sh`.
  Diagnostik med BiDi beholdt:
  `KEEP_BIDI=1 BIDI_SECS=900 CANVAS_SCALE_POLL=/tmp/canvas_scale_now
  RESTART=1 bash /root/play_fast_game.sh`.
  Ikke næste skridt: flere Subway-specifikke mikrooptimeringer, 720p,
  hardware-WebRender, SWGL eller DDK/kernel-opgradering, medmindre
  generaliseringen viser et konkret behov.
  FÆLDER: canvas skal skaleres efter stabil load, ikke i preload før spillet
  er klar; `CYAN_CANVAS_LIVE_SCALE=1` giver fuld canvas; `CYAN_LIGHT=1`
  frøser præsentationen; `pkill -x firefox-esr` efterlader helpers;
  `pkill -f` kan dræbe egen ssh; BiDi = én session; `MOZ_LOG_FILE` skal ligge
  i `/tmp`."*

- [x] **Skrivebordsikonets bring-up hærdet (16. nov 2026):** Ikonet stoppede
  i `ensure_audio.sh`, fordi skrivebordets `da_DK.UTF-8` fik `pactl info` til
  at skrive `Standard sink:`, mens scriptet ledte efter `Default Sink:`.
  Lydkaldene tvinger nu `LANG=C` og `LC_ALL=C`; kontrollen venter desuden på
  en eksisterende server før genstart. Bring-up har en `flock`-lås, og
  terminalen bliver stående med fejl og logsti. Den faktiske launchervej er
  testet med dansk locale til `FAST-PLAY KLAR: 960x540`. Detaljer:
  `docs/log/2026-11-16-launcher.md`.

- [x] **Crashreporter-popup ved Firefox-lukning dæmpet (16. nov 2026):**
  Lukning kan trigge en ægte EGL/X11-teardown-crash efter `destroyBuffers()`.
  Minidumpet er ufuldstændigt, og crashreporteren ender som et fastlåst
  GTK-vindue. Gdb og strace fandt use-after-free i
  `x11ws_DestroyWindow()`: window-objektet var allerede frigivet, og et
  virtual-destructor-kald ramte `0x20202020`. Platformen rydder nu buffere,
  men beholder objektet til procesafslutning. Normal
  `WM_DELETE_WINDOW`-lukning er testet uden exception handler,
  crashreporter-popup eller ny pending minidump.
  `MOZ_CRASHREPORTER_NO_REPORT=1` er beholdt som ekstra værn. Detaljer:
  `docs/log/2026-11-16-launcher.md`.

- **God start i en ny session (stabilitet, 12. nov 2026 ~14:40) —
  HISTORISK, AFLØST 12. nov 2026 ~22:15:**
  *"Læs `docs/log/2026-11-12-stability.md`,
  `docs/log/2026-11-11-stability.md` og `docs/faeller.md` fælde 41-68.
  Branch er `firefox-fps-tuning`. STATUS 12. nov 2026 ~20:35:
  Fence-fd-lækagen er rettet i `eglplatform_x11.cpp`; `queueBuffer()` og
  `cancelBuffer()` lukker nu `fenceFd`. En fem timer lang test kørte uden
  tab-crash og med kun 3-4 sync-fences; brugeren spillede med flere pauser,
  og Firefox kørte fortsat efter næsten seks timer. Ressourcetallene var
  stabile eller faldende. Den tidligere enkeltstående
  `threaded-ml`-segmentation efter cirka fire timer blev ikke reproduceret.
  Logs fra den beståede test er arkiveret i
  `/root/stability_success_20261112/`; den tidligere hændelse ligger i
  `/root/crash_fastplay_20261112_0056/`. Stabilitetssporet er bestået for
  det praktiske spilflow. UI-/viewport-fejlen er løst: spil-iframen får fokus
  efter cookie-overlayet, og mellemrum/piletaster scroller ikke topsiden.
  Bring-up-flowet er implementeret og bestået gennem genstart via
  `/usr/local/bin/subway-surfers` og skrivebordsikonet. NÆSTE:
  FPS-profilering er aktivt. En Gecko-profil udpegede præsentationens
  RGB565-konvertering; NEON, genbrugt buffer og fire konverteringstråde har
  øget skærmraten ved 960x540 fra cirka 3,2 til 5,9 opdateringer/s i
  produktion (6,5 med måling). 640x360 gav kun 5,2/s og krævede scroll, så
  960x540 er fortsat standard. Canvas 0,75 gav 7,5/s; canvas 0,5 blev
  tydeligt pixeleret og gav 6,2-6,6/s. Automatic canvas 0,75 er nu standard
  efter 20 sekunders stabilt canvas og giver 8,0/s samt 69-79 rAF/10 s.
  Sæt `CYAN_CANVAS_LIVE_SCALE=1` for fuld canvas. START PÅ BOKSEN:
  `RESTART=1 bash /root/play_fast_game.sh`. Monitor:
  `nohup /root/stability_monitor.sh 18000 5
  >/tmp/stability_monitor_20261112.out 2>&1 &`. FÆLDER:
  `pkill -x firefox-esr` efterlader helpers (fælde 68); `pkill -f` kan dræbe
  egen ssh; BiDi = én session; `MOZ_LOG_FILE` skal ligge i `/tmp`."*

- **God start i en ny session (stabilitet, 8. nov 2026 ~00:45) —
  HISTORISK, AFLØST 12. nov 2026:**
  *"Læs `docs/log/2026-11-08-stability.md`,
  `docs/log/2026-11-07-firefox-fast-play.md` og `docs/faeller.md` fælde
  41-68. Branch er `firefox-fps-tuning`; `da2ec65` er pushet, og
  stabilitetsarbejdet blev committet som `3836d01` i denne session.
  STATUS 8. nov 2026 ~00:45: stabilitet er det aktive spor. To længere
  spilkørsler er nu crashet efter cirka 20-22 minutter under anden pause;
  den første pause efter cirka 10 minutter crashede ikke. I den seneste
  kørsel forsvandt `Web Content`, mens Firefox-parenten fortsatte. Loggen
  viser IPC-kanalbrud og `CompositorBridgeChild receives IPC close with
  reason=AbnormalShutdown`; der kom ikke et nyt minidump, GPU-fault eller
  OOM-linje. Parenten havde fortsat mange tråde; main-tråden stod i `poll()`.
  Content-processens RSS steg fra cirka 253 MB til 328 MB, mens ledig
  hukommelse faldt fra cirka 279 MB til 134 MB. Der var ingen OOM-linje.
  En WebExtensions-helper fra en tidligere kørsel levede som orphan med
  cirka 63 % CPU. `kill_firefox.sh` er tilføjet og testet; den stopper
  parent, Web Content, WebExtensions, Utility/Socket/RDD og crashhelper.
  Den gamle helper krævede SIGKILL. Alle Firefox-processer er nu stoppet.
  KANDIDATSPOR: stabilitet (aftalt og aktivt), brugervenlighed ved
  bring-up/desktopflow (foreslået), dybere FPS via Firefox/WebRender eller
  DDK/kernel (foreslået) og accept af nuværende 960x540-baseline
  (foreslået). Mønter og bogstaver ses desuden ofte som gullige,
  halvgennemsigtige skyer; dette er et separat, endnu ikke undersøgt
  renderingsspor.
  Kørsel og monitorbevis er arkiveret i
  `/root/crash_fastplay_20261108_0035/`. Stabilitetsmonitoren talte fejlagtigt
  WebExtensions som spil-content; den er rettet til kun at følge `Web
  Content` og logger nu også `VmSize`, `VmRSS`, trådantal og memory-mappings.
  Sessionen sluttede rent: monitor og alle Firefox-processer er stoppet, og
  lydsinken er fortsat `alsa_output.dmixer`.
  NÆSTE: Kør en ny længere test med den rettede monitor og IPC-/hang-logging.
  Prøv `MOZ_LOG=IPC:3 MOZ_LOG_FILE=/tmp/ipc_stability_20261108.log` og verificér
  at der faktisk oprettes `.moz_log`-filer; hvis modulnavnet er tavst, brug
  proces-/mappingdata og en målrettet `dom.ipc.processHangMonitor` A/B-test.
  Undersøg ikke mønt-/bogstavfejlen eller FPS, før stabiliteten er afklaret.
  START PÅ BOKSEN: `RESTART=1 bash /root/play_fast_game.sh`. Ved behov:
  `bash /root/kill_firefox.sh`, `bash /root/ensure_audio.sh`.
  Kør stabilitetsmonitoren med
  `nohup /root/stability_monitor.sh 1800 5 >/tmp/stability_monitor.out 2>&1 &`.
  Bevis og crashlogs fra de to hidtidige kørsler ligger i
  `/root/crash_fastplay_20261107_2305/` og
  `/root/crash_fastplay_20261108_0035/`.
  FÆLDER: `pkill -x firefox-esr` efterlader helperprocesser (fælde 68);
  `pkill -f` kan dræbe egen ssh; BiDi = én session; Openbox' klientramme er
  10x10 større end renderfladen; `MOZ_LOG_FILE` skal ligge i `/tmp`."*

- **God start i en ny session (Firefox/FPS-sporet, 7. nov 2026 ~23:48) —
  HISTORISK, AFLØST 8. nov 2026:**
  *"Læs `docs/log/2026-11-07-firefox-fast-play.md`,
  `docs/log/2026-11-05-firefox-fps.md` (HELE notatet),
  `docs/faeller.md` fælde 41-67 og `OVERBLIK.md`. Branch er
  `firefox-fps-tuning`; de uncommitted ændringer fra 5. nov og
  fast-play-arbejdet skal bevares.
  STATUS 7. nov 2026 ~23:48: `devuan/gpu/eglplatform_x11/
  play_fast_game.sh` er implementeret og teknisk smoke-testet ved 960x540.
  Den patcher `xulstore.json` før start, rydder kun kendte flygtige
  profildata, starter vnext12 `dcc0a68f` + `CYAN_DEPTHCLEAR=1`, indlæser
  spillet via minimal BiDi-preload og efterlader Firefox kørende. Den
  verificerer den faktiske renderflade og en gyldig WebGL-kontekst samt
  gemmer et screenshot. `user.js` er uændret (`md5 0ac16be8…`).
  Første fysiske kørsel fik et kort forsvindende spilområde, som kom tilbage,
  og derefter et Web Content-crash: PID 12726 døde omkring 23:05:22 med
  `SIGSEGV / SEGV_MAPERR` på adresse `0x6` i `libxul.so`
  (`libxul+0x32f45f4`). Der var ingen `CTXLOST`, GPU-fault eller
  DeviceReset. Minidump og logs er arkiveret i
  `/root/crash_fastplay_20261107_2305/`.
  En efterfølgende fem-minutters spiltest crashede ikke, og spilområdet
  forblev synligt. 960x540 er derfor standard. Manglende lyd blev derefter
  fundet som PulseAudio `auto_null`: serveren var autospawnet uden
  `/opt/alsa-da`. `ensure_audio.sh` er tilføjet, og `play_fast_game.sh`
  kalder den før Firefox-start. Testtonen gav `alsa_output.dmixer` i RUNNING
  med aktivt sink-input. Testkørslen er `/tmp/play_fast_game.qcBVid/`.
  Brugeren bekræftede, at lyden er tilbage. Dermed bestod
  fem-minutters stabilitetstesten, 960x540-accepttesten og lydtesten.
  Fast-play- og lydarbejdet er afsluttet. Hvis crashet senere gentages, er
  `/root/crash_fastplay_20261107_2305/` beviset der skal analyseres videre.
  Næste større spor kræver en ny, udtrykkelig beslutning. Start ikke nye
  `layout.frame_rate`-, canvas-, SWGL- eller hardware-WebRender-forsøg uden
  en sådan beslutning.
  START PÅ BOKSEN: `bash /root/play_fast_game.sh` eller
  `WIN="640 360" bash /root/play_fast_game.sh`. Hvis Firefox allerede kører,
  kræver launcheren `RESTART=1`. Logs og screenshot lægges i
  `/tmp/play_fast_game.*`. Lydstakken kontrolleres separat med
  `bash /root/ensure_audio.sh`.
  FÆLDER: `pkill -f` kan dræbe egen ssh; BiDi = én session;
  `input.performActions` kan hænge efter mange handlinger; Openbox' klientramme
  er 10x10 større end renderfladen; verificér den største underliggende
  X-vinduesflade, ikke `Navigator`-rammen; `MOZ_LOG_FILE` skal ligge i
  `/tmp`."*

- **God start i en ny session (Firefox/FPS-sporet, 5. nov 2026 ~02:25) —
  HISTORISK, AFLØST 7. nov 2026:**
  *"Læs `docs/log/2026-11-05-firefox-fps.md` (HELE notatet, især
  "Erfaringer og konklusion"), `docs/grafik/fps-analysen-2026-09-25.md`
  (§0), `docs/faeller.md` fælde 41-66 og `OVERBLIK.md`. Branch er
  `firefox-fps-tuning`; seneste commit er `41f8e6d`, men måleværktøjer og
  dokumentation fra 5. nov er uncommitted i worktree.
  STATUS 5. nov 2026 ~02:25: Firefox-vejen er fortsat den spillbare vej med
  vnext12 `dcc0a68f`, alpha-shim via BiDi-preload og `CYAN_DEPTHCLEAR=1`.
  Boksen er på `192.168.0.135` med fallback `192.168.1.50`. Firefox, BiDi og
  testlyd er stoppet; temperaturen er cirka 77 °C. `user.js` er bit-identisk
  med `md5 0ac16be87cdf95b1250043f4efc00816`, og `xulstore.json` er igen
  maksimeret. Chromium er parkeret.
  MÅLT: Flaskehalsen er `WebRender (Software)`, ikke vsync eller
  content-paint. Vsync er stabil ved 30 Hz; `CONTENT_FULL_PAINT_TIME` er
  cirka 66 ms. `CONTENT_FRAME_TIME` er cirka 1,3 s, fordi Renderer-tråden
  bruger cirka 0,65 s CPU på de store game-frames og kun tillader én pending
  frame. Ved 1080p er resultatet 1,4 skærm-opdateringer/s. Ved 960x540 er
  resultatet 3,2 skærm-opdateringer/s og 37-44 rAF/10 s. Ved 640x360 er
  resultatet 5,0 skærm-opdateringer/s og cirka 4,0 rAF/s; brugeren bekræftede
  en tydelig forbedring. SWGL med `gfx.webrender.software.opengl=true` var
  dårligere (2,2/s og 31-32 rAF/10 s) og er rullet tilbage. Hardware-WebRender
  er stadig et negativt, risikabelt spor.
  NÆSTE: Lav en dedikeret fast-play launcher, foreløbig
  `devuan/gpu/eglplatform_x11/play_fast_game.sh`, med **960x540** som
  standard og valgfri `WIN="640 360"`. Launcheren skal patche
  `xulstore.json` før Firefox-start, starte den kendte Firefox-opsætning,
  vente på port 9222, indlæse spillet via BiDi-preload og efterlade Firefox
  kørende. Den må ikke være et måle-script og må ikke ændre `user.js`.
  Verificér faktisk `xwininfo`-geometri og at spillet er synligt. Bed derefter
  brugeren fysisk spille; dette er den nødvendige accepttest. Hvis 960x540
  accepteres, gøres den til standard. Tilbyd 640x360 til maksimal hastighed.
  1280x720 undersøges kun, hvis brugeren synes, at 960x540 er for lille.
  IKKE NÆSTE: nye `layout.frame_rate`-prefs, canvas-skalering, SWGL/OpenGL
  eller hardware-WebRender uden en ny, udtrykkelig beslutning.
  START/MÅL:
  `bash devuan/gpu/eglplatform_x11/cyan_ab_run.sh <tag> 115 "" ""` med
  `WIN="960 540" FBSEC=30 SETTLE=50 POLL=20 PLAY_AT="70,85,100"` er den
  automatiserede referencemåling. Mål både `FPS tr=` og
  `/root/fb_fps /dev/fb0 30 20`.
  PROFIL: brug `MOZ_PROFILER_STARTUP=1 MOZ_PROFILER_STARTUP_INTERVAL=5` og
  `kill -USR2 <Firefox-parent>`. Profilen skrives til
  `/home/kristian/Downloads/profile_0_<pid>.json`; brug ikke shutdown-dump.
  LUK: ved testkørsel send SIGTERM til BiDi-klienten og lad
  `cyan_ab_run.sh` rydde op. Ved fast-play skal Firefox blive kørende.
  FÆLDER: `pkill -f` kan dræbe egen ssh; BiDi = én session;
  `input.performActions` kan hænge efter mange handlinger; X kan skifte VT
  ved `service nodm restart`; vinduesstørrelse skal sættes før start;
  `MOZ_LOG_FILE` skal ligge i `/tmp`."*

- **God start i en ny session (Firefox/FPS-sporet, 4. nov 2026) — HISTORISK,
  AFLØST 5. nov 2026:**
  *"Læs `docs/log/2026-11-04-firefox-fps.md` (HELE notatet),
  `docs/log/2026-11-04-chromium-fps.md` (HELE notatet; Chromium er parkeret),
  `docs/grafik/fps-analysen-2026-09-25.md` (§0, §5, §8 og §9),
  `docs/faeller.md` fælde 41-59 og `OVERBLIK.md`. Branch er
  `firefox-fps-tuning`, oprettet fra `trunk`; `chromium-fps` blev merget ind
  4. nov 2026.
  STATUS 4. nov 2026 ~23:04: **Firefox-vejen er aktiv og spillet er
  brugerbekræftet spilbart.** Proxy vnext12 `dcc0a68f` + alpha-shim via
  BiDi-preload + `CYAN_DEPTHCLEAR=1`; dreng, tog, skinner og Halloween-scene
  renderes, og lyd/input virker. Boksen var på `192.168.0.135` og har også
  fallback `192.168.1.50`; uret blev sat. En kort `fb_fps`-måling i en
  allerede kørende/pauset session gav 0,6 skærm-opdateringer/s og er ikke en
  ren baseline. Temperaturen var 107 °C under gameplay og 89 °C efter
  målingen; overvåg den mod kernens 120 °C-trip. Testkørslen er lukket ved
  sessionsslut (SIGTERM efter BiDi "Maximum number of active sessions");
  næste session starter uden Firefox/BiDi/Chromium, og temperaturen var
  79 °C efter lukning.
  Chromium-sporet er parkeret: lyd/logik kan køre, men 3D mangler, native
  depth-clear giver GPU-wedge, og separate Maglev-/JITless-crashes består.
  NÆSTE, i denne rækkefølge: (1) mål ren baseline i samme session med
  `/root/fb_fps /dev/fb0 40 20` og spillets rAF; (2) tag backup af
  `/home/kristian/ffprof/user.js`, sæt
  `user_pref("layout.frame_rate", 30);`, genstart Firefox og mål samme
  scenarie; genskab `user.js` bagefter; (3) kort `MOZ_LOG=nsRefreshDriver:5`
  kørsel og mål tick -> completed transaction; (4) S3 canvas-nedskalering via
  BiDi-preload; (5) S4 governor/DDR/swap kun hvis de første tests ikke flytter
  noget. Brug `POLL=20`, ikke `CYAN_LIGHT` når billedet skal ses, og mål en
  frisk baseline i samme session før hver A/B.
  START: `GAME_URL=about:blank CYAN_DEPTHCLEAR=1 nohup
  /root/start_cyan_probe.sh > /root/cyan_launch.log 2>&1 &` → vent på Firefox
  → `PYTHONUNBUFFERED=1 nohup python3 /root/bidi_cyan.py preload goto
  https://poki.com/en/g/subway-surfers 7200 > /root/bidi_cyan.log 2>&1 &`.
  Efter reboot: GPU/bindapi-lap/vnext12 skal bringes op som i notatet.
  FÆLDER: `pkill -f` kan dræbe egen ssh; BiDi = én session; MOZ_LOG er tungt
  og må ikke køre samtidig med FPS-målingen; X kan skifte VT ved
  `service nodm restart`; `/tmp` ryddes ved reboot."*

- **God start i en ny session (FPS-sporet, 26. sep 2026, efter S1+S2) —
  AFLØST 4. nov 2026:**
  *"Læs `docs/log/2026-09-25-cyan-fps.md` (HELE notatet — S1-sessionen, den
  rene baseline efter strøm-cyklus, netværksfejlen og S2-profileringsafsnittet
  med "Status ved sessionsslut"), `docs/grafik/fps-analysen-2026-09-25.md`
  (afsnit 0 = resultatet, §5 spor, §9 kommandoer) og `OVERBLIK.md`.
  STATUS 26. sep 2026 ~00:20: spillet er spilbart (proxy vnext12 `dcc0a68f` +
  alpha-shim via BiDi-preload + `CYAN_DEPTHCLEAR=1`), men kører **~0,9 fps ved
  1080p** (canvas 1031x580). Det er ikke spiltilstand (målt med brugeren
  trykkende play midt i en kørsel: helt fladt rAF-forløb), ikke netværk
  (fungerende net giver samme tal), ikke driver-/SoC-tilstand (overlever fuld
  strøm-cyklus med verificeret GPU-stak og 1,6 GB fri RAM) og ikke GPU-/
  readback-prisen (`readback_probe`: 33,5 ms @836x470, 171,7 ms @1080p = som
  17./19. sep). Kontrolsiden uden WebGL er uændret (2,3/s mod 2,4/s 20. sep).
  **S1 (kompositor-vejen) er kørt og negativ:** V2 SWGL 2,2/s og V4 uden
  GPU-proces 2,0/s (inden for støj omkring V1 2,6/s); V3 (WebRender på GPU) og
  V5 (samme uden GPU-proces) dræber kompositor-laget — `DeviceReset
  DRIVER_ERROR ::WR_POST_UPDATE` / `WaitFlushedEvent … is delayed` — giver ~1/s
  og maler ikke browserens chrome. Bliv på software-vejen.
  **S2 (profilering) er kørt og peger på frame-planlægningen:** Gecko-profilen
  (66 MB, ~174 s, på boksen `/root/prof_S2_20260925.json`, også hentet til
  `/tmp/prof_S2_20260925.json`) viser at ALLE tråde venter — indholdsprocessens
  `GeckoMain` 86,7 % i `PollWrapper`, parent-`GeckoMain` 64,7 % i `PollWrapper`,
  `Compositor` 98,2 % i `ThreadEventQueue::GetEvent::Wait`, `CanvasRenderer`
  68,9 % samme vent (6 % i `WebGLParent::RecvDispatchCommands`, 0,3 % i vores
  `libEGL`-proxy). Kun ~145 ms main-tråds-CPU pr. frame. Profilens egne markers:
  vsync ~12/s, `RefreshDriverTick` ~2,5/s, `SkippedComposite` ~0,7/s — men
  spillets rAF ~0,9/s. Dvs. loftet ligger i **planlægningen fra tick til
  færdig paint/transaction**, samme sted som `Over max pending transaction
  limit when trying to paint, skipping`.
  NÆSTE (aftalt med brugeren 26. sep ~00:10 — de tre første, i denne rækkefølge):
  (1) **`layout.frame_rate` fastsat** (fx 30) i `/home/kristian/ffprof/user.js`.
  Springer spillets rAF op, sad loftet i vsync-/tick-planlægningen; sker der
  intet, sidder det i transaction-confirmation. Genskab `user.js` bagefter.
  (2) **Kort kørsel med `MOZ_LOG=nsRefreshDriver:5`** (fx 40 s) og tidsstempler:
  mål hvor lang tid der går fra "ticking drivers" til "Completed transaction id
  N". NB: loggen er tung — den udsulter main-tråden og kan selv udløse spillets
  "Game failed to load due to network problems" (fælde 58); brug den KUN til
  timing, ikke til fps-tal.
  (3) **S3-canvas-halvering** via BiDi-preload (snippet i analysens §9.3):
  skalerer transaction-tiden med canvas-arealet, er canvas→kompositor-vejen
  synderen. Efterprøv til sidst at spillet stadig kan spilles.
  (4) Kun hvis 1-3 peger ind i libxul uden forklaring: `-dbgsym`-symboler til
  `libxul.so` (Debian stripper den, så frames vises som `libxul.so+0x…`).
  MÅLEOPSTILLING der virker (25./26. sep): `bash devuan/box.sh '<kommando>'`
  som ssh-wrapper; `bash devuan/gpu/eglplatform_x11/s1_variants.sh
  {backup | prefs Vn | restore <ts> | run <tag> <Vn> <sek> [url] [win] [settle]
  [fbsec] [prof] | wait | result}`; `s1_prefs/V1-V5.user.js`; proces-snapshot
  med `s1_snapshot.sh`; `prof_top.py` læser en profil-JSON (S2);
  `bidi_cyan.py close` lukker Firefox pænt (nødvendigt for profil-dumpet).
  FÆLDER (kort, alle i `docs/faeller.md`): MOZ_LOG-Compositor/LayerManager/
  WebRender er tavse (53); X skifter VT ved `service nodm restart` (54);
  WebRender på GPU = sort chrome + ~3x langsommere (55); ydelsen driver ~25 % i
  løbet af en aften — mål baseline i samme session (56); myinit's statiske
  nødnet kan give forkert default-rute → ingen internet/DNS og "Game failed to
  load due to network problems" (57); Gecko-profileren dumper kun ved pæn
  lukning, og `MOZ_LOG=nsRefreshDriver:5` må ikke køre samtidig (58);
  BiDi-sessionen fra preload-klienten blokerer `browser.close` (59); desuden
  49 (`POLL=20`), 46 (ikke `CYAN_LIGHT` når billedet skal ses), 41 (`pkill -f`
  dræber din ssh), 42 (BiDi = én session), 43 (testsider i /tmp), 52.
  BOKS-TILSTAND (~00:20): frisk boot efter strøm-cyklus, netværk korrekt
  (`default via 192.168.0.1`, DNS virker), X på **tty7**, ingen Firefox,
  GPU-stak verificeret (1.5@3830101), bindapi-lap aktiv, proxy vnext12
  `dcc0a68f`, kontrolsider i `/tmp`. På boksen ligger desuden de rettede
  filer: `/root/myinit.sh` `db668d2d` (fallback-rute-fixet), `cyan_ab_run.sh`
  `3a69cce4`, `bidi_cyan.py` `89edf3e5`, `prof_top.py` `ad9d41e6` — alle
  md5-identiske med repoet. Er boksen blevet strøm-cyklet siden: kør
  `bash devuan/gpu/eglplatform_x11/bringup_after_power.sh` (venter selv på
  ssh) og tjek `ip route` (fælde 57)."*

- **God start i en ny session (FPS-sporet, 25. sep 2026 SEN AFTEN, efter S1) —
  HISTORISK (brugt 25.-26. sep; S1 og S2 er kørt, resultaterne står i
  session-notatet):**
  *"Læs `docs/log/2026-09-25-cyan-fps.md` (afsnittet "S1-session (samme dag,
  ~21:15 og frem)" — resultater, aftaler og fælder; HELE notatet),
  `docs/grafik/fps-analysen-2026-09-25.md` (§5 spor S1-S6, §8 rækkefølge, §9
  kommandoer) og `OVERBLIK.md`.
  STATUS 25. sep 2026 ~22:10: spillet er spilbart (proxy vnext12 `dcc0a68f` +
  alpha-shim via BiDi-preload + `CYAN_DEPTHCLEAR=1`), men **fps er ~1 ved 1080p
  i dag** — lavere end de 2,4-2,6 målt 19.-20. sep, og faldet er *ikke*
  forklaret (kontrolsiden faldt samtidig kun 2,6 -> 2,0/s, og
  `service nodm restart` gav ikke ydelsen tilbage).
  **Opdateret ~22:35 (strøm-cyklus + ren baseline):** boksen er strøm-cyklet, og
  den rene baseline er kontrolside **2,3/s** (uændret mod 2,4/s 20. sep) og spil
  **~0,85 fps** (uændret lavere end 19.-20. sep). Faldet er altså **ikke**
  driver-/SoC-tilstand efter V3/V5 — det sidder i WebGL-canvas'ets vej til
  kompositoren (`RemoteTexture ready timeout`), ikke i spillets JS
  (`rafwork` ~8 ms/frame). S2 er dermed det rigtige næste skridt.
  **S1 (kompositor-vejen) er KØRT og er et negativt resultat:** SWGL (V2) og
  software uden GPU-proces (V4) ligger inden for støj omkring baselinen (V1);
  WebRender på GPU (V3) og samme uden GPU-proces (V5) dræber kompositor-laget
  (`DeviceReset DRIVER_ERROR ::WR_POST_UPDATE`, `WaitFlushedEvent … is
  delayed`), giver ~1/s og maler ikke browserens chrome (sort skærm med et
  farvet felt). Kompositor-vejen er dermed udelukket — bliv på software-vejen.
  NÆSTE (foreslået rækkefølge, ikke aftalt): (1) **S2** profilér kompositoren —
  Gecko-profiler (`MOZ_PROFILER_STARTUP=1` +
  `MOZ_PROFILER_SHUTDOWN=/tmp/prof.json`) og de `MOZ_LOG`-moduler der VIRKER
  (`nsRefreshDriver:5`, `Widget:5`); Compositor/LayerManager/WebRender er tavse
  i denne build (fælde 53). (2) **S3** canvas-nedskalering via BiDi-preload
  (snippet i analysens §9.3) — eneste vej hidtil målt til ~2x uden at røre
  driver eller display. (3) S4 systemhåndtag (governor/DDR/swap). (4) Spor B
  (4.4 + DDK 1.8) kun hvis S2/S3 viser behov for en bedre GL-driver.
  MÅLEOPSTILLING der virker (25. sep): `bash devuan/box.sh '<kommando>'` som
  ssh-wrapper og `bash devuan/gpu/eglplatform_x11/s1_variants.sh
  {backup | prefs Vn | restore <ts> | run <tag> <Vn> <sek> [url] [win] | wait |
  result}` — varianterne ligger i `s1_prefs/V1-V5.user.js`, og
  `s1_snapshot.sh` tager proces-snapshottet 75 s inde i kørslen (GPU-proces?
  hybris-libEGL i hvilken proces? GL-aktivitet i probe.log). Brug `POLL=20` og
  `FBSEC=40`; spillets egen rate læses af `FPS tr=`-linjen med `gdn.poki`-href,
  ikke af den summerede `tail`. Genskab altid `user.js` bagefter
  (`s1_variants.sh restore <ts>`).
  FÆLDER (kort): MOZ_LOG-Compositor/LayerManager/WebRender er tavse (53); X
  skifter VT ved `service nodm restart` — læs VT'en, hardcode ikke tty8 (54);
  WebRender på GPU = sort chrome + ~3x langsommere, livline
  `service nodm restart` (55); ydelsen driver ~25 % i løbet af en aften — mål
  en fersk baseline i samme session (56); `POLL=20` (49); ikke `CYAN_LIGHT` når
  billedet skal ses (46); `pkill -f` dræber din egen ssh (41); BiDi = én
  session (42); testsider i /tmp ryddes ved genstart (43); ssh `'cat > fil && …
  &'` giver en tom fil (52).
  BOKS-TILSTAND efter S1 + strøm-cyklus (~22:35): boksen er **frisk bootet**
  22:22 og bragt op med `devuan/gpu/eglplatform_x11/bringup_after_power.sh`
  (GPU 1.5@3830101 verificeret, bindapi-lap aktiv, kontrolsider i `/tmp`,
  værktøjer md5 = repoet). `user.js` = originalen (md5 `0ac16be8`), ingen
  Firefox, ingen BiDi-klient, proxy vnext12 `dcc0a68f`, HDMI `1920x1080p-60`,
  **X på tty7**, ingen kørende scripts. S1-data er sikret til
  `/root/s1_20260925/` (+ `.tgz` hentet til laptoppens `/tmp`), den friske
  baseline ligger i `/tmp/ab_B1_*`."*

- **God start i en ny session (FPS-sporet, 25. sep 2026) — HISTORISK
  (brugt 25. sep 2026 aften; S1 blev kørt, resultatet står i session-notatet):**
  *"Læs `docs/grafik/fps-analysen-2026-09-25.md` (HELE — målinger, afviste
  hypoteser, spor S1-S6 og §9 med de konkrete kommandoer),
  `docs/log/2026-09-25-cyan-fps.md` (status + aftaler) og `OVERBLIK.md`.
  STATUS 25. sep 2026 ~20:15: **FPS-loftet ligger inde i Firefox' kompositor —
  ikke i X, framebufferen eller CPU'en.** Målt samme dag: `memcpy` til
  `/dev/fb0` = **3,1 ms** for et helt 1080p-frame (1.285 MB/s); X'ens egen
  `XPutImage`-vej = **11,4 ms/frame** ved 1920x1054 (87,8 fps); CPU ramper
  312 → 1200/1296 MHz under last; Firefox' vindue er **depth 16** (matcher
  roden) og der kører **ingen** compositing manager. Alligevel leverer Firefox
  kun **2,4 skærm-opdateringer/s** ved 1920x1054 og logger gentagne gange
  `Over max pending transaction limit when trying to paint, skipping` — altså
  backpressure fra browserens kompositor, ~30-40x langsommere end platformen
  under den. Firefox kører den ældste vej: `gfx.webrender.enabled=false`,
  `gfx.webrender.force-disabled=true`, `layers.acceleration.disabled=true`.
  **Spillet 25. sep:** 1920x1054 = tab-crash under kørslen
  (`Bad mode in Synchronous Abort`, `PC=0x2`, ingen PVR-MMU-fault; 19.-20. sep
  gav samme størrelse 2,4-2,6/s); 1280x720-vindue = **1,8-1,9/s** (2 kørsler,
  canvas 836x470); 640x360-vindue = **4,2-4,8/s** (canvas 640x360).
  Kontrolsiden `raf_test_full.html` i et 1280x720-vindue gav 6,0/s — areal-
  modellen holder for grundfladen, men ikke for spillet (det er ikke monotont i
  vindues- eller canvas-areal; åbent spørgsmål §6 i analysen).
  **4.4-kernel-sporet (Spor B) er revurderet:** KMS/page-flip løser IKKE dette
  loft (fb/X-vejen er allerede hurtig); den reelle grund til Spor B er
  **DDK 1.8** — og kun hvis S1-S3 viser, at vi har brug for en bedre GL-driver.
  PLAN (brugeren har godkendt rækkefølgen): (1) **S1** skift Firefox'
  kompositor-vej — V2 SWGL, V3 WebRender på GPU, V4 software uden GPU-proces,
  hver i et profilkopi-lignende optræk med `user.js`-backup og
  `service nodm restart` som livline; (2) **S2** profilér kompositoren
  (`MOZ_LOG=Compositor:5,LayerManager:5,Paint:5,nsRefreshDriver:5` +
  Gecko-profiler via `MOZ_PROFILER_STARTUP=1`/`MOZ_PROFILER_SHUTDOWN`);
  (3) **S3** canvas-nedskalering via BiDi-preload (spillet renderer småt,
  browseren skalerer op); (4) **S4** systemhåndtag (governor/ddr/swap);
  (5) Spor B først derefter og kun ved behov.
  MÅL MED: `cyan_ab_run.sh` (én kørsel: fokus som root, VT-vagt, oprydning) +
  `fb_fps` med **POLL=20** (fælde 49) + rAF-linjen (`FPS tr=` med
  `rafwork=`/`drawms=`/`focus=`) + `domcheck`-linjen i `dom.log` (canvas-geometri;
  fejler den, så læs canvas af proxyens `texImage2D`/`fboTex` i `probe.log`).
  KØR SÅDAN (find IP med `bash devuan/find_box.sh` — **.171 og .188 er SAMME
  boks**; ssh kan hænge i et forsøg uden at nå frem, prøv igen):
  `ssh -i ~/.ssh/geekbox_key root@<ip> 'setsid nohup env SHIM_NO_DISPLAY_DANCE=1
  SHIM_NO_CHVT=1 FBSEC=40 SETTLE=40 POLL=20 bash /root/cyan_ab_run.sh <tag> 110
  "" "" > /tmp/<tag>.out 2>&1 < /dev/null & echo startet'`
  (afkoblet, så et ssh-drop ikke afbryder målingen — se fælde 52: kopiér filer
  i ÉN ssh-kommando uden `&`, og start kørslen i en separat kommando).
  PRÆF-VARIANTER (S1): prefs sættes i `/home/kristian/ffprof/user.js` (læses
  ved start og overtrumfer `prefs.js`); **tag backup først**
  (`cp user.js /root/user.js.orig.$(date +%s)`), og genskab bagefter. Verificér
  hvilken vej Firefox faktisk valgte (`MOZ_LOG=Compositor:5,LayerManager:5` og
  grep i `game.log`), ellers måler du blindt.
  Boks-tilstand 25. sep ~20:15: vnext12 `dcc0a68f` (spillbar) i
  `/opt/hybris/libEGL.so.1.0.0`, HDMI 1920x1080p-60, X på tty8, **ingen
  Firefox**, `xulstore.json` = maximized. Boksens `/root`-værktøjer er
  md5-identiske med repoet: `cyan_ab_run.sh` `82a13c27` (nu med retry omkring
  domcheck), `start_cyan_probe.sh` `9e4b8291` (sender `MOZ_LOG`/`MOZ_PROFILER_*`
  videre gennem `env -i`), `bidi_cyan.py` `50c3aa46` (**nu også i repoet** —
  den var kun på boksen før), `x_focus.c` `61c13078`, `x_resize.c` `daf26139`.
  Nye værktøjer i repoet: `fb_bench.c` (fb-skrivehastighed),
  `xput_bench.c` (X'ens presentvej), `bidi_cyan.py`.
  BRING-UP efter strøm: `bash devuan/find_box.sh` → ur-sync,
  `insmod /root/pvrsrvkm_leddaz.ko` + `sh /root/gpu_up.sh`, bindapi-lap,
  `/dev/sw_sync` 0666, proxy ind:
  `cp /root/egl_proxy_dcc0a68f.so.bak /opt/hybris/libEGL.so.1.0.0` (vnext12,
  spillbar); kontrolsiderne `raf_test.html` + `raf_test_full.html` skal lægges i
  /tmp igen efter genstart (ryddes ved boot).
  FÆLDER (kort): brug `POLL=20` og en fuldt gentegnet kontrolside, ellers måler
  du ikke en rate (49); brug ikke `CYAN_LIGHT` når billedet skal ses (46);
  shim-ventilerne ved måling (47); `pkill -f` dræber din ssh-session — brug
  `kill_bidi.sh`/`-x` (41); BiDi = én session (42); testsider i /tmp (43);
  0 opdateringer/s på et stille skrivebord er normalt (48); ssh
  `'cat > fil && … &'` giver en TOM fil (52). CPU'en står i 312 MHz i tomgang og
  ramper først under last — mål altid efter nogle sekunders last."*

- **God start i en ny session (FPS-sporet, 20. sep 2026 sen aften) — HISTORISK
  (brugt 25. sep 2026; resultatet står i `docs/log/2026-09-25-cyan-fps.md` og
  analysen `docs/grafik/fps-analysen-2026-09-25.md`):**
  *"Læs `docs/log/2026-09-20-cyan-fps.md` (status + "Målinger 20. sep" +
  "Aftaler og beslutninger"), `docs/faeller.md` fælde 49-51 (og 44-48) og
  `OVERBLIK.md`. STATUS 20. sep ~23:00: **areal-testen er kørt — loftet er
  arealbestemt præsentation.** Målt på en kontrolside der gentegner HELE
  vinduet hver frame (`raf_test_full.html`, poll hver 20 ms): **1920x1054 =
  2,4 skærm-opdateringer/s** (= rAF-linjen), **1000x600 = 10,3/s** — 4,4x for
  3,4x areal, ~0,2 µs pr. pixel (~5-6 Mpx/s gennem software-præsentationen).
  **Spillets 2,4-2,6 fps ved 1080p ER præsentationsloftet (~430 ms/frame)** —
  ikke spillet og ikke draw-kaldene (driveren 0,099 ms/kald, ~250-280
  kald/frame = ~10 ms, proxyens egne kald +0,004 ms/kald). Forventet gevinst:
  720p (0,92 Mpx) ~2,2x → ~5 fps; et 1000x600-vindue ~3,4x → ~10 fps.
  MÅL MED: `fb_fps` med **POLL=20** (standard 200 ms kan IKKE måle over ~2-5/s,
  fælde 49) + rAF-linjen (`FPS tr=` med `rafwork=`/`drawms=`/`focus=`) via
  `cyan_ab_run.sh` (én kørsel: fokus som root, VT-vagt, oprydning).
  KØR SÅDAN (find IP med `bash devuan/find_box.sh` — **.171 og .188 er SAMME
  boks**, wifi + ethernet; ssh kan hænge i et forsøg uden at nå frem, prøv igen):
  `ssh -i ~/.ssh/geekbox_key root@<ip> 'SHIM_NO_DISPLAY_DANCE=1
  SHIM_NO_CHVT=1 FBSEC=40 SETTLE=40 POLL=20 bash /root/cyan_ab_run.sh <tag>
  110 "" ""'`
  SPILLET I MINDRE VINDUE (anbefalet første forsøg — rører ikke displayet):
  `... POLL=20 WIN="1280 720" bash /root/cyan_ab_run.sh G1_720win 110 "" ""`.
  Vinduesstørrelsen sættes i profilens `xulstore.json` FØR start (scriptet gør
  det og genskaber originalen); `x_resize`/`x_focus` efter start virker IKKE på
  et maksimeret vindue (fælde 51), og begge skal bruge `-big` for ikke at ramme
  Firefox' 200x200-hjælpevinduer. `x_focus` skal køres som root (fælde 50).
  NÆSTE FORSØG (forslag, ikke aftalt — vælg med brugeren): (1) spillet i mindre
  vindue (`WIN="1280 720"` eller `"1000 600"`) og mål om de ~2,5 fps virkelig
  bliver 2-4x højere; (2) 720p GJORT RIGTIGT: skift HDMI-mode OG fb-geometri
  (`fbset`) eller genstart, så X og scanout er enige (fælde 48) —
  `1280x720p-60` findes i `/sys/class/display/HDMI/modes`, `fbset` er
  installeret; (3) hvis intet hjælper: skriv loftet ind som endeligt resultat.
  Boks-tilstand efter 20. sep: vnext12 `dcc0a68f` (spillbar) i
  `/opt/hybris/libEGL.so.1.0.0`, HDMI 1920x1080p-60, X på tty8, ingen Firefox,
  profilens vinduesstørrelse genskabt. Boksens `/root`-værktøjer er nu
  `cyan_ab_run.sh` `b58f3c99`, `x_focus.c` `61c13078`, `x_resize.c` `daf26139`,
  `bidi_cyan.py` `50c3aa46` (= repoet; gamle versioner i `/root/*.bak*`).
  Kopiér repo-ændringer over med `ssh ... 'cat > /root/<fil>'` (`scp` hænger —
  dropbear har ingen SFTP). BRING-UP efter strøm: `bash devuan/find_box.sh` →
  ur-sync, `insmod /root/pvrsrvkm_leddaz.ko` + `sh /root/gpu_up.sh`,
  bindapi-lap, `/dev/sw_sync` 0666, proxy ind:
  `cp /root/egl_proxy_dcc0a68f.so.bak /opt/hybris/libEGL.so.1.0.0` (vnext12,
  spillbar); kontrolsiderne `raf_test.html` + `raf_test_full.html` skal lægges i
  /tmp igen efter genstart (ryddes ved boot).
  FÆLDER (kort): brug `POLL=20` og en fuldt gentegnet kontrolside, ellers måler
  du ikke en rate (49); brug ikke `CYAN_LIGHT` når billedet skal ses (46);
  shim-ventilerne ved måling (47); `pkill -f` dræber din ssh-session — brug
  `kill_bidi.sh`/`-x` (41); BiDi = én session (42); testsider i /tmp (43);
  0 opdateringer/s på et stille skrivebord er normalt (48)."*
- **God start i en ny session (FPS-sporet, 19. sep 2026 SEN AFTEN) — HISTORISK
  (brugt 20. sep 2026, resultatet står i `docs/log/2026-09-20-cyan-fps.md`):**
  *"Læs `docs/log/2026-09-19-cyan-fps.md` (status + checkpoint 21:30-22:25),
  `docs/faeller.md` fælde 45-48 og `OVERBLIK.md`. STATUS 19. sep ~22:25:
  spillet kører **2,4-2,6 fps** og skærmen opdaterer 2,4-2,6 gange/s (den
  følger spillet). **Loftet er browserens compositing/præsentation, ikke
  spillet:** en triviel CSS-side uden WebGL giver kun **1,1 skærm-opdateringer/s
  og 5,6 rAF/s** i samme opsætning. Af de ~400 ms pr. frame er kun ~10 ms
  draw-kald (~250-280 GL-kald/frame; driveren alene koster 0,099 ms/kald, og
  proxyens kald oveni koster 0,004 ms/kald) og 23-48 ms spillets egen JS.
  De gamle "2.000-2.700 kald pr. frame" var en JS-tællerfejl (~8x, nu rettet).
  MÅL MED: `fb_fps` (skærm-opdateringer/s) + rAF-linjen (`FPS tr=` med
  `rafwork=`/`drawms=`) + `cyan_ab_run.sh` (én kørsel, fokus-fix, VT-vagt,
  oprydning).
  KØR SÅDAN: `ssh -i ~/.ssh/geekbox_key root@<ip> 'SHIM_NO_DISPLAY_DANCE=1
  SHIM_NO_CHVT=1 FBSEC=40 SETTLE=40 bash /root/cyan_ab_run.sh <tag> 110 "" ""'`
  — **de to SHIM-variable er vigtige: uden dem kan hybris' display-dans slå
  X's fb-skrivning ihjel (fælde 44/47), og livlinen er `service nodm restart`.**
  KONTROLKØRSEL (samme kommando, triviel side — husk at lægge filen i /tmp
  efter en genstart, den ryddes ved boot):
  `... bash /root/cyan_ab_run.sh T1_trivial 80 "" "" file:///tmp/raf_test.html`.
  Boksens filer i /root (`cyan_ab_run.sh`, `bidi_cyan.py`, `x_focus`, `fb_fps`,
  `drawbench_probe.c`) ligger på eMMC og overlever genstart; ændrer du dem i
  repoet, skal de kopieres over igen (ssh `cat >` virker, `scp` hænger fordi
  dropbear ikke har SFTP). `x_focus` fejler fortsat (der er ingen
  `/home/kristian/.Xauthority`), men spillets iframe rapporterer selv
  `focus=true`, så målingerne er brugbare.
  NÆSTE FORSØG (forslag, ikke aftalt): (1) compositing-vejen — mindre
  vindue/canvas målt igen med de rettede tal, `gfx.webrender.software=true`,
  `layers.acceleration.disabled` til/fra (GPU-lag gav sort skærm 17. sep);
  (2) 720p GJORT RIGTIGT: skift HDMI-mode OG fb-geometri (`fbset`) eller
  genstart, så X og scanout er enige — `echo 1280x720p-60 >
  /sys/class/display/HDMI/mode` alene giver streget billede (fælde 48);
  (3) hvis intet hjælper: skriv loftet ind som endeligt resultat.
  BRING-UP efter strøm: `bash devuan/find_box.sh` → ur-sync, `insmod
  /root/pvrsrvkm_leddaz.ko` + `sh /root/gpu_up.sh`, bindapi-lap, `/dev/sw_sync`
  0666, proxy ind: `cp /root/egl_proxy_dcc0a68f.so.bak
  /opt/hybris/libEGL.so.1.0.0` (vnext12, spillbar) eller byg repoets
  `egl_proxy.c` (= vnext15, md5 `63303776`, samme adfærd uden `CYAN_LIGHT`).
  FÆLDER (kort): brug ikke `CYAN_LIGHT` når billedet skal ses (46); shim-ventilerne
  ved måling (47); `pkill -f` dræber din ssh-session — brug `kill_bidi.sh`/`-x` (41);
  BiDi = én session (42); testsider i /tmp (43); 0 opdateringer/s på et stille
  skrivebord er normalt (48)."*
- **God start i en ny session (FPS-sporet, 19. sep 2026 aften) — HISTORISK:**
  *"Læs `OVERBLIK.md`, derefter `docs/log/2026-09-17-cyan-fps.md` (SLUTSTATUS
  19. sep + checkpoints 19. sep 20:15 og 21:00) og `docs/faeller.md` fælde
  41-46. STATUS: Subway Surfers ER spilbart igen (bruger-bekræftet 19. sep)
  med proxy **vnext12 `dcc0a68f` (den TUNGE)** + alpha-shim via BiDi-preload
  (`bidi_cyan.py preload`) + env `CYAN_DEPTHCLEAR=1`. Spilområdet forblev
  synligt hele spilsessionen. VIGTIGT: `CYAN_LIGHT=1` frøser præsentationen
  (0,2 skærm-opdateringer/s mod 1,5) — brug den KUN til målinger uden billede.
  MÅLET NU: hæve fps (i dag ~2,6). Kendte loft: draw-kald 0,098-0,140 ms ×
  ~2.000-2.700 kald pr. frame = 250-370 ms/frame, plus 1080p-software-
  composite ~173 ms (readback 836x470 = 34 ms). `eglSwapBuffers` kaldes aldrig.
  **RETTET 19. sep 2026 sen aften: "~2.000-2.700 kald pr. frame" var en
  JS-tællerfejl (~8x). Proxyen måler ~250-280 GL-kald/frame = ~10 ms/frame, og
  loftet er browserens compositing — se `docs/log/2026-09-19-cyan-fps.md` og
  fælde 45/48.**
  MÅL MED: `fb_fps` (skærm-opdateringer/s, følger ypan) + `FPS tr=`-linjen
  (rAF/10 s fra preloaden) + `drawbench_probe`/`readback_probe` for enkeltdele.
  NÆSTE FORSØG, i prioriteret rækkefølge (ikke aftalt endnu — tag dem med
  brugeren):
  (1) MINIMUM-FLUSH: den tunge proxy holder præsentationen i gang via sine
      readbacks. Find den billigste intervention der gør det samme: `glFinish()`
      én gang pr. frame, eller 1x1 `glReadPixels` pr. frame, mod fuld readback
      (dagens tunge). Byg fx `CYAN_FLUSH=finish|px1|full|none` i `egl_proxy.c`
      og mål BÅDE skærm-opdateringer og fps for hver variant. Hvis en billig
      flush er nok, får vi præsentation uden readback-prisen.
  (2) 720p: `echo 1280x720p-60 > /sys/class/display/HDMI/mode` + `service nodm
      restart` → composite-delen falder til ca. 40 %. Mål og rul tilbage.
  (3) Vindues-/canvasstørrelse (profilkopi med xulstore 1000x600 eller
      `x_resize`): mindsker readback-delen; sidst målt uden gevinst, men prøv
      igen sammen med (1).
  (4) WebGL-vej-prefs: `webgl.out-of-process` til/fra, `layers.acceleration.
      disabled` til/fra, `gfx.webrender.software=true` — mål med `fb_fps` +
      rAF. (GPU-lag gav sort/0 opdateringer 17. sep.)
  (5) Hvis intet hjælper: skriv loftet ind som endeligt resultat.
  BRING-UP efter strøm: `bash devuan/find_box.sh` (IP skifter; boksen kan svare
  på to IP'er samtidigt) → ur-sync, `insmod /root/pvrsrvkm_leddaz.ko` +
  `sh /root/gpu_up.sh`, bindapi-lap (`bash devuan/gpu/eglplatform_x11/
  patch_android_bindapi.sh`, IP står i scriptet), tjek `/dev/sw_sync` 0666,
  læg proxyen ind: `cp /root/egl_proxy_dcc0a68f.so.bak
  /opt/hybris/libEGL.so.1.0.0` (eller byg repoets `egl_proxy.c`).
  START SPILLET: ren profil (cache2/startupCache/storage/cookies/
  sessionstore) → `GAME_URL=about:blank CYAN_DEPTHCLEAR=1 nohup
  /root/start_cyan_probe.sh &` → `PYTHONUNBUFFERED=1 nohup python3
  /root/bidi_cyan.py preload goto https://poki.com/en/g/subway-surfers 7200 &`
  → vent på attrakt-scenen og tryk play. Skærmen frosset? `service nodm
  restart` genopretter X (fælde 44) — og husk at en frosset skærm ikke er
  spillets skyld.
  FÆLDER (kort): brug ikke `CYAN_LIGHT` når billedet skal ses (fælde 46);
  `pkill -f <navn>` dræber din egen ssh-session (41); BiDi = én session, død
  klient frigøres kun ved Firefox-genstart (42); `/root` er ikke læsbar for
  `kristian` — testsider i /tmp (43); /tmp ryddes ved genstart; SIGKILL →
  beskidt profil; hængt lyd = `kill -9 <pulsepid>`."*
- **God start i en ny session (cyan-scene SPILBAR, 8. sep 2026 aften) — historisk:**
  *"Læs `OVERBLIK.md` (opdateret 22:00), derefter
  `docs/log/2026-09-08-cyan-scene.md` (checkpoints 20:30-22:00:
  shadow-probe → depth-port → force-clear → SPILBART) og
  `docs/log/2026-08-27-cyan-scene-handover.md` (baggrund + fælder).
  STATUS: Subway Surfers ER SPILBART med proxy vnext12 (`dcc0a68f`, installeret
  på boksen) + alpha-shim (BiDi-preload) + env `CYAN_DEPTHCLEAR=1` +
  depthmask-lap. Dreng/tog/bygninger i korrekt perspektiv; input virker.
  Bring-up efter strøm: `bash devuan/find_box.sh` → ur-sync, insmod
  `pvrsrvkm_leddaz.ko` + `sh gpu_up.sh`, bindapi-lap (sed IP → bash), tjek
  `/dev/sw_sync` 0666, proxy vnext12 (byg fra repo `egl_proxy.c` hvis /tmp
  ryddet: scp → `gcc ... -o /opt/hybris/libEGL.so.1.0.0`).
  START: ren profil (cache2/startupCache/storage/cookies/sessionstore) →
  `GAME_URL=about:blank CYAN_DEPTHCLEAR=1 nohup /root/start_cyan_probe.sh &` →
  `PYTHONUNBUFFERED=1 nohup python3 /root/bidi_cyan.py preload goto
  https://poki.com/en/g/subway-surfers 2400 &` (alpha-shim + attrs-dump) →
  klik play ved 'Press to play'.
  UDESTÅENDE: (1) LAV FPS → byg CYAN_LIGHT (slå predraw/postdraw-readbacks,
  fulde dumps og swapSample fra via env) og sammenlign; (2) lejlighedsvise BLÅ
  glitches (forsvinder hurtigt) — karakterisér; (3) gør alpha-shim + depth-clear
  SELVSTARTENDE (pt. BiDi-preload + env pr. kørsel); (4) rodårsag: hvorfor
  ignorerer 1.5 spillets glClearDepthf(1) (glGetFloatv=0; explicit
  rgl_glClearDepthf(1) før clear virker) — evt. kernel/driver-notes.
  FÆLDER (fortsat gældende): ryd profil før hver load; ingen BiDi-reload under
  load (bot=1); SIGKILL → beskidt profil; hængt lyd = `kill -9 <pulsepid>`;
  /tmp ryddes ved reboot; BiDi = kun 1 session (domcheck kræver genstart efter
  preload-session). Evidens på boks: `/root/cyan_draw_probe_vnext{9_shim2b,10,
  11_play,12_play}_20260908.log`; laptop: `/tmp/fb_play*.raw`+png.
  Commits: `14434ef`, `42ed269` [codex:deepseek-v4-flash]."*
- **Ældre start-prompter** (6. sep 2026 og tidligere) er arkiveret i
  `docs/log/start-prompter-2026-08.md`. De beskriver tilstande der er passeret.

- [ ] **Sorte Firefox-chrome (26. aug aften, bagefter konteksttabet):** med
  præsentationen virkende er det nu synligt at Firefox' toppanel (adressefelt,
  bogmærke-ikon, fanelinje) renderer SORT mens sideindholdet vises korrekt
  (hvid side / farverig Poki-side). Brugeren: "en mørk film hen over" — også
  over Poki-logoet øverst. Mistanke: accelereret/GL-lags-sti i Firefox-
  compositoren der fejler på 1.5-stakken (chrome tegnes separat fra
  sideindholdet). AFTALT: køres når konteksttabs-sporet er færdigt. Detaljer:
  `docs/log/2026-08-26-gralloc-lock-spor.md`.
- [ ] **Python-frontend + GLES-daemon (i gang aug 2026)** — Python tegner UI på /dev/fb0 (skelet: `fb_overscan.py`), taler med en C-daemon over unix-socket (skelet: `devuan/gpu/test_triangle.cpp`), daemonen renderer GLES offscreen og blitter til skærmen. Operationskort + første skridt: `devuan/gpu/README.md`. Regler: X stoppet under brug; strøm-cyklus bagefter
  - **Plan (23. aug 2026): `devuan/gpu/GLES-DAEMON-PLAN.md`** — beslutning om cross-bygning (`g++-arm-linux-gnueabihf` mod `vendor_root`-libs), milestones M0-M4, testcyklus og fælder. Værktøjet er installeret; M0 (baseline-byg af `test_triangle` cross + verifikation på boks 1) er næste skridt.
  - **M0+M1 færdig (23. aug 2026):** cross-byg verificeret på boks 1; `gles_daemon.c` kører med ping/fb/scenes/render/clear/quit og blitter FBO til fb0 (fb0-dump verificeret). Vigtig opdagelse: hybris-wrapperens `_glReadPixels`-slot er NULL → SIGSEGV + exit(42); patchet via `hybris_dlsym` fra DDK'en (`patch_readpixels()`). Næste skridt: M2 `frontend.py`.
  - **M2 færdig (23. aug 2026):** `frontend.py` tegner UI på fb0 (baggrund, ramme, 5x7-tekst inkl. æøå), taler med daemonen og kører animeret fase-sweep — verificeret på boks 1 med fb0-dump + PNG-tjek (både med og uden `--no-gles`). Fælder løst: `line_length` på offset 44 (ARM-aligning) og `--rect`-split. Næste skridt: M3 (testcyklus-kørsel) og M4 (gpu_setup.sh-distribution).
  - **M2b færdig (24. aug 2026):** X-vindue-demo — `frame`-kommandoen returnerer rgba8/rgb565 pixels (ingen fb0-blit); `window_demo.py` (ctypes+libX11) kører 60 frames @ 10 fps på boks 1 med X kørende og lukker daemonen pænt. Fælder målt: `ZPixmap`=2 i `XCreateImage` (1 → SIGSEGV), openbox flytter vinduet, X maler ikke root-baggrund ved opstart, scp over kørende binary fejler. **Skærm-verifikation færdig:** vindue `0x1800001` IsViewable på `+640+357` midt i kørslen; to `fbdump` viser cos-mønster + hvid status-tekst præcis i vindue-området og 19.456 px forskel mellem dumpsene (fase kører). Nye fælder: daemonens start skifter aktiv VT (chvt 8 efter start), quit-dansen kunne efterlade daemonen og slå HDMI-displayet fra (sort skærm, X i live). **FIX (24. aug):** `daemon_exit()` med `_exit()` i gles_daemon.c springer over atexit-dansen — quit er nu sikkert, VT og HDMI-enable urørte (målt). Detaljer: `devuan/gpu/GLES-DAEMON-PLAN.md` M2b.
  - **M3 færdig (24. aug 2026):** testcyklus på boks 1 — `service nodm stop` → `gpu_up.sh` → daemon → `frontend.py --frames 30 --fps 5 --dump`; fb0-dump verificeret (UI: BG 0x10A3, ramme 0x7DFF, titel 0xEF9E; GLES-rect 102 unikke farver = cos-mønster); X startet igen via `service nodm start` (Xorg på vt7, aktiv VT matcher, lxpanel kører). Næste skridt: M4 (gpu_setup.sh-distribution). Detaljer: `devuan/gpu/GLES-DAEMON-PLAN.md` M3.
  - **NB — hovedmålet (bruger-præcisering 24. aug 2026):** test af GLES/hybris-stakken via et Python-oprettet X-vindue (M2b-vejen) — udført og verificeret (vindue → fb0, 10 fps, quit-sikker efter `_exit`-fix). M2/M3 (fb0-kiosk) er sekundær. Vindue-demoen er **docs/grafik/firefox-webgl.md eksperiment 3** (A-prototype) — præsentationstesen bekræftet. **A1-A5 målt (24. aug):** chromium 47 har både GLX- og EGL/GLES2-vej indbygget; kodi 15.2 linker direkte mod hybris libEGL/libGLESv2 (TARGET_HYBRIS); ws_module-kontrakten + PVR's statiske GL-extensioner kortlagt — detaljer i docs/grafik/firefox-webgl.md §3.A. **eglplatform_x11-prototypen er bygget og VERIFICERET (24. aug):** `devuan/gpu/eglplatform_x11/` — GLES 3.1 renderer offscreen og præsenterer i et X-vindue (XPutImage → fb0, ~9 fps @ 640x360, cos-scene). Fælder løst: hybris' EGL-init skifter aktiv VT væk fra X (platformen chvt'er tilbage ved første present), og tegning skal gå gennem vinduets egen X-forbindelse (klientens Display* som EGL-native-display). Næste skridt: test platformen med en rigtig app (fx Kodi) og evt. stock Firefox + MOZ_X11_EGL. Detaljer: `GLES-DAEMON-PLAN.md` M4a.
  - **Firefox-forsøg (24-25. aug 2026, docs/grafik/firefox-webgl.md eksperiment 2):** firefox-esr 140.12 med `MOZ_X11_EGL=1` + vores env loader vores libEGL + Android-EGL-kæden. **GLXTEST LØST (24. aug):** glxtest henter kerne-EGL-funktioner via `eglGetProcAddress` — platformens `ws_eglGetProcAddress` videresender nu kerne-EGL-navne til wrapperen (+ stubs), og glxtest-binæren er patchet (dybde-tjek 24→16; backup `/root/glxtest.orig`). **MØNSTER 0x300c/0x3000 LØST (24-25. aug):** Android-bindAPI/chooseConfig-patches (`patch_android_bindapi.sh`) + driverens minor2-bhi (`patch_driver_minor.sh`) + stub-`libGL` (fælde 24: Firefox' SymbolLoader tog Mesas gl*-symboler via dlsym FØR eglGetProcAddress) + platformens live-vinduesstørrelse (kompositorvinduet frøs på 1x1). **WebGL 2.0 målt virkende (25. aug, under strace):** `WEBGL_RESULT OK PowerVR Rogue G6200, or similar WebGL 2.0` med `x11ws: present #2 (1280x948)`. **ÅBEN:** channel-error-race — content-processen dør (exit 0) før første present i normale kørsler; under strace kommer alt igennem. Skærmen er desuden sort (brugerobs; fb0 har mørkt indhold — se session-notat §8). Detaljer og alle spor: `docs/log/2026-08-25-firefox-webcl.md`, docs/grafik/gpu-historien.md §5.15c, docs/grafik/firefox-webgl.md eksperiment 2, docs/faeller.md fælde 23+24.
- [ ] Trin 2 (nyttiggørelse): vendor-kodi-binæren fra 2016 til lokal video (muligvis kørbar nu — brikkerne ligger i `vendor_root`), eller portér en moderne browser (uger-måneder: firefox/chromium kræver EGL-X11/DRI/KMS — løsningsanalyse, rækkefølge og billige eksperimenter: `docs/grafik/firefox-webgl.md`, aug 2026). **Alternativ til WebGL-spil:** `chromium` (150.x i armhf-arkivet; egen software-GL SwiftShader, forvent `--no-sandbox` og CPU-fart) — afprøv ved at lægge den i `extra_packages.sh` (installation i qemu-chroot, jf. docs/styresystemet/devuan.md §5.9). NB (20. aug 2026): direkte installation på boksen brownout-crashede den — men det var strømforsyningen, ikke chromium (docs/grafik/gpu-historien.md §5.14). Med god strøm virker boks-installation; imaget kan dog stadig ikke rumme chromium (rootfs 84 % fuld med firefox)
- [ ] **Kernel-sikkerhedsopdatering: 3.10.79 → 3.10.108** — se docs/grafik/driver-portering.md §6.
      Baggrund: 3.10 er EOL siden nov 2017, men vi er tre år bagud *inden for* serien, og
      stable-reglerne forbyder ABI-ændringer i en stable-serie → driverne bygger nærmest
      uændret. Dette er et weekendprojekt, i modsætning til Spor B.
  - [x] **Kernel-rebuild er også DDK 1.5-vejen:** 1.5-KM (fra `geekboxzone/mmallow_kernel`,
        gren `geekbox`) — **KORRIGERET 26. aug:** `drivers/gpu/rogue` = 1.4@3632228
        (ikke 1.5); 1.5@3830101 findes kun som præbygget .ko → byg 3.10-kernen UDEN
        indbygget PVR og insmod 1.5-.ko'en. Bootimg-fælde løst (SHA1-`id` i
        `package_bootimg.py`). **UDFØRT + VERIFICERET 26. aug (GL_VERSION
        "OpenGL ES 3.1 build 1.5@3830101", WebGL OK, draw_buffers OK).** Fuldt
        overblik + kommandoer:
        `docs/log/2026-08-26-ddk15-kernel-rebuild-handover.md` + løsningen i
        `docs/log/2026-08-26-ddk15-kernel-rebuild-loesning.md`
  - [ ] Hent vendor-kernekilden: `geekboxzone/lollipop_kernel` branch `geekbox`
        (mirror: `abhisit/rk3368-linux-3.10.79-lollipop-ubuntu`)
  - [ ] Reproducér den *nuværende* kerne først (samme `.config`, samme binær-adfærd) —
        uden en verificeret baseline er alt videre gætværk
  - [ ] Merge/rebase op til 3.10.108 — forvent konflikter i `mm/` og `arch/arm64/`,
        hvor Rockchip patchede kernens egne filer
  - [ ] Config-hærdning uden ABI-risiko: slå ubrugte protokoller/fs fra (DCCP, SCTP,
        AppleTalk, IPX, USB gadget), `CONFIG_MODULE_SIG`, `CONFIG_STRICT_DEVMEM`,
        `CONFIG_DEVKMEM=n`, Yama LSM, `kptr_restrict`, `dmesg_restrict`
  - [ ] Test på SD først; eMMC-Lubuntu forbliver fallback (script 04)
  - [ ] Bemærk: al moderne hardening (HARDENED_USERCOPY 4.8, FORTIFY_SOURCE 4.13,
        arm64 KASLR 4.6, STRICT_KERNEL_RWX ~4.11) findes ikke i 3.10 og kan ikke fås
- [ ] Overvej kabel frem for WiFi hvis boksen står utroværdigt: BCM4354-firmwaren er en
      upatchbar blob fra Broadpwn-æraen, der parser frames før authentication

## Spor B (parket indtil videre): Mainline kernel + nyere Linux på GeekBox (RK3368)

Mål: Erstatte vendor-kernen (3.10.79 fra 2015) med en mainline LTS-kernel og en moderne
arm64-userspace. Arbejdet sker på microSD-kort, så eMMC med den fungerende Lubuntu V160309
bevares som fallback, indtil vi ved, hvad der virker.

## Realistisk forventning (verificeret august 2026)

Mainline `rk3368-geekbox.dts` aktiverer i dag kun:
- [x] eMMC, Ethernet (GMAC), USB host + OTG, UART2 (seriel konsol), watchdog, temperatursensor
- [ ] HDMI/display, GPU (PowerVR G6110 — ingen mainline-driver overhovedet), WiFi (AP6354), lyd

Konklusion: mainline-sporet giver en **headless server** (SSH, netværk, USB-storage).
En grafisk desktop kræver, at HDMI/VOP først får liv (stretch goal, se fase 7).
"Lubuntu" i praksis = moderne Debian/Ubuntu arm64-userspace; LXQt-desktop er afhængig af HDMI-resultatet.

## Fase 0 — Udstyr og sikring

- [ ] Anskaf USB-til-TTL 3.3V seriel adapter (CP2102/FTDI/CH340) — **uundværlig** til kernel-arbejde
- [ ] microSD-kort, 8 GB+ (helst hurtigt)
- [ ] Bekræft at gendannelsesvejen virker: `update.img` + `upgrade_tool` v1.23 ligger klar (se README.md) — boksen kan altid reddes via Mask ROM
- [ ] Find UART2-pins på boardet (TX/RX/GND på landing strippen — tjek geekbox.boards.net schematics via Wayback)
- [ ] Verificér seriel konsol på den *nuværende* Lubuntu først: vendor-kernen bruger typisk 1500000 baud, mainline dts bruger **115200n8**

## Fase 1 — Byggemiljø på laptopen (x86_64)

- [ ] `sudo apt install gcc-aarch64-linux-gnu u-boot-tools device-tree-compiler debootstrap qemu-user-static parted swig python3-dev libgnutls28-dev uuid-dev libssl-dev bc bison flex`
- [ ] Hent kilder:
  - [ ] U-Boot: `git clone https://source.denx.de/u-boot/u-boot` (har **geekbox_defconfig** — verificeret)
  - [ ] Kernel: seneste LTS fra kernel.org (`rk3368-geekbox.dts` er i mainline — verificeret)
  - [ ] rkbin: `git clone https://github.com/rockchip-linux/rkbin` — indeholder RK3368-blobs: `rk3368_ddr_600MHz_v2.06.bin`, `rk3368_miniloader_v2.68.bin`, `rk3368_bl31_v1.91.bin`, `rk3368_bl32_v0.10.bin`, `rk3368_usbplug_v2.68.bin` (alle verificeret til stede)

## Fase 2 — U-Boot på SD-kort

- [ ] Byg U-Boot: `make geekbox_defconfig && make CROSS_COMPILE=aarch64-linux-gnu-`
- [ ] Beslut boot-kæde: (a) vendor-kæde: rkbin miniloader + mainline U-Boot som bootloader, eller (b) fuld mainline: U-Boot TPL (DDR-init kræver rkbin ddr-blob) + SPL + U-Boot proper + bl31/bl32 fra rkbin
- [ ] Skriv til SD (u-boot `idbloader.img` på offset 32KB, `u-boot.itb` på offset 8MB — standard Rockchip-layout)
- [ ] Test på seriel konsol: U-Boot-prompt fremme? (Første milepæl — alt efter dette er "almindelig" kernel-arbejde)

## Fase 3 — Mainline kernel, minimal boot

- [ ] Byg LTS-kernel: `make defconfig` (arm64) + tjek at `ARCH_ROCKCHIP`/RK3368-relaterede drivers er med; byg `rk3368-geekbox.dtb`
- [ ] Minimal rootfs på SD-partition 2: Debian arm64 via `debootstrap --arch=arm64` (eller busybox til allerførste test)
- [ ] Boot argumenter: `console=ttyS2,115200 root=/dev/mmcblk1p2 rw` (verificér enhedsnavn — SD vs eMMC nummerering)
- [ ] Milepæl: login-prompt på seriel konsol fra mainline kernel

## Fase 4 — Netværk og brugbar server

- [ ] Ethernet op (GMAC er i dts) → DHCP → `apt` virker
- [ ] SSH-server installeret — herfra kan arbejdet ske uden seriel adapter
- [ ] Fyldende userspace: Debian stable arm64 (anbefalet — mindst besvær på gammel hardware), eller Ubuntu Server arm64
- [ ] Tjek eMMC-adgang fra mainline (`mmc0` er i dts) — forberedelse til fase 7

## Fase 5 — Desktop (kun hvis HDMI lykkes, se fase 7)

- [ ] `lubuntu-desktop` eller lettere: `lxqt`/`xfce4` oven på basen
- [ ] Forvent software-rendering (llvmpipe) — PowerVR G6110 har ingen mainline-driver; på 8×Cortex-A53 bliver det sløvt. Overvej om desktop overhovedet er formålet, eller om boksen er bedre som headless server

## Fase 6 — WiFi (stretch)

- [ ] AP6354 = Broadcom BCM4354-baseret, SDIO: kræver at sdio-controller aktiveres i dts + `brcmfmac` firmware og nvram — udtræk fra vendor-imagets `/system/etc/firmware` (update.img kan mountes/udpakkes)
- [ ] Bluetooth via `brcmfmac`/btbcm tilsvarende

## Fase 7 — HDMI (stretch, research-tungt)

- [ ] Undersøg mainline-status for RK3368 VOP + DW HDMI (`drivers/gpu/drm/rockchip`, `drivers/gpu/drm/bridge/synopsys/dw-hdmi.c`) — rk3368.dtsi har muligvis noderne, men GeekBox-dts aktiverer dem ikke; find ud af hvorfor (manglende driver? uprøvet?)
- [ ] Tilføj `&hdmi`/`&vop` (+ clock/phy-opsætning) til en lokal dts-overlay og test
- [ ] Fallback hvis desktop er et must: behold vendor-kernel og opgradér userspace forsigtigt (Bemærk: moderne systemd kræver kernel ≥ ~4.15; på 3.10 ender man med Debian jessie/stretch-æra userspace — begrænset værdi)

## Fase 8 — Skriv til eMMC (frivilligt, når SD-opsætningen er bevist)

- [ ] Kopier boot-kæde + rootfs fra SD til eMMC (dd / rkdeveloptool wl)
- [ ] Behold SD som redningsmedie

## Gendannelse (altid åben)

Mask ROM kan ikke overskrives. Uanset hvad der går galt: sæt boksen i Mask ROM-tilstand og flash
`update.img` igen med `upgrade_tool` v1.23 — se README.md, fremgangsmåde + fejlfinding.
