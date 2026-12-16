# GeekBox (RK3368) + Linux + Subway Surfers WebGL — overblik

> Oprettet 6. sep 2026 som samlet indgang til projektets mange elementer.
> Læs først: [README.md](README.md) (formål/flash), den aktuelle handover i
> `TODO.md`, `docs/log/2026-12-17-base-image-kernel.md`,
> `docs/log/2026-12-16-flash-ny-boks.md`,
> `docs/log/2026-11-26-god-boks-wifi.md`,
> `docs/log/2026-11-25-flash-naeste-boks.md`,
> `docs/log/2026-11-08-stability.md` (stabilitet),
> `docs/log/2026-11-07-firefox-fast-play.md` (fast-play og lyd),
> `docs/log/2026-11-05-firefox-fps.md` (Firefox/FPS),
> `docs/log/2026-08-27-cyan-scene-handover.md` (opgavebaggrund) og
> `docs/log/2026-08-26-gralloc-lock-spor.md` (beslutningslog).

### Status 17. dec 2026 (ny boks stabil og nyt base-image)

Den nye boks på `192.168.0.189` er provisioneret med den fulde 262 MB
`system.img` og kører den genbyggede `wifi-retry-edidfix`-kernel
(`3.10.0 #1 SMP PREEMPT Wed Dec 16 23:34:56 CET 2026`, GCC 12.4). EDID-læsningen
fejler fortsat tre gange ved boot, men den rettede driver vælger HDMI-fallback
(`EDID error, assume sink as HDMI` → `sucess output HDMI`), og skærmen er stabil
uden vibrationer. WebGL, `FAST-PLAY KLAR: 960x540`, lyd, tid/NTP, stabil MAC og
Ethernet er verificeret; brugeren har bekræftet synligt og spillbart spil, lyd
og input.

Manglende udev-regler, `tty`-gruppe og en forældet IMGegl-bind-mount blev rettet
undervejs. Base-image-flowet er nu integreret: `09_make_emmc_img.sh` indbygger
`wifi-retry-edidfix` via `repack_rkfw.py`, og det færdige
`devuan/update_devuan.img` (1.522.158.040 byte, SHA-256 `f5a01e26...`) er bygget
og verificeret. Næste skridt er at flashe det på en valgt boks og køre
accepttesten; reflash af `192.168.0.189` rydder dens rootfs og kræver ny
provisionering. Detaljer:
`docs/log/2026-12-17-base-image-kernel.md` og
`docs/log/2026-12-16-flash-ny-boks.md`.

De følgende ældre statusafsnit er historik.

### Status 26. nov 2026 (flash, GPU-runtime og WiFi) — historisk

Den gode boks kører en WiFi-retry-kernel, har været gennem to kolde starter
med `wlan0` på `192.168.0.188`, og Subway Surfers starter fra
skrivebordsikonet. Kernelændringen hæver bcmdhd-timeouten fra 2 til 5
sekunder og giver en ekstra retry-runde.

Den nye boks er `192.168.0.189` over Ethernet. Clone3-kernen er flashet, men
WebGL giver fortsat `WEBGL_EXHAUSTED_DRIVERS`, fordi den foreløbigt bruger
`vendor_root`s 198 MB `system.img`. Kildens fulde 262 MB runtime og
Hybris-biblioteker er cachet og hash-verificeret; den opdaterede offline
provisioning er næste skridt.

Efter et kabeludtræk blev en død `eth0`-defaultrute stående og blokerede
WiFi-ruten. `myinit` har fået en link-watchdog, og `/etc/hosts` får en lokal
`geekbox`-mapping. Den kørende boks' endelige rute/DNS-status skal
verificeres i næste session.

### Status 17. sep 2026 (fps-sporet)

**Opdateret 19. sep 2026 (SLUTSTATUS):** spillet er **spilbart igen** —
brugeren spillede 19. sep og satte det på pause, og spilområdet forblev synligt
hele tiden. Opskriften er den samme som 8. sep: proxy **vnext12 `dcc0a68f`**
(den TUNGE) + alpha-shim via BiDi-preload + `CYAN_DEPTHCLEAR=1`.
**Brug ikke `CYAN_LIGHT=1` når spillet skal ses** — uden de løbende readbacks
frøser præsentationen (0,2 skærm-opdateringer/s mod 1,5). Målt 19. sep på en
triviel side: tung vnext12 = 1,5/s, light = 0,2/s, Firefox uden hybris/EGL =
3,2/s — **NB (20. sep): disse tre tal er målt med 200 ms poll på en
flyt-boks-side og er derfor ikke rater, kun relative signaler (fælde 49);
"light frøser" er stadig gyldig som driftsregel.** Fps er stadig ~2,6 og er det
åbne spor; se "God start"-prompten i `TODO.md`.

**Opdateret 19. sep 2026 ~22:25 (fps-sporet, målt i spillet):** spillet kører
**2,4-2,6 fps** og skærmen opdaterer 2,4-2,6 gange/s (den følger spillet).
Af de ~400 ms pr. frame er kun **~10 ms draw-kald** (~250-280 GL-kald/frame;
driveren alene = 0,099 ms/kald, proxyens egne kald oveni = 0,004 ms/kald) og
23-48 ms spillets egen JS — resten ligger uden for spillet. Bevis: en triviel
CSS-side uden WebGL giver kun **1,1 skærm-opdateringer/s og 5,6 rAF/s** i samme
opsætning. **Loftet er altså browserens compositing/præsentation på denne
stak, ikke spillet, proxyen eller driverens kald-pris.** De tidligere
"~2.000-2.700 kald pr. frame" var en JS-tællerfejl (~8x, rettet).
Display-dansen kan nu slås fra (`SHIM_NO_DISPLAY_DANCE=1 SHIM_NO_CHVT=1` i
`system_shim.c`), så målinger ikke længere fryser X (fælde 47); 720p via
`/sys/class/display/HDMI/mode` alene ødelagde billedet (fælde 48). Detaljer:
`docs/log/2026-09-19-cyan-fps.md`.

**Opdateret 20. sep 2026 ~23:00 (areal-testen kørt):** loftet er
**arealbestemt præsentation**. Målt med en kontrolside der gentegner hele
vinduet hver frame (`raf_test_full.html`, poll hver 20 ms, så hver præsenteret
frame ændrer alle blokke): **1920x1054 = 2,4 skærm-opdateringer/s** mod
**1000x600 = 10,3/s** — 4,4x for 3,4x areal, dvs. ~0,2 µs pr. pixel og
~5-6 Mpx/s gennem software-præsentationen. rAF-linjen viste samme tal, så hver
frame når skærmen. **Spillets 2,4-2,6 fps ved 1080p er derfor
præsentationsloftet (~430 ms/frame), ikke spillet.** Forventet gevinst: 720p
(0,92 Mpx) ~2,2x → ~5 fps; et 1000x600-vindue ~3,4x → ~10 fps.
Tre målefælder blev fundet og rettet undervejs (fælde 49-51): `fb_fps` med
200 ms poll kan ikke måle over ~2-5/s (og den gamle flyt-boks-side målte
opholdstid, ikke rate); `x_focus` blev **aldrig** kørt (`runuser -u kristian`
mod en 0700-`/root` → Permission denied); og et maksimeret vindue kan ikke
skaleres med `XMoveResizeWindow` — størrelsen skal sættes i profilens
`xulstore.json` før start. **17. sep-konklusionen "et mindre vindue hjalp
ikke" er derfor ugyldig.** Detaljer: `docs/log/2026-09-20-cyan-fps.md`.

**Opdateret 25. sep 2026 (bredere analyse: loftet ligger i Firefox'
kompositor):** spillet er målt i tre vinduesstørrelser samme dag — 1920x1054
(tab-crash under kørslen; 19.-20. sep 2,4-2,6/s), 1280x720 (**1,8-1,9/s**,
2 kørsler) og 640x360 (**4,2-4,8/s**). En kontrolside i 1280x720-vinduet gav
6,0/s, så areal-modellen holder for browserens grundflade — men ikke for
spillet, hvis canvas (836x470 i 720p-vinduet, 640x360 i det lille) ikke følger
vinduet monotont. **De nederste lag er målt og er hurtige:** `memcpy` til
`/dev/fb0` tager 3,1 ms for et helt 1080p-frame (1.285 MB/s), X's egen
`XPutImage`-vej 11,4 ms/frame (87,8 fps), og CPU'en ramper 312 -> 1200/1296
MHz under last. Firefox leverer alligevel kun 2,4/s og logger `Over max
pending transaction limit when trying to paint, skipping` — altså er
**browserens kompositor (Basic/software; WebRender er slået fra) flaskehalsen**,
~30-40x langsommere end platformen under den. Afvist ved måling: manglende
write-combining/uncached fb, langsom X-fbdev-vej, compositing manager,
ARGB-konvertering (vinduet er depth 16) og DVFS. 4.4-kernel-sporet er
revurderet: KMS/page-flip løser ikke dette loft (fb/X-vejen er allerede
hurtig); den reelle grund til Spor B er DDK 1.8 (bedre GL-driver til
WebRender/GPU-vejen). Prioriterede nye spor (S1 skift Firefox' kompositor-vej,
S2 profilér kompositoren, S3 canvas-nedskalering via preload, S4 systemhåndtag)
står i **`docs/grafik/fps-analysen-2026-09-25.md`**; dagens målinger i
`docs/log/2026-09-25-cyan-fps.md`.

**Opdateret 25. sep 2026 ~22:10 (S1 kørt — kompositor-vejen er en blindgyde):**
de fire/fem kompositor-varianter blev målt samme aften (kontrolside + spil,
1080p, `POLL=20`) med `devuan/gpu/eglplatform_x11/s1_variants.sh` og
`s1_prefs/V1-V5.user.js`:

| Vej | Kontrolside | Spil (1080p) |
|---|---|---|
| V1 baseline (WebRender fra, software) | 2,6/s | 0,8-1,0 fps |
| V2 SWGL (`webrender.software=true`) | 2,2/s | 0,8-0,9 fps |
| V3 WebRender på GPU | 0,9/s + dødt GPU-barn | ikke kørt |
| V4 software uden GPU-proces | 2,0/s | 0,6-0,9 fps |
| V5 som V3 uden GPU-proces | 1,0/s + sort chrome | ikke kørt |

**Ingen gevinst:** software-vejene ligger inden for støj omkring baselinen, og
WebRender-på-GPU (V3/V5) dør med `DeviceReset DRIVER_ERROR ::WR_POST_UPDATE`
hvorefter browserens chrome aldrig bliver malet (sort skærm med et farvet
felt); livlinen er `service nodm restart`. Dermed er kompositor-vejen udelukket,
og sporet går videre til **S2 (profilering)** og **S3 (canvas-nedskalering)**.
NB: dagens 1080p-spilkørsler ligger på ~1 fps mod 2,4-2,6 19.-20. sep (årsagen
er ikke målt, og `service nodm restart` hjalp ikke); `MOZ_LOG`-modulerne
Compositor/LayerManager/WebRender er tavse i denne build, så vælg vej efter
proces-snapshot i stedet. Fælder: `docs/faeller.md` 53-56.

**Opdateret 25. sep 2026 ~22:35 (strøm-cyklus + ren baseline):** boksen blev
lukket pænt ned og strøm-cyklet for at udelukke driver-/SoC-tilstand efter
S1's GPU-forsøg. Bring-up gik rent med det nye
`devuan/gpu/eglplatform_x11/bringup_after_power.sh` (GPU 1.5@3830101,
bindapi-lap, kontrolsider, værktøjer md5 = repoet; X nu på tty7). **Ren
baseline: kontrolside 2,3/s (uændret mod 2,4/s 20. sep), spil ~0,85 fps.**
Faldet i spillets fps (fra 2,4-2,6 19.-20. sep) overlever altså en fuld
strøm-cyklus — det er ikke driver-tilstand. Merprisen sidder i WebGL-canvas'ets
vej til kompositoren (`GFX1: RemoteTexture ready timeout`), ikke i spillets JS
(`rafwork` ~8 ms/frame, `drawms` ~9 ms/frame). Næste skridt: **S2 profilering**.

**Opdateret 25. sep 2026 ~23:05 (netværksfejl + play-test):** boksen fik efter
genstarten en forkert default-rute (myinit's statiske nødnet `192.168.1.50` +
`default via 192.168.1.254`, mens DHCP-adressen var `192.168.0.171`) → ingen DNS
og ingen internet, spillet svarede "Game failed to load due to network
problems", og uret blev stående på 2013. Rettet i drift og i `myinit.sh`
(fallback-ruten får nu `metric 100`), og den rettede fil er lagt på boksen.
Netværket var dog **ikke** fps-årsagen: med fungerende net måler spillet stadig
~0,9 fps, og en play-test med brugeren midt i kørslen gav et helt fladt
rAF-forløb (8-10/10s før og efter). GPU/readback er også uændret
(`readback_probe`: 33,5 ms @836x470, 171,7 ms @1080p). Tilbage som
hovedmistanke: canvas→kompositor-overdragelsen, bl.a. fordi spillets canvas i
dag er 1031x580 mod 836x470 i 8. sep-referencen. Næste: **S3 + S2**.

**Opdateret 25. sep 2026 ~23:50 (S2 kørt — loftet er frame-planlægningen):**
Gecko-profileren kom til at virke (den dumper kun ved en *pæn* lukning, og den
BiDi-session preload-klienten holder blokerer den — se fælder 58-59). Profil
over ~150 s med spillet: **alle Firefox-tråde venter** — indholdsprocessens
`GeckoMain` 86,7 % i `PollWrapper`, parent-`GeckoMain` 64,7 % i `PollWrapper`,
`Compositor` 98,2 % i `ThreadEventQueue::GetEvent::Wait`, `CanvasRenderer`
68,9 % samme vent; kun ~145 ms main-tråds-CPU pr. frame. **Loftet er altså
frame-planlægningen (~1 Hz), ikke CPU, GPU eller compositing-arbejde.**
Profilen ligger på boksen (`/root/prof_S2_20260925.json`) og på laptoppen
(`/tmp/prof_S2_20260925.json`); værktøj: `prof_top.py`. Næste: hvorfor kører
refresh-driveren ~1 Hz (throttling/transaction-confirmation)?

**Opdateret 26. sep 2026 ~00:20 (markers + handover):** profilen indeholder
Firefox' egne målepunkter, og de indsnævrer spørgsmålet: **vsync ~12/s,
`RefreshDriverTick` ~2,5/s, `SkippedComposite` ~0,7/s — men spillets rAF kun
~0,9/s.** Altså ligger tabet mellem tick og færdig paint/transaction, ikke i
vsync og ikke i CPU. De tre aftalte næste forsøg er (1) `layout.frame_rate`
fastsat, (2) kort `MOZ_LOG=nsRefreshDriver:5`-kørsel med tidsstempler
(tick → "Completed transaction id N"), (3) S3-canvas-halvering. De står med
kommandoer i handover-prompten i `TODO.md`, og hele sessionen er dokumenteret i
`docs/log/2026-09-25-cyan-fps.md` (fælder 53-59).

**Opdateret 30. sep 2026 ~02:10 (Chromium-sporet prøvet, branch
`chromium-fps`):** Chromium 150 er installeret og prøvet som alternativ til
Firefox. Den foreslåede `--use-gl=egl`-kommando er en blindgyde — Chromium 150
tillader kun `--use-gl=angle`. Hardware-ANGLE mod hybris-EGL fejler på
`No suitable EGL configs found` (`gles-egl`) eller `EGL_NOT_INITIALIZED`
(`gl-egl`), og WebGL-konteksten bliver derefter `lost` (37442). SwiftShader
giver WebGL 2.0 på en simpel testside, og spillets motor kører (lyd, rAF ~45/s
efter klik), men spil-canvas'ets kontekst går tabt, GPU-processen falder tilbage
til `--use-gl=disabled`, og skærmen opdaterer kun ~5,7 gange/s. uBlock Origin
1.67 er MV2 og kan ikke indlæses i Chromium 150; en MV3-adblocker er nødvendig
for en fair sammenligning. **Gennembrud ~02:40:** EGL-proxyen filtrerer nu
configs, matcher/aliaser `EGL_CONFIG_ID` og rapporterer X-visual `0x21`;
Chromium holder GPU-processen på `--use-gl=angle --use-angle=gles-egl`,
WebGL-testen giver `WebGL 2.0`, og Poki-spillet loades uden
`GPU process exited`. **Status 1. okt 2026:** rå mmap-dump af fb0 afkræfter
regnbuen — billedet er 100 % skarpt, og Subway Surfers-intrologoet vises
korrekt. Årsagen til at spillet frøs på intrografikken er fundet: Chromiums
GPU-watchdog dræbte GPU-processen under tung load (`gpu-watchdog-crashed-in-gpu-init`,
exit 512), hvorefter WebGL gik tabt og Chromium faldt tilbage til `--use-gl=disabled`.
**Status 2. okt 2026 ~00:30 (ren kørsel, Codex):** boksen var genstartet (ny IP
192.168.0.103, ur 2013, `pvrsrvkm` ikke indlæst, bindapi-lap væk, efterladt
SwiftShader-Chromium på 310 % CPU), men EGL-lappen i `/opt/hybris` (`2d66a43c`) var
intakt, så `bringup_after_power.sh` blev IKKE kørt; ur, `pvrsrvkm`, `gpu_up.sh` og
bindapi-lappen blev lagt på i hånden. Ren Chromium-kørsel uden `--v=1`/trace på
`--use-gl=angle --use-angle=gles-egl` + software-compositing + `--disable-gpu-watchdog`:
**0 `GPU process exited`, 0 watchdog, 0 `CONTEXT_LOST`**, spillet ("Subway Surfers
Web") loadet med WebGL 2.0 på `ANGLE (…, PowerVR Rogue G6110, OpenGL ES 3.1)`, rAF
3,0-3,6/s og skærmen 5,2 opdateringer/s. En farvetest (CSS-bånd + statisk
WebGL-canvas) læst tilbage fra fb0 afkræfter format-/stride-fejl i presenten —
"regnbuen" var en anden frame af en animeret testside. Næste skridt: brugerens
visuelle bekræftelse af om spillet er spilbart efter klik, derefter fps-loftet
(720p/mindre vindue), MV3-adblocker og integration af EGL-lappen i
`bringup_after_power.sh`. **Fund 2. okt ~00:45:** det "frosne" spilbillede
(logo der hænger, vand i forgrunden, dreng/skinner væk) skyldtes
`--enable-zero-copy`: fb0's canvas-rektangel stod stille i 12 s, mens Chromiums
egen gengivelse ændrede sig ved hvert CDP-screenshot. Uden flaget opdaterer
fb0's canvas-område hvert par sekunder — flaget er nu slået fra som standard i
`start_chromium_probe.sh`. **Boksen blev slukket af brugeren 00:50** (anden
maskine skulle testes), så gameplay efter zero-copy-fravalget er ikke bekræftet;
næste session skal tænde boksen og gentage kørslen (bring-up uden
`bringup_after_power.sh`). Detaljer: `docs/log/2026-10-01-chromium-fps.md`.

**Opdateret 6. okt 2026 ~19:15 (Chromium-sporet):** boksen blev tændt og bragt
op uden `bringup_after_power.sh` (192.168.0.103). To fund: (1) 2. okt-rettelsen
var ufuldstændig — scriptet havde stadig en hårdkodet `--enable-zero-copy`, så
zero-copy var aldrig slået fra; linjen er nu fjernet. (2) To rene kørsler med
frisk profil endte begge i "Aw, Snap!": først et PVR/RGX-firmware-fault
(`BIF0 - FAULT` + `Guilty Lockup`) efterfulgt af SIGSEGV i rendereren, derefter
et renderer-abort fra glibc's `stack smashing detected` (SIGABRT) under spillets
asset-load — samme renderer begge gange. Chromium-vejen er altså blokeret af et
renderer-crash, ikke (kun) af zero-copy eller fps. Detaljer:
`docs/log/2026-10-06-chromium-fps.md`.

**Opdateret 6. okt 2026 ~21:55 (Chromium-sporet, rodårsag):** crashene er
**V8, Chromiums JS-motor**. Crashpad-dumperne blev symboliseret via Debians
debuginfod (build-id `f0e2662b…`): fejlene ligger i V8's GC-markering
(`ConcurrentMarking::RunMajor`, `UnifiedHeapMarkingVisitorBase::Visit`), i
Maglev-JIT-kompileren og som glibc `stack smashing detected` i en
renderer-worker-tråd. Fire isolationskørsler (annonceblokering, ingen samtidig
markering/parallel markering, ingen V8-baggrundstråde, ingen JIT) crashede alle
igen, og spillet *renderer* fint (grønt Subway Surfers-billede på fb0) indtil
JS-motoren dør. GPU-stakken er ikke årsagen — kun den første kørsel havde et
PVR-fault. Åbent: hardware vs. software (samme kørsel på boks 2), ellers
parkér Chromium-sporet og brug Firefox-vejen (spilbar, 2,6 fps).

**Opdateret 7. okt 2026 (Chromium-sporet, to blokader):** (1) **Pokis
reklame-pause** står foran spillet: med annoncer blokeret venter siden på sin
ad-break ("We'll be back after this short break / Preparing...") og spillets JS
starter aldrig; uden blocker loader annoncen og spillet starter nogle gange —
og så crasher rendereren. uBlock Origin **Lite** (MV3, 2026.1006.1931) er
installeret i `/home/kristian/ublock-origin-lite` og virker (annonce-iframes
væk), men "complete"-mode med scriptlets kræver et fysisk klik i dens UI.
Spillet kan ikke loades uden om Poki-siden (games.poki.com: "has moved";
gdn.poki.com: Cloudflare-blokering). (2) **Renderer-crashet er V8's
hukommelseshåndtering** og sker uanset annoncer, CPU-frekvens (1,2 GHz og
816 MHz), `--no-concurrent-marking`, `--single-threaded` og `--jitless`.
**Termik-hypotesen er afklaret:** boksens selv-nedlukning er kernens eget
`orderly_poweroff(true)` ved `hw-shut-temp = 120 °C` (fra DTB'en) under
alle-kerner-last; fuld last tog den udregnede temperatur fra 42 til 104 °C på
8 sekunder, mens den ved låst 816 MHz stabiliserer på 77 °C. Formlen bruger
CPU-regulatorens spænding, så en del af udsvinget er et DVFS-artefakt. Detaljer
og kommandoer: `docs/log/2026-10-06-chromium-fps.md`.

**Opdateret 4. nov 2026 (Chromium-sporet, depth og JIT):** uBOL Complete virker,
og spillet kan starte gameplay med lyd og stigende score. Startklik udløser
fortsat Pokis `commercialBreak()`, men det stopper ikke forløbet. Den manglende
3D-verden er bekræftet som depth-state:
med depth-test slået fra blev togvogne, skinner og bygninger synlige. En
`glClearBufferfv(GL_DEPTH)`-test renderede Halloween-banen korrekt, men
GPU-processen gik senere i `D`-tilstand, så metoden er ikke stabil nok.
gdb fangede en SIGSEGV i V8 Maglev (`TaggedEqual::GenerateCode`);
`--no-maglev` og `--jitless` crashede også med andre signaturer. Den kendte
gode EGL-proxy gendannes efter testene. Næste skridt er Poki-preload uden
ad-break, stabil depth-clear og ny gdb-kørsel. **4. nov ~18:03 blev Chromium
parkeret midlertidigt:** lyd/logik kan køre, men 3D-verdenen mangler, den
native clearBuffer-fix giver GPU-wedge, og separate Maglev-/JITless-crashes
består. Den bekræftede Firefox-vej er igen aktiv: et skærmdump under gameplay
viste drengen, skinnerne, togvognene og Halloween-scenen. Kriterierne for at
genoptage Chromium står i notatet. Detaljer:
`docs/log/2026-11-04-chromium-fps.md`.

**Opdateret 4. nov 2026 ~18:15 (Firefox/FPS er aktivt spor):** Firefox vnext12
`dcc0a68f` + alpha-shim via BiDi + `CYAN_DEPTHCLEAR=1` er igen den spillbare
vej på branch `firefox-fps-tuning`, oprettet fra `trunk` efter
`chromium-fps` blev merget ind. Brugeren har bekræftet gameplay med dreng,
banen, lyd og input. En kort
måling i en igangværende session gav 0,6 skærm-opdateringer/s, men er ikke en
ren baseline; temperaturen var 107 °C under load og 89 °C efter målingen.
Næste arbejde er FPS: frisk baseline, `layout.frame_rate=30`,
`MOZ_LOG=nsRefreshDriver:5` og derefter canvas-nedskalering. Chromium bevares
som parkeret research-spor. Testkørslen er lukket ved sessionsslut; næste
session starter uden Firefox/BiDi/Chromium. Detaljer og startkommandoer:
`docs/log/2026-11-04-firefox-fps.md`.

**Opdateret 5. nov 2026 ~00:40 (Firefox/FPS-målinger):** Ren
gameplay-baseline er **1,4 skærm-opdateringer/s og 1,3-1,4 rAF/s**.
`layout.frame_rate=30` gav 1,3/s og hjalp ikke. Tidsstemplet
`nsRefreshDriver`-log viser cirka 18 ticks/s, men pending-grænsen er hardcoded
til 2: en transaction tager median **1,398 s** i spilprocessen og **1,183 s**
i parent-processen, så der kun bliver cirka 1,35 færdige transactions/s.
`layout.throttle_in_process_iframes=false` hjalp heller ikke. Almindelig
S3-canvas-halvering fryser spillet under load; live-halvering efter stabil
gameplay virker, men giver også kun 1,3/s. Næste spørgsmål er hvor i
compositor-/IPC-rundturen de cirka 1,2-1,4 s forsvinder. Detaljer og beviser:
`docs/log/2026-11-05-firefox-fps.md`.

**Opdateret 5. nov 2026 ~01:33 (transaction reproduceret + runtime-profil):**
Fem hundrede og femoghalvfjerds transaction-par i spilprocessen gav p50
**1,239 s** og p90 **1,418 s**; parent-processen gav p50 0,997 s.
Compositor-parenten frigiver først transaction-id'en med `DidComposite`.
Shutdown-dumpet af Gecko-profilen crashede i pthread-mutex og blev afkortet,
men `SIGUSR2` kan dumpe en komplet profil til
`/home/kristian/Downloads/profile_0_<pid>.json`, mens Firefox kører. En ny
spilkørsel med 5 ms sampling er derfor startet uden at være afhængig af en
pæn shutdown. Detaljer og crashbeviser: `docs/log/2026-11-05-firefox-fps.md`.

**Opdateret 5. nov 2026 ~01:50 (Renderer-tråden er flaskehalsen):** Den
komplette runtime-profil viser p50 0,699 s mellem spillets rAF-cyklusser.
`CONTENT_FRAME_TIME` er p50 1,294 s, men content-paint er kun 66 ms og vsync
er stabil ved 30 Hz. Renderer-tråden har 364 composites over 500 ms med
p50 652 ms og næsten ingen tomgangssamples; 333 composites blev sprunget over
med `Too many pending frames`. Næste måling bruger Firefox' egen
slow-frame-statistik for at opdele transaction, full paint, upload, render og
composite. Detaljer: `docs/log/2026-11-05-firefox-fps.md`.

**Opdateret 5. nov 2026 ~02:05 (softwarekompositor + lille vindue):**
`about:support` viser `Compositing: WebRender (Software)`.
`layers.acceleration.disabled=true` blokerer hardwarekompositoren, mens WebGL
fortsat kører på PowerVR via hybris. I et 640x360-vindue steg skærmen til
**5,0 opdateringer/s** og spillets rAF til **40-41/10 s (ca. 4,0 fps)** mod
1,4/s ved 1080p; brugeren bekræftede, at det føles markant bedre. 960x540
testes som mulig mellemvej.

**Opdateret 5. nov 2026 ~02:18 (vinduesstørrelse er den virksomme løftestang):**
Softwarekompositoren skalerer med fladen. 640x360 gav 5,0
skærm-opdateringer/s og cirka 4,0 rAF/s; 960x540 gav 3,2/s og 37-44 rAF/10 s,
altså næsten samme spilfart med en større flade. SWGL med
`gfx.webrender.software.opengl=true` gav kun 2,2/s og er rullet tilbage.
Displayet har kun 1920x1080-mode, så der er ingen automatisk TV-opskalering af
et mindre framebuffer. Næste valg er en dedikeret 960x540- eller
640x360-spilstørrelse.

**Opdateret 7. nov 2026 ~23:05 (fast-play-launcher):**
`devuan/gpu/eglplatform_x11/play_fast_game.sh` er implementeret og teknisk
smoke-testet ved 960x540. Den bruger den kendte vnext12-opsætning,
`CYAN_DEPTHCLEAR=1` og minimal BiDi-preload, patcher `xulstore.json` før
start, verificerer renderfladen og WebGL samt efterlader Firefox kørende.
`user.js` er uændret. Firefox står nu på `PRESS TO PLAY`; næste skridt er
brugerens fysiske accepttest. Hvis 960x540 accepteres, er den standard;
`WIN="640 360"` er den hurtige variant. Detaljer:
`docs/log/2026-11-07-firefox-fast-play.md`.

**Opdateret 7. nov 2026 ~23:11 (content-crash under første spiltest):**
Den første fysiske kørsel fik et kort forsvindende spilområde, som kom
tilbage, og derefter crashede Web Content med `SIGSEGV / SEGV_MAPERR` på
adresse `0x6` i `libxul.so` (`libxul+0x32f45f4`). Firefox-parenten og X
fortsatte; der var ingen `CTXLOST`, GPU-fault eller DeviceReset. Minidump og
logs er arkiveret i `/root/crash_fastplay_20261107_2305/`. Spillet er
genstartet rent i 960x540, og næste skridt er at afgøre om crashet gentages.

**Opdateret 7. nov 2026 ~23:43 (stabil 960x540 + lydfix):**
En efterfølgende fysisk test varede cirka fem minutter uden crash, og
spilområdet forblev synligt; 960x540 er derfor standard. Manglende lyd skyldtes
en PulseAudio-server autospawnet uden `/opt/alsa-da`, hvilket gav `auto_null`.
`ensure_audio.sh` genstarter nu kun lydstakken, når det er nødvendigt, og
`play_fast_game.sh` kalder den før Firefox. Testtonen kørte gennem
`alsa_output.dmixer` med et aktivt sink-input. Brugeren bekræftede derefter,
at lyden er tilbage. Fast-play- og lydarbejdet er dermed afsluttet;
960x540 er standard. Det tidligere minidump er fortsat arkiveret.

**Opdateret 12. nov 2026 ~20:35 (fence-fd-lækagen løst; femtimers test bestået):**
Den gentagne tab-crash efter cirka 20-22 minutter blev ført tilbage til
`X11NativeWindow::queueBuffer()` i `eglplatform_x11.cpp`: modtageren af hver
præsenteret frame lukkede ikke den medfølgende `sync_fence`-fd. Firefox
parenten nåede 4091/4096 descriptors, heraf 3968 sync-fences. Efter fixet
kørte en fem timer lang test med `Web Content` intakt, ingen tab-crash og kun
3-4 sync-fences. Brugeren spillede med flere pauser, og Firefox kørte fortsat
efter næsten seks timer. Den tidligere enkeltstående
`threaded-ml`-segmentation efter cirka fire timer blev ikke reproduceret.
Stabilitetssporet er bestået for det praktiske spilflow. Logs fra den beståede
test ligger i `/root/stability_success_20261112/`; detaljer og kandidatspor
står i `docs/log/2026-11-12-stability.md`.

UI-/viewport-fejlen er løst ved at fokusere spil-iframen efter
cookie-overlayet og forhindre utilsigtet sidescroll. Bring-up-flowet er
implementeret og bestået gennem genstart med skrivebordsikon og afgrænset
sudo-regel. FPS-profilering er nu aktivt med en profileret 960x540-baseline
som første skridt. Profilen udpegede RGB565-konverteringen i
`X11NativeWindow::present()`; NEON, genbrugt buffer og fire
konverteringstråde har øget skærmraten ved 960x540 fra cirka 3,2 til 6,5
opdateringer/s med måling og 5,9/s uden måleoverhead. 640x360 gav kun 5,2/s
og krævede scroll, så 960x540 er fortsat standard. Canvas 0,75 gav 7,5/s;
canvas 0,5 blev tydeligt pixeleret og gav 6,2-6,6/s. Frisk 0,75-test gav
8,5/s og 77-87 rAF/10 s. Automatisk 0,75 efter 20 sekunders stabilt canvas
er nu standard og giver 8,0/s samt 69-79 rAF/10 s; `CYAN_CANVAS_LIVE_SCALE=1`
giver fuld canvas.

Næste milepæl er at gøre POC'en genbrugelig: fælles GPU/X11-platform,
Firefox/WebGL-runner og versionsstyret spilprofil. Subway skal køre uændret
gennem sin profil, derefter valideres en lokal WebGL-test, et andet WebGL-spil
og en native 3D-opgave. Yderligere Subway-specifik FPS-tuning er ikke næste
skridt.

**Opdateret 8. nov 2026 ~00:10 (stabilitet er aktivt spor):**
En længere spilkørsel crashede efter cirka 20 minutter, mens spillet var
pauset. Firefox-parenten blev efterladt uden content-process og spandt i en
poll-løkke med høj CPU; et nyt minidump blev ikke skrevet. En gammel
WebExtensions-helper fra en tidligere kørsel levede samtidig som orphan med
høj CPU. `kill_firefox.sh` stopper nu alle Firefox- og helperprocesser og er
testet på boksen. Stabilitet, brugervenlighed, dybere FPS og accept af
nuværende baseline er dokumenteret som kandidatspor i
`docs/log/2026-11-08-stability.md`. Mønter og bogstaver vises desuden ofte som
gullige, halvgennemsigtige skyer; det er et separat renderingsspor.

**Opdateret 8. nov 2026 ~00:38 (crash reproduceret):**
Også den anden længere test crashede efter cirka 22 minutter og den anden
pause; den første pause efter cirka 10 minutter var stabil. `Web Content`
forsvandt, mens Firefox-parenten fortsatte. Loggen viser IPC-kanalbrud og
`CompositorBridgeChild receives IPC close with reason=AbnormalShutdown`, men
der kom hverken minidump, GPU-fault eller OOM-linje. Parentens gdb-stack
viser fortsat mange tråde med main-tråden i `poll()`. Logs og stack er
arkiveret i `/root/crash_fastplay_20261108_0035/`. Stabilitetsmonitoren blev
rettet, fordi den oprindeligt talte WebExtensions som spil-content.

- **Spillet renderer stadig korrekt** (vnext12 `dcc0a68f` + alpha-shim +
  `CYAN_DEPTHCLEAR=1`). Draw-kaldene er ikke loftet: driveren alene koster
  0,099 ms/kald og spillet ~250-280 kald/frame = ~10 ms/frame; proxyens egne
  kald +0,004 ms/kald. (De gamle "~2.000-2.700 kald pr. frame" var en
  JS-tællerfejl ~8x, og "mindre vindue hjalp ikke" blev målt på et vindue der
  aldrig blev mindre — se fælde 49-51.)
- **`eglSwapBuffers` kaldes ALDRIG** med software-layers → fps skal måles i
  JS-laget (rAF) eller på skærmen (`fb_fps`), ikke i GL-laget.
- **"Spilområdet forsvinder"** = browseren får ikke afleveret frames: to
  skærmdumps med et minuts mellemrum var byte-identiske mens musemarkøren
  bevægede sig fint. Se `docs/faeller.md` fælde 44 (display-dans/X-genstart)
  og 45 (fps-loftet).
- **Nye værktøjer** (i `devuan/gpu/eglplatform_x11/`): `fb_fps.c`,
  `x_focus.c`, `x_resize.c`, `depthclear_probe.c`, `readback_probe.c`,
  `drawbench_probe.c`, `cyan_fps_run.sh`, `raf_test.html`,
  `raf_test_full.html` (fuldt gentegnet kontrolside, 20. sep),
  `kill_bidi.sh`;
  `bidi_ctxloss.py` har `preloadmin` + `SHOT_AT`/`SHOT_POLL` (screenshot fra
  Firefox' egen gengivelse). `bidi_cyan.py` har desuden `CLOSE_WHEN_DONE`,
  `CYAN_CANVAS_SCALE` og live `CANVAS_SCALE_POLL`.
- **Proxy på boksen:** vnext14 `7c508108` (vnext12 + `CYAN_LIGHT`-gating +
  frame/draw-tælling). Backup af den spillbare vnext12:
  `/root/egl_proxy_dcc0a68f.so.bak`.

## Status i ét blik (8. sep 2026 aften)

- Boks 1 kører Devuan armhf på eMMC med **genbygget 3.10.79-kernel**
  (`3.10.0 #1 SMP PREEMPT Sun Sep 6 22:12:06`), GPU = PowerVR DDK
  **1.5@3830101** (GLES 3.1), WebGL i Firefox virker.
- Boks 1 genstartet 8. sep aften → IP **192.168.0.171**; bring-up efter
  strøm: ur-sync, `insmod` + `gpu_up.sh`, bindapi-lap, `/dev/sw_sync` 0666.
- **Opdateret 8. sep 21:15 (cyan-scene):** shadow-probe (vnext5-9) viste at
  verdens-draws live skriver 0 også ved umiddelbar gentagelse; DEPTH-TEST er
  porten (var-depthoff rasterserer; loading skriver med tvungen depth-clear,
  gameplay gør endnu ikke — åbent). Præsentationssymptom (spilområde forsvinder
  ved play-start) gentaget 4×; canvas bliver i DOM (836x470) men compositoren
  taber laget → poki-baggrund ses; alpha-shim-test endnu inkonklusiv. Detaljer:
  `docs/log/2026-09-08-cyan-scene.md` (checkpoints 20:30-21:15).
- **OPDATERET 8. sep ~22:00 (cyan-scene): SPILLET ER SPILBART** — vnext12
  (md5 `dcc0a68f`) = alpha-shim (BiDi-preload, attrs alpha:true bekræftet) +
  depthmask-lap + depth-clear ÉN gang pr. frame med EKSPLICIT clearDepthf(1)
  (CYAN_DEPTHCLEAR=1). Dreng/tog/bygninger i korrekt perspektiv; brune flader
  væk. Tilbage: blå glitches + lav fps (instrumentering). Opskrift og beviser:
  `docs/log/2026-09-08-cyan-scene.md` (checkpoint 21:40-22:00).
- Cyan-scene-sporet (8. sep): drawBuffers **ude** (`[COLOR_ATTACHMENT0]`),
  instanced-stien og `glMapBufferRange` virker offline; VBO/EBO-snapshots +
  matricer viser store prog7-draws **100 % i frustum**; offline-replay af
  rigtige data rasteriserer (q38 7.218 px, q37 72.945 px). Live: alle
  attrib-divisor=0, clearDepthf=1, men verdens-draws skriver stadig ingen
  fragmenter (nonsky statisk; FS har ingen discard). **live-vs-offline-
  modsigelsen er det åbne spor** → næste: shadow-draw-probe i live-proxyen.
- Præsentationssymptom (2× målt 8. sep): ved "Press to play"-start forsvinder
  spilområdet fra siden — kør næste gang med poki-fix-udvidelsen/alpha-shim.
- Proxy på boksen: **vnext12 `dcc0a68f`** (alpha-shim via BiDi-preload +
  depthmask-lap + depth-clear 1×/frame med eksplicit `clearDepthf(1)`; kræver
  env `CYAN_DEPTHCLEAR=1`). Backups i `/root/egl_proxy_*.so.bak`.

## De mange elementer — hvad er hvad

| Lag/element | Hvad det er | Hvor | Status/kommando |
|---|---|---|---|
| **Kernel 3.10** | Genbygget vendor-kernel (PVR fra, TRACING, VT, MODULES, clone3/compat, WiFi-retry; EDID-fallback i nyeste byg) | `devuan/gpu/kernelbuild/` — byg: `build_kernel.sh`; aktuel bootfil: `out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img`; historisk clone3: `out/clone3fix/ramfs-clone3fix.img` | Ny boks + base-image: `wifi-retry-edidfix`; god boks: `out/wifi-retry/...` (gyldig EDID, se §Kernen) |
| **udev/GPU-enheder** | Fem regler for `console`, `ion`, `video_state`, `pvr_sync`, `pvrsrvkm`; `kristian` i `video,tty,inet` | `devuan/gpu/udev/`, `07`, `09`, `gpu_setup.sh`, `provision_game_box.sh` | `console` root:tty 0660; resten root:video 0660 |
| **RKFW-repack** | Repakker `update.img` med ny bootfil; opdaterer offsets, størrelser, 2 KiB-blokantal, `crc32_rk` og MD5 | `devuan/repack_rkfw.py`, `devuan/crc32_rk_host.c` | Bruges automatisk af `09_make_emmc_img.sh` |
| **Android-system.img** | Vendor-/hybris-blobs (EGL/GLES/gralloc) mountes loop-ro som `/system` | myinit: `/usr/local/share/libhybris/system.img` → `/system` | Persistent pr. boot |
| **bindapi-lap** | Patcher Android-libEGL så ES-bind (`eglBindAPI`) virker; ES-config på ES2-sti | Script: `devuan/gpu/eglplatform_x11/patch_android_bindapi.sh`; patchet kopi `/root/egl_patch/libEGL.so` bind-mountet over `/system/lib/libEGL.so` | **Forsvinder ved genstart** → kør igen efter strøm (IP i scriptet skal sættes) |
| **GPU-stak (bring-up)** | logd + servicemanager + pvrsrvctl + PVR-KM-modul | `/root/pvrsrvkm_leddaz.ko`, `devuan/gpu/gpu_up.sh` | `insmod …; sh gpu_up.sh` efter hver boot |
| **sw_sync-fix** | `/dev/sw_sync` 0666 (gralloc-lock EINVAL-fix) | `devuan/myinit.sh` (retry-løkke) | Persistent; tjek med `ls -la /dev/sw_sync` |
| **EGL-proxy** | Vores `libEGL.so.1.0.0` i `/opt/hybris`: fix_egl_table + shader-hooks (frag_depth/vSupport) + draw/fbo/tex/uniform/postdraw/drawBuffers-log | Kilde: `devuan/gpu/eglplatform_x11/egl_proxy.c` → byg på boksen → `/opt/hybris/libEGL.so.1.0.0` | Log: `/tmp/cyan_draw_probe.log`, `/tmp/fragdepth_probe.log`, shader-kilder `/tmp/shaders/` |
| **libGLESv2** | SKAL være ORIGINAL (glesv2-proxyen brød WebGL1/ES1) | `/opt/hybris/libGLESv2.so.2.0.0` (md5 `ca71fb2c…` = backup) | Uændret |
| **Firefox-profil** | Prefs: software-layers, webrender fra, webgl tvunget, telemetri fra, remote-debugging | `/home/kristian/ffprof/` (på boksen) | Ingen ændring nødvendig pr. kørsel |
| **Firefox-shims** | `system_shim.so` + `egl_platform_shim.so` (LD_PRELOAD) | `/usr/local/lib/firefox-webgl/` | Sættes af start-scriptet |
| **Start-script** | Ren Firefox-start med BiDi-port 9222 + log-rydning | `devuan/gpu/eglplatform_x11/start_cyan_probe.sh` → `/root/start_cyan_probe.sh` | `nohup … &` |
| **Poki-fix-udvidelse** | Tvinger `alpha:true`/`premultipliedAlpha:true` + blokerer loseContext (fik canvas vist) | `devuan/gpu/eglplatform_x11/poki-fix-extension/`; xpi i profilen | Indlæses midlertidigt via about:debugging (eller BiDi-preloaden gør samme trick) |
| **BiDi-probe** | WebDriver BiDi-klient (port 9222): preload/reload/wait/dump/scene/domcheck/glstate | `devuan/gpu/eglplatform_x11/bidi_ctxloss.py` → `/root/bidi_cyan.py` | Kør på boksen; **fælde:** BiDi-session → poki `bot=1` → spillet fryser ved 0% ved reload |
| **Scene-replay-probe** | Poki-FRIT test: kompilerer spillets fangede shaders og tegner syntetisk geometri på 1.5 | `devuan/gpu/eglplatform_x11/scene_replay_probe.c` + `/root/p7.vs`+`p7.fs` (boks) | Resultat: FS + VS+FS rasteriserer korrekt |
| **Skærm/readback** | fb0 = 1920×1080 RGB565 (line 3840); fbdump-værktøj skal scp'es (mangler på boksen) | `/dev/fb0` | `readPixels`/`toDataURL` uden for frame er ubrugelig (`preserveDrawingBuffer=false`) |

## Kernen — hvad er der præcist skrevet?

**Aktuel status 17. dec 2026:**

- **Ny boks og base-image:** `out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img`
  (30.605.312 B, GCC 12.4.0): compat-tabel med 450 poster (clone3 → ENOSYS),
  WiFi-retry og EDID-fallback. EDID fejler fortsat tre gange ved boot, men
  driveren vælger HDMI i stedet for DVI.
- **God boks:** `out/wifi-retry/ramfs-wifi-retry.img` (26. nov; WiFi-retry +
  clone3/compat). Den læser gyldig EDID og rammer ikke EDID-fallbacket.
- Base-imaget indbygger den nye bootfil via `repack_rkfw.py`; alle uændrede
  entries er hash-verificeret mod originalen.

Historik:

1. **26. aug-byg (test-trace2, tidligere kørende):** compat-tabellen udvidet
   384 → 404 poster; syscall **403** (`clock_gettime64`, brugt af bionic 6.0)
   → `sys_clock_gettime`.
2. **6. sep-byg (clone3fix, nu historisk):** compat-tabellen udvidet til
   **450 poster**: 403-fixet bevaret, og **404..449 → `sys_ni_syscall`**
   (ren ENOSYS). Vigtigst: **435 = `clone3`** — Firefox' `glean.upload`-tråd
   kaldte den, og 3.10-kernen dræbte processen (SIGILL) i stedet for ENOSYS →
   Firefox crashede 1½-3 min efter start. Nu får kalderen ENOSYS og falder
   tilbage på `clone`.
3. WiFi-retry (26. nov) og EDID-fix (16. dec) bygger videre ovenpå den
   kompatible PVR-FRA-konfiguration; `out/wifi-retry.config` er udgangspunktet.
   `pvrsrvkm_leddaz.ko` er fortsat kompatibel (vermagic uændret).
4. Filer: `devuan/gpu/kernelbuild/build_kernel.sh` (inkl. EDID-patch),
   `out/wifi-retry-edidfix/` (ny boks/base-image), `out/wifi-retry/` (god boks)
   og `out/clone3fix/` (historik). Rollback til original:
   `extracted/Image/ramfs.img`; direkte kernel-flash er normalt ikke nødvendig,
   fordi `09` nu indbygger bootfilen.

## EGL-proxy-versioner (md5 → funktion)

| md5 | Funktion | Bemærkning |
|---|---|---|
| `91651801…` | v0-baseline (shader-hooks) | Håndover-kendt-god |
| `398e71dd…` | v2: + draw/fbo/tex/uniform-instrumentering | **Stabil**; bruges til almindelige kørsler |
| `9a8127a4…` | + efter-draw-readback (postdraw) | Viste at store draws skriver 0 pixels |
| `90006e6b…` | + vertex-buffer-læsning | `glGetBufferSubData` findes IKKE på stakken (NULL) |
| `715716d0…` | + `glDrawBuffers`-log + `GL_DRAW_BUFFER0..3` | drawBuffers-sporet (8. sep: attachment-forklaringen ude) |
| `63fe4c6c…` | + VBO/EBO-snapshot via `glMapBufferRange` + pre/post-grid-diff | Stabil (kørsel 4) |
| `e4e4ca74…` | vnext2: + fuld-frame pre/post-diff | **Crashede 2/2 ved første store draw — brug ikke** |
| `746522ec…` | vnext3: vnext minus fuld-frame | Stabil (kørsel 7) |
| `631f9a40…` | vnext4: + nonsky-tælling + `clearDepthf`-log + divisor-log | Stabil (kørsler 8-9), men afløst |
| vnext5-11 | shadow-draw-probe, force-clear m.m. (8. sep) | Diagnose — se `docs/log/2026-09-08-cyan-scene.md` |
| `dcc0a68f…` | vnext12: + alpha-shim, depthmask-lap, depth-clear 1×/frame | **NUVÆRENDE på boksen** — spillet er spilbart |
| `7c508108…` | vnext14: vnext12 + `CYAN_LIGHT`-gating (slår al måle- instrumentering fra) + GL-tick/draw-tæller | Bruges til fps-måling, 17. sep 2026 |

## Nøglekommandoer (boksen efter strømcyklus)

```bash
bash devuan/find_box.sh                     # IP skifter pr. boot
# ssh: ssh -i ~/.ssh/geekbox_key -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@<ip>
date -s @$(date +%s)                         # boksen har ingen RTC
insmod /root/pvrsrvkm_leddaz.ko && sh /root/gpu_up.sh
ls -la /dev/sw_sync                          # skal være 0666
# bindapi (fra laptoppen, IP rettes):
sed "s/BOX=root@192.168.0.188/BOX=root@<ip>/" \
  devuan/gpu/eglplatform_x11/patch_android_bindapi.sh > /tmp/pb.sh && bash /tmp/pb.sh
# Firefox + måling:
nohup /root/start_cyan_probe.sh > /root/cyan_launch.log 2>&1 &
# proxy-genbyg på boksen (repoets egl_proxy.c ER vnext12 — scp den over som /root/egl_proxy_vnext12.c):
gcc -shared -fPIC -Wl,-soname,libEGL.so.1 -o /tmp/libEGL_vnext12.so /root/egl_proxy_vnext12.c \
  -L/opt/hybris -Wl,--no-as-needed -l:libEGL_r.so -ldl && cp /tmp/libEGL_vnext12.so /opt/hybris/libEGL.so.1.0.0
# poki-frit instanced/map-test + replay af fangede buffers:
LD_PRELOAD=/root/system_shim.so LD_LIBRARY_PATH=/opt/hybris EGL_PLATFORM=x11 DISPLAY=:0 \
  /root/scene_instanced_probe /root/p7.vs /root/p7.fs
LD_PRELOAD=/root/system_shim.so LD_LIBRARY_PATH=/opt/hybris EGL_PLATFORM=x11 DISPLAY=:0 \
  /root/scene_real_replay /root/p7.vs /root/p7.fs <pos.a1> <nrm.a0> <uv.a2> <idx> <mats> <count>
```

## Dokumentindex (README/session/handover)

| Fil | Indhold |
|---|---|
| `README.md` | Projektets formål + flash-veje + upgrade_tool-brug |
| `TODO.md` | Opgaveliste/spor (seneste pointer øverst) |
| `docs/` | Al dokumentation — indgang i `docs/README.md` |
| `docs/grafik/hvorfor.md`, `docs/grafik/firefox-webgl.md`, `docs/boksen/skaerm.md` m.fl. | Ældre del-emner (grafikstak, browser-veje, skærm) |
| `devuan/gpu/README.md` | GPU-arbejdsområde (værktøjer, historik) |
| `docs/log/2026-08-26-ddk*.md` | DDK 1.5-installation, baseline-flashtest, kernel-rebuild |
| `docs/log/2026-08-26-gralloc-lock-spor.md` | Beslutnings-/målelog: præsentation virker, spillet spilbart, cyan-scene åben |
| `docs/log/2026-08-27-cyan-scene-handover.md` | **Opgaverammen:** cyan-scene + fuld virkende konfiguration + fælder |
| `docs/log/2026-12-16-flash-ny-boks.md` | **Ny boks:** provisioning, udev/tty/IMGegl, EDID-fix, kernel-flash og accepttest |
| `docs/log/2026-12-17-base-image-kernel.md` | **Seneste session:** base-image med rettet kernel, RKFW-repack og verificeret `update_devuan.img` |
| `docs/log/2026-09-06-cyan-clone3.md` | Historisk: kernel clone3-fix, GL-målinger, replay-probe, load-stall-fælder |
| `docs/log/2026-09-08-cyan-scene.md` | Historisk (8. sep): divisor ude, live-vs-offline, præsentationssymptom, nye probes/fælder |
| `docs/log/2026-11-05-firefox-fps.md` | FPS-baseline, transaction-profiler og vinduesarealets betydning |
| `docs/log/2026-11-07-firefox-fast-play.md` | Fast-play-launcher, content-crash, stabil 960x540-test og lydfix |
| `docs/log/2026-11-08-stability.md` | Reproduceret pause-crash, procesoprydning, monitorering og kandidatspor |
| `devuan/gpu/eglplatform_x11/*.c/.py/.sh` | Kode: proxy, probes, scripts (se §De mange elementer) |

## Åbne spor / næste skridt

- **Base-image (17. dec 2026, NÆSTE):** `devuan/update_devuan.img` er bygget med
  `wifi-retry-edidfix` og verificeret. Sæt en valgt boks i loader-tilstand, flash
  med `upgrade_tool uf devuan/update_devuan.img` (relativ billedsti), start og
  kør accepttesten. Reflash af den fungerende boks på `192.168.0.189` rydder
  dens rootfs og kræver ny provisioning. Se
  `docs/log/2026-12-17-base-image-kernel.md`.
- **Cyan-scene (SPILBAR, 8. sep aften):** rest = blå glitches (ikke undersøgt),
  selvstart af alpha-shim + depth-clear (BiDi-preload + env i dag), og
  driver-rodårsagen til clearDepthf (isolerede prober viser at driveren er
  korrekt i alle enkelt-kontekst-tests; live drifter queryen til 0/skrald i
  ~2,5 % af målene → næste skridt er en fler-trådet probe).
- **fps-sporet (ÅBENT, 19. sep sen aften):** målt i spillet er loftet
  **browserens compositing/præsentation** — en triviel CSS-side uden WebGL
  giver kun 1,1 skærm-opdateringer/s og 5,6 rAF/s i samme opsætning, mens
  spillet giver 2,4-2,6 fps/2,4-2,6 opdateringer/s. Draw-kald er kun ~10 ms af
  de ~400 ms pr. frame (~250-280 kald/frame; 0,099 ms/kald i driveren, som
  `drawbench_probe` måler uden om proxyen, + 0,004 ms/kald for proxyens egne
  kald). Rettelse: de gamle "~2.000-2.700 kald/frame" var en JS-tællerfejl
  (~8x). Næste forsøg (forslag, se TODO-prompten): compositing-vejen (mindre
  vindue/canvas, `gfx.webrender.software`, `layers.acceleration.disabled`) og
  720p gjort rigtigt (HDMI-mode + `fbset`/genstart). `CYAN_LIGHT` frøser
  fortsat præsentationen. Blå glitches er lagt til side indtil videre.
- Tiden synkroniseres af chrony/NTP; `_chrony` har primær GID 3003/inet.
  `geekbox-clock-sync` via gatewayens HTTP-`Date` er bevaret som fallback.
- Kernel: clone3/compat, WiFi-retry og EDID-fallback er nu i base-imaget. En
  senere byg kan eventuelt slå `CONFIG_ANDROID_PARANOID_NETWORK` fra; `inet`-
  gruppen er stadig nødvendig i dag.
- Spor B: mainline-kernel/nyere Linux (headless; HDMI/GPU mangler).
