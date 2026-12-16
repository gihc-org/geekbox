# Fælderne — hvad der gik galt, og hvordan det blev løst

Hver fælde er skrevet som: *du ser → hvad der sker → sådan afgør du
det → gjort → læren*. Står du midt i et problem, så spring til §5
langt nede — det er de fem kommandoer du skal køre først.

## 4. Fælderne

Hver fælde står som: hvad du ser → hvad der egentlig sker → hvordan du afgør det →
hvad der er gjort ved det.

### Fælde 1: Fuld disk — skærmen bliver sort, og alle spor forsvinder

**Du ser:** boksen booter, men skrivebordet kommer aldrig. Sort skærm. Ingen fejlbesked
nogen steder. `.xsession-errors` er tom. Loggene er tomme.

**Hvad der sker:** imagets filsystem er kun 1,4 GB. Browser-cache kan fylde det på en
aften. Når disken er helt fuld, kan intet program skrive — heller ikke fejlmeddelelser.
X-sessionen dør stille, og fordi ingen kan skrive noget ned, ser det ud som en helt anden
fejl. Vi brugte over en time på at lede i lyddriveren, fordi det var det vi havde rørt
sidst.

**Sådan afgør du det:** `df -h /`. Tre sekunder. Står der 100 %, er det den.

**Gjort:** `myinit.sh` udvider nu selv filsystemet til hele partitionen ved hver boot, hvis
det mangler mere end 5 %. Verificeret på en frisk flash: `/root/resize.log` viser
"now 3799552 (4k) blocks long", og `df` viser 15 GB.

**Læren:** `df` hører i de første tre kommandoer du kører, når noget uforklarligt går i
stå. En fuld disk sletter sine egne beviser.

### Fælde 2: To udevd'er — mus, tastatur og lyd dør samtidig, tavst

**Du ser:** musen reagerer ikke. Tastaturet heller ikke. Og der er ingen lyd. Tre
symptomer, som ser ud som tre problemer.

**Hvad der sker:** den gamle initramfs starter sin egen `udevd`, og den overlever ind i
vores system. Bagefter starter `rcS` endnu en. To daemoner slås om den samme
kommunikationskanal til kernen, og resultatet er at **udev-databasen aldrig bliver
skrevet**. Så:

- X spørger udev om input-enheder og får ingenting. `Xorg.0.log` skriver kun
  *"The server relies on udev to provide the list of input devices"* og tilføjer aldrig
  noget. Ingen fejl. Mus død.
- PulseAudio kan ikke finde lydkortet og laver i stedet en "null-sink" — en spand lyden
  hældes i og forsvinder. Alt spiller lydløst.

**Sådan afgør du det:** `pgrep -a udevd` — er der mere end én, er det den. Og
`ls /run/udev/data | wc -l` skal give omkring 200, ikke 0.

**Gjort:** `myinit.sh` dræber initramfs' udevd før `init` starter, så `rcS` starter præcis
én. Verificeret: én daemon, 199-206 poster i databasen, X tilføjer 6-7 input-enheder.

### Fælde 3: Lyd kræver et gammelt bibliotek — og det skal sidde det rigtige sted

**Du ser:** ingen lyd i firefox, selvom lydindstillingerne ser rigtige ud.

**Hvad der sker:** to lag skal passe sammen. Kernen er fra 2013 og kender ikke de
funktionskald som det moderne ALSA-bibliotek bruger. Derfor har vi en ældre udgave af
biblioteket liggende i `/opt/alsa-da`, og PulseAudio skal startes med en sti der peger på
den. Gør den ikke det, kan PA ikke åbne lydkortet og laver en null-sink.

**Stien skal sidde på pulseaudios EGEN startlinje** i
`/etc/xdg/autostart/pulseaudio.desktop`:

```
Exec=env LD_LIBRARY_PATH=/opt/alsa-da/usr/lib/arm-linux-gnueabihf start-pulseaudio-x11
```

To andre steder virker **ikke**, og vi prøvede dem begge:

- `/etc/profile.d/` læses kun når man logger ind i en terminal. Skrivebordet ser den ikke.
- `/etc/environment` læses ved login gennem PAM — men nodms session får den ikke.

Og et tredje sted er direkte **farligt**: en fil i `/etc/X11/Xsession.d/` tvinger det gamle
bibliotek ned over hele sessionen. Biblioteket mangler funktioner som nyere programmer
kræver (`aplay` fejler fx med "undefined symbol: snd_pcm_subformat_value"), og sessionen
døde af det.

**Sådan afgør du det:**

```bash
pactl list sinks short
#   alsa_output.dmixer  = rigtigt
#   auto_null           = lyden går i ingenting
grep -c alsa-da /proc/$(pgrep -x pulseaudio | head -1)/maps    # skal være over 0
```

**Gjort:** både `07` og `09` sætter linjen. Test lyden med PulseAudio, ikke med `aplay` —
`aplay` kan ikke køre mod det gamle bibliotek og giver et misvisende svar.

**Gentaget 7. nov 2026:** efter en manuel genstart var PulseAudio autospawnet
uden `LD_LIBRARY_PATH`, brugte systemets `libasound` og endte igen på
`auto_null`. En kontrolleret genstart krævede, at autospawn blev slået
midlertidigt fra, fordi Firefox/LXDE ellers startede en ny forkert server i
racet. Baggrunden var, at lyden i den foregående spilsession begyndte at
hakke, hvorefter PulseAudio blev stoppet. `ensure_audio.sh` gør genstarten
kontrolleret og efterlader `alsa_output.dmixer`.

### Fælde 4: Fjernsynet klipper kanterne af billedet

**Du ser:** skrivebordet er der, men bjælken i bunden mangler — eller du kan se 2 pixels
af den. Startmenu-ikonet i venstre hjørne er også væk.

**Hvad der sker:** fjernsynet viser ikke hele billedet. Det klipper cirka 2,3 % af på alle
fire kanter: omkring 25 pixel-linjer i toppen, 25 i bunden og 48 i hver side. Bjælken er 26
pixels høj og ligger yderst nede, så den forsvinder helt. Boksen sender hele tiden et
korrekt billede — det er skærmen der ikke viser det.

Værre endnu: **det sker ikke hver gang.** Fire boots i træk gav: klippet, fint, klippet,
fint. Fjernsynet beslutter sig ud fra HDMI-forhandlingen ved opstart. Det var derfor
symptomet virkede som "første boot er altid gal, næste er fin", og det sendte os på jagt
efter en opstartsfejl der ikke fandtes.

**Sådan afgør du det:** tegn farvede bjælker i framebufferen i kendte højder og se hvilke
du kan se. Er kanterne væk i både top og bund, og det symmetrisk, er det fjernsynet — en
fejl i boksens timing ville forskyde billedet, ikke klippe lige meget af i begge ender.

**Gjort:** `fb_overscan.py` skrumper billedet til 95 % og centrerer det, så fjernsynets
beskæring kun spiser en sort kant. Den kører automatisk ved hver login.

Den *pænere* løsning er fjernsynets egen menu (Samsung: Billede → Billedstørrelse →
Skærmtilpasning, eller omdøb HDMI-indgangen til "PC"), for så bliver billedet skarpt i
kanterne. Men så er man afhængig af en tv-indstilling, og vi ville have noget der virker
uanset hvad man sætter boksen til.

Kernens egen kompensation kan i øvrigt ikke bruges: funktionen er **død kode** — den giver
op på anden linje når skærmen sidder i HDMI, hvad den altid gør på en tv-boks. Producenten
har efterladt en halvfærdig funktion med et bandeord i fejlbeskeden.

### Fælde 5: Sort skrivebord er ikke det samme som en død skærm

**Du ser:** sort skærm med kun en musemarkør.

**Hvad der sker:** skrivebordsprogrammet henter baggrundsbilledet gennem en genvej,
`/etc/alternatives/desktop-background`, som laves af en pakke vi ikke installerer. Uden den
tegner det bare sort. Kombineret med fælde 4 (bjælken klippet væk) er hele skærmen sort, og
det ser ud som om grafikken slet ikke virker.

**Sådan afgør du det:** er baggrunden blå, virker grafikken. Er den sort, mangler genvejen.

**Gjort:** både `07` og `09` laver genvejen til LXDE's eget tapet. Et blåt tapet er
desuden det bedste diagnoseværktøj vi har: det gør forskellen mellem "grafikken er død" og
"noget andet er i vejen" synlig på et halvt sekund.

### Fælde 6: `sudo` var i gruppen, men pakken var ikke installeret

**Du ser:** `sudo ls` svarer "kommandoen ikke fundet".

**Hvad der sker:** brugeren stod i `sudo`-*gruppen*, men programmet var aldrig installeret.
Gruppen alene gør ingenting.

**Gjort:** `sudo` er i pakkelisten, og `09` stopper bygningen hvis den mangler.
Adgangskoden er `geekbox` fra opsætningen — **skift den** med `passwd`.

### Fælde 7: Der var ingen syslog — vi fejlsøgte i blinde

**Du ser:** ingenting. Det er problemet.

**Hvad der sker:** der kørte ingen syslog-tjeneste på boksen, så nodms og andre tjenesters
fejlbeskeder blev aldrig skrevet ned. Både den fulde disk og den døde udev var helt tavse.
Havde loggen været der, havde vi set begge ting med det samme.

**Gjort:** `rsyslog` er i pakkelisten (bemærk: `sysklogd` findes ikke længere i denne
Devuan-udgave) og starter i runlevel 2. Nu er der en `/var/log/syslog` at læse i.

### Fælde 8: `/dev/mem` rammer ikke framebufferen — dagens dyreste fejl

**Du ser:** en overbevisende men helt forkert teori.

**Hvad der sker:** man kan læse computerens hukommelse gennem `/dev/mem`, og filen
`/sys/class/graphics/fb0/phys_addr` fortæller hvor framebufferen ligger. Men grafikchippen
bruger en IOMMU, så det tal er en **IOVA** — en oversat adresse, der peger et andet sted
hen end den ser ud til. Alle vores målinger gik derfor ned i tilfældig hukommelse, ikke i
billedet. Vi byggede en hel teori om at billedet blev afkortet, og der var aldrig nogen
afkortning.

**Beviset var to linjer.** Vi skrev det samme mønster gennem den rigtige vej og læste det
gennem den forkerte:

```
via mmap på /dev/fb0 : 3412341234123412
via /dev/mem         : 0000000004000000
```

**Sådan gør du i stedet:** `mmap` på `/dev/fb0`. Så går man gennem kernen, som selv finder
den rigtige hukommelse.

```python
import mmap, os
m = mmap.mmap(os.open("/dev/fb0", os.O_RDWR), 3840*1080)
m[y*3840:(y+1)*3840] = b"\xe0\x07"*1920     # en grøn linje i højde y
```

En lille detalje der også narrede os: `m.flush()` giver fejlen EINVAL på en enhedsfil. Det
er harmløst, og skrivningen er allerede sket.

### Fælde 9: At måle sit eget testmiljø

**Du ser:** en rettelse der "virker", men ikke gør det.

**Hvad der sker:** vi kontrollerede lyden med `su kristian -c pactl`. Den kommando startede
selv en ny PulseAudio, og `su` læser `/etc/environment` — så *den* daemon fik biblioteksstien
og lavede en rigtig lydkanal. Skrivebordets egen PulseAudio havde den ikke. Vi målte altså
vores eget testmiljø og meldte "lyden virker" mens brugeren sad uden lyd.

**Sådan gør du i stedet:** mål altid på den proces sessionen selv har startet:

```bash
grep -c alsa-da /proc/$(pgrep -x pulseaudio | head -1)/maps
```

### Fælde 10: En rettelse i et script der ikke bliver kørt igen, er ingen rettelse

**Du ser:** en fejl du er sikker på du har rettet, som stadig er der efter en ny flash.

**Hvad der sker:** `07` kører man én gang når rootfs'en bygges. `09` kører man hver gang før
en flash. Retter man noget i `07` uden at køre det igen, kommer rettelsen aldrig med. Det
skete tre gange på én aften: tapet-genvejen, `video`-gruppen og pulseaudios startlinje.

**Gjort:** alt hvad en boks ikke kan undvære, har nu et sikkerhedsnet i `09` med en vagt der
stopper bygningen hvis det mangler. Regel fremover: **hvis en boks ikke kan undvære det,
skal `09` sikre det.**

### Fælde 11: Wifi kan ses men ikke tilsluttes — polkit mangler en session

**Du ser:** netværks-ikonet er i bjælken, wifi-netværkene står på listen, men når du vælger
et, sker der ingenting — eller du bliver spurgt om en adgangskode der ikke bliver godtaget.

**Hvad der sker:** polkit er det system der afgør om en bruger må ændre systemindstillinger.
Dets standardregler kræver at brugeren har en "aktiv session", og den slags session laves
normalt af logind. Vores `nodm` logger ind uden at lave en, så polkit kan ikke se nogen
aktiv bruger og siger nej til alt.

**Løsningen** er en regel der giver ja ud fra **gruppemedlemskab** i stedet — brugeren skal
være i gruppen `netdev`, og en fil i `/etc/polkit-1/rules.d/` giver den gruppe lov:

```javascript
polkit.addRule(function(action, subject) {
    if (action.id.indexOf("org.freedesktop.NetworkManager.") === 0 &&
        subject.isInGroup("netdev")) {
        return polkit.Result.YES;
    }
});
```

**Gjort:** `09` sætter både gruppen og reglen, hvis NetworkManager er i rootfs'en. Bemærk
også at `wlan0` **ikke** må stå i `/etc/network/interfaces` — gør den det, lader NM den
være (Debians `[ifupdown] managed=false`). `eth0` bliver derimod med vilje i den fil, så
den tidlige netværksopsætning og ssh-adgangen er uændret.

### Fælde 12: Firefox dør uden swap — men boksen bliver ved at køre

**Du ser:** firefox lukker ned af sig selv, eller et faneblad bliver til en fejlside. Resten
af maskinen kører videre: du kan pinge, browse i en ny fane, bruge terminalen.

**Hvad der sker:** boksen har 2 GB RAM. Firefox med YouTube bruger let 500-800 MB, og når
hukommelsen er brugt op og der ikke er nogen swapfil at falde tilbage på, mislykkes en
hukommelsesanmodning. Firefox opdager det selv og lukker den ramte proces ned — derfor
"fanebladet gik ned" frem for at hele maskinen frøs. Der står **intet** i kernens log om
det, fordi det ikke er kernens OOM-dræber der har været i gang: der er ingen
"Killed process"-linjer at finde.

Beviset ligger i stedet hos firefox selv: en fil under
`~/.mozilla/firefox/*/minidumps/*.dmp` med tidsstempel fra nedbruddet.

**Sådan afgør du det:** `swapon --show`. Er den tom, er der ingen swap. `free -h` viser om
hukommelsen er ved at være brugt op.

**Gjort:** `myinit.sh` laver nu selv en 2 GB swapfil ved første boot, hvis der ikke er
nogen. Det tager 1-2 minutter én gang, og det sker efter at ssh er startet, så man kan
komme ind imens. Fælde-mønsteret var det samme som med `resize2fs`: et manuelt efter-trin
der bliver glemt.

**To fælder i fælden**, begge fundet ved at implementeringen fejlede i praksis:

*Test ikke om der er swap med `[ -s /proc/swaps ]`.* Procfs rapporterer altid størrelse 0,
så testen er altid sand. Kig på indholdet i stedet: `grep -q "^/" /proc/swaps`.

*En halv swapfil må aldrig blive stående.* Filen laves ved første boot, og det er præcis
dér man tager strømmen — fordi man tror boksen er færdig. Så står der en ufuldstændig fil
uden swap-signatur, og tjekker koden kun **om filen findes**, springer næste boot
oprettelsen over og `swapon` fejler tavst for evigt. Det skete: en 136 MiB rest, og en boks
der troede den havde swap. Rettelsen er at sammenligne **størrelsen** med den ønskede, og
at bygge i en `.tmp`-fil der først omdøbes når `mkswap` er lykkedes. Så er en afbrudt boot
harmløs.

### Fælde 13: Logningen æder eMMC'en, når den endelig virker

**Du ser:** `/var/log/syslog` og `/var/log/kern.log` vokser med 15 MB i timen hver, og
begge er fyldt med registerdumps.

**Hvad der sker:** kernen er fra 2013 og kender ikke systemkaldet `clock_gettime64`, som
alle moderne programmer bruger. Hver gang det kaldes, skriver kernen et **komplet
registerdump** i loggen. Det er harmløst i sig selv — men da vi installerede rsyslog for at
kunne fejlsøge, begyndte alt det at blive skrevet til eMMC'en: cirka 30 MB i timen,
700 MB om dagen, oveni at det drukner alle rigtige beskeder.

Dumpet er markeret KERN_WARNING, så man kan ikke filtrere det væk på prioritet uden også at
miste rigtige advarsler. Løsningen er et filter på de linjeformer dumpet består af:
`syscall 403`, `do_ni_syscall`, `PC is at`, `LR is at`, `Code:`, registerlinjerne (`x0 :`,
`pc :`, `sp :`), `task:` og `CPU: n PID: n Comm:`.

**En detalje der kostede en runde:** rsyslogs `:msg, regex,` bruger POSIX **BRE**, hvor `+`
er et almindeligt tegn og `(a|b)` ikke betyder noget. Skriv `:msg, ereregex,` i stedet.

**Gjort:** `09` lægger filteret i `/etc/rsyslog.d/`. Målt effekt: fra ~950 linjer pr. 45
sekunder til **0**, mens `logger` stadig kommer igennem, og rigtige oops-linjer (`BUG:`,
`Internal error`) ikke rammes af filteret.

### Fælde 14: Firefox afbrydes med "stack smashing" — og sporet er lukket

**Du ser:** firefox lukker af sig selv, eller et faneblad bliver til en fejlside, efter
nogle minutter på YouTube. Det sker også på andre tunge sider, fx dr.dk. Det ser ud som
hukommelsesmangel, men er det ikke.

**Hvad der sker:** i firefox' udskrift står linjen

```
*** stack smashing detected ***: terminated
```

Det er glibcs stak-beskyttelse. Hver funktion lægger en kontrolværdi ("canary") på stakken,
og opdager glibc at den er overskrevet, afbryder den programmet med `SIGABRT` frem for at
lade det køre videre med ødelagt hukommelse. Kernen bekræfter det med *"potentially
unexpected fatal signal 6"* (6 = SIGABRT), og angiver hvilken proces det var —
hos os `Comm: Isolated Web Co`, altså en sandkasse-isoleret indholdsproces.

Det er altså **ægte hukommelseskorruption**, ikke pladsmangel. Målt samtidig: 1 GiB fri
hukommelse, og swappen aldrig rørt. Så mere RAM eller mere swap havde ikke hjulpet.

**Hvorfor vi ikke fandt stedet.** Begge veje til et stakspor er lukkede på denne boks:

- **Kernedumps findes ikke.** `/proc/sys/kernel/core_pattern` eksisterer ikke — vendor-kernen
  er bygget uden `CONFIG_COREDUMP`. Man kan altså ikke få processens hukommelse på disken
  og læse den med `gdb` bagefter.
- **Firefox' egen nedbrudsrapport fejler.** Loggen siger `ExceptionHandler::GenerateDump
  minidump generation failed`, og minidumps-mappen er tom. Derfor ingen signatur, ingen
  funktionsnavne.
- `gdb` kan hænges på hovedprocessen, men nedbruddene rammer mest indholdsprocesserne, som
  starter og stopper hele tiden.

**Arbejdshypotesen** (læs: ikke bevist): firefox' sandkasse bruger seccomp til at fange
systemkald, og **emulerer** dem den ikke lader passere. Vores kerne mangler
`clock_gettime64`, som moderne biblioteker kalder konstant — vi har målt tusindvis i
minuttet. Hvert kald går gennem sandkassens signalhåndtering, der kører på en separat stak.
Går noget skævt dér, ser resultatet ud præcis som det målte: ødelagt stak i tilfældige
processer, mest de sandkasse-isolerede.

**Gjort** — fire indstillinger i `/etc/firefox-esr/firefox-esr.js`, som `09` lægger ind:

```javascript
pref("security.sandbox.content.level", 0);   // hovedmistænkte
pref("fission.autostart", false);            // ingen proces per website
pref("dom.ipc.processCount", 1);
pref("browser.sessionstore.resume_from_crash", true);
```

Efter det kørte YouTube syv minutter uden nedbrud, hvor den før døde inden for få minutter,
og procestypen der crashede (`isolatedWebContent`) findes slet ikke længere.

**Det ærlige forbehold:** fire indstillinger blev ændret på én gang, så vi ved **ikke**
hvilken der var afgørende. Vil man vide det, findes der én test: sæt
`security.sandbox.content.level` tilbage til `2` og lad resten være. Vender nedbruddene
tilbage, er sandkassen synderen — og så kan site-isolation tændes igen, som er en reel
sikkerhedsfunktion man ellers giver væk.

**To ting der er værd at bruge næste gang noget crasher uforklarligt:**

```bash
echo 1 > /proc/sys/debug/exception-trace      # kernen logger uhåndterede signaler
echo 1 > /proc/sys/kernel/print-fatal-signals # med procesnavn og registre
```

Begge nulstilles ved boot. Uden dem er et nedbrud i en almindelig proces helt tavst i
kernens log, og man tror fejlagtigt at "der står ingenting nogen steder".

### Fælde 15: Småting der koster timer

- **`uboot-logo-on = 0` i DTB'en gør at boksen ikke booter.** Lysdioden bliver lilla og
  aldrig blå. Flaget styrer også bootloaderens egen skærmopsætning, i kode vi ikke har.
  Rollback: `devuan/rollback.sh`.
- **Et selv-pakket bootimg uden korrekt `id`-felt fryser ved lilla LED** — kernen når
  aldrig i gang. Rockchip-U-Boot verificerer `id` (offset 0x240, 20 bytes) med
  SHA1 over kernel/ramdisk/second + størrelser + resten af headeren
  (`SecureVerify.c`). Symptomet er identisk med andre lilla-frysere, men kernens
  indhold kan være helt fint. Brug altid
  `devuan/gpu/kernelbuild/package_bootimg.py` til at pakke bootimg'er — den
  beregner id'et (verificeret mod originalen 26. aug 2026).
- **`reboot` slukker boksen** i stedet for at genstarte. Brug strømcyklus.
- **nodm holder op med at prøve** hvis sessionen dør flere gange hurtigt efter hinanden
  (`NODM_MIN_SESSION_TIME=60`). Genstart derfor ikke X to gange inden for et minut — så
  kommer skrivebordet ikke igen før næste strømcyklus.
- **`/proc/mounts` har to poster for `/`**: først initramfs' egen, derefter den rigtige
  `/dev/mmcblk0p6`. Tager man den første, får man noget der ikke er en disk.
- **lxpanel indlæser hver fil i `panels/`-mappen.** En backup med navnet `panel.bak` dér
  giver et helt ekstra panel på skærmen. Læg backups uden for mappen.
- **Boksen har ingen MAC-adresse i hardwaren**, så kernen laver en tilfældig ved hver boot.
  Derfor får boksen en ny IP hver gang, og derfor kan man ikke lede efter den på MAC.
  `devuan/find_box.sh` leder efter dropbear-svar i stedet.
  **Rettet 16. nov 2026:** myinit udleder nu en stabil MAC fra CPU-serien.
- **`cat /dev/fb0` viser kun den øverste halvdel** af skærmen. Brug `mmap`.
- **`y_vir=960` i driverens statusfil er ikke en højde.** Det er linjelængden målt i
  4-byte-ord: 1920 × 2 ÷ 4 = 960. Helt normalt.

### Fælde 16: WebGL virker ikke — og det kan ikke installeres

**OPDATERET (26. aug 2026):** dette er nu LØST — DDK 1.5@3830101 kører (genbygget
3.10-kernel + 1.5-KM `.ko` + 1.5-UM), `shader_ext_test` accepterer
GL_EXT_draw_buffers (ES2+ES3), og Firefox WebGL virker (GL_VERSION "OpenGL ES 3.1
build 1.5@3830101"). Resten af fælden er den historiske baggrund. Se §5.15 +
fælde 26-31 for de nye fælder.

**Endelig status (17. dec 2026):** Firefox WebGL og Subway Surfers virker på den
nye boks med 262 MB-runtime, udev/tty-regler og `wifi-retry-edidfix`-kernen;
accepttesten gav `FAST-PLAY KLAR: 960x540`, synligt spil, lyd og input. Se
fælde 75-77 og `docs/log/2026-12-16-flash-ny-boks.md`. Afsnittene nedenfor om
blokerede browser- og WebGL-veje er historik fra juli-august 2026.

**Du ser:** et webspil melder "browseren understøtter ikke WebGL". Firefox er ny
(140-esr) og har ikke slået WebGL fra i indstillingerne. Alligevel nægter den.

**Hvad der sker:** WebGL kræver en dør ind i grafikken — og browseren vil kun bruge
den moderne dør, som vores opsætning ikke har. En GPU-driver er tre lag, og alle tre
er nu på boksen:

1. **Kerne-driveren** (`pvrsrvkm`) er loadet — `/dev/pvrsrvkm` findes. Men den er bare
   døren: den tager imod kommandoer, den udfører ingenting selv.
2. **De proprietære blobs** — laget der faktisk forstår 3D-kommandoer — er lukkede,
   Android-byggede fra 2016. Vi hentede dem fra dualOS-imagets `system.img` og kører
   dem gennem libhybris i deres egen lille Android-hal (docs/grafik/gpu-historien.md §5.15).
3. **Integrationen mod skærmen** — den gamle vej (libhybris) virker nu for vores egne
   programmer, men den moderne vej (KMS/DRI) mangler stadig i vendor-kernen — og det
   er kun den vej, browseren accepterer.

Værre: selv **software-GL** (CPU-rendering, som ellers redder maskiner uden GPU) er
spærret her. Det skal nemlig også gennem DRI, og vores X-server (fbdev) har ingen DRI.
X-serverens log siger det lige ud: *"Screen 0 is not DRI2 capable"*. Det eneste den
byder på, er en forældet nødløsning (IGLX), som Firefox ikke bruger.

**Derfor var fbdev ikke rigtig et valg.** Boksen har to grafikdele: VOP'en sender
billedet ud af HDMI, og GPU'en renderer 3D. Uden KMS i kernen er den eneste X-driver
den der tegner i hukommelsen med CPU'en — fbdev. Producenten gjorde præcis det samme i
deres egen Lubuntu.

**Sådan afgør du det:** fire linjer, alle skal ramme:

```bash
ls /sys/class/drm                          # tomt = ingen KMS
grep AIGLX /var/log/Xorg.0.log             # "Screen 0 is not DRI2 capable"
ls /dev/pvrsrvkm                           # findes = kerne-driveren er der
dpkg -l | grep mesa                        # installeret = bibliotekerne fejler ikke noget
```

**Gjort:** hele GPU-stakken blev bragt op bagefter — blobs'ene kom ind, og fabrikken
tegner (docs/grafik/gpu-historien.md §5.15). Men WebGL i Firefox kan stadig ikke lade sig gøre: browseren
kræver KMS/DRI i kernen. Hvis WebGL-spil er et mål, er `chromium` vejen: den har sin
egen software-GL (SwiftShader) indbygget og behøver ingen system-GL. Den findes til
armhf i arkivet, men forvent `--no-sandbox` (samme syscall-problemer som fælde 14) og
lav fart — alt renderes på CPU'en.

**Opdatering (24. aug 2026):** med `eglplatform_x11` (hybris-EGL → X-vindue) har
Firefox fået en EGL-vej udenom KMS/DRI — dens GL-probe (`glxtest`) er nu GRØN
(PowerVR Rogue G6110, GLES 3.1, TEST_TYPE=EGL; fælde 23 er løst). Hele Firefox
blokerer stadig på WebRenders GPU-kontekst (to målte fejlmønstre, 0x300c/0x3000),
så WebGL i browseren virker fortsat ikke i dag — status og næste skridt:
`docs/log/2026-08-24-firefox-webcl.md`.

### Fælde 17: Boksen dør brat under belastning — strømforsyningen løj om 2A

**Du ser:** boksen genstarter sig selv midt i tunge opgaver — første gang under
`apt-get install chromium`, siden under en bevidst stress-test. Ingen fejlbesked nogen
steder, hverken i syslog eller kern.log. Efter nedbruddet booter den fint igen.

**Hvad der sker:** strømforsyningen kan ikke levere det, mærkaten lover ("5V 2A"). Når
CPU'en og eMMC'en arbejder samtidig, dykker spændingen, og PMIC'en (rk808) resetter
SoC'en — **uden at strømmen tages helt**. Derfor er der hverken panik eller OOM i
loggene: kernen nåede aldrig at fejle noget.

Beviskæden (alt målt aug 2026):

- **Logfilerne ender i NUL-byte-blokke.** De var vokset i størrelse, men data nåede
  aldrig ud af page-cachen. Klassisk hård død midt i skrivning.
- **Uret beholdt tiden.** Ved hver boot efter et nedbrud stod kernel-uret allerede på
  2026 — RTC'en (i PMIC'en) havde aldrig mistet strømmen. Havde nogen trukket stikket,
  var uret startet i 2013.
- **A/B-forsøget:** `devuan/stress_test.sh` dræbte boksen på 2A-adapteren (to gange)
  og blev overlevet på en 2,4A-lader (fuld test, 4½ minut med load ~10 på 8 kerner).

**Sådan afgør du det:** kør `devuan/stress_test.sh` på boksen (udpakker de cachede
.deb'er tre gange + 8 travle CPU'er + 600 MB disk-skrivning; overvågningsloggen havner
i `/root/stress_mon.log`). Dør boksen, skift strømforsyning og kør igen — overlever den
på den nye, er adapteren dømt. Antallet af genstarter ses med
`grep -ac "Linux version" /var/log/kern.log`.

**Gjort:** boksen kører på 2,4A-laderen. Mærk 2A-adapteren, så den ikke havner på en
boks igen. Et multimeter på 5V-stikket under belastning ville sætte sidste punktum
(spændingen skal holde sig over ~4,75V), men A/B-forsøget er allerede overbevisende.

**Fælde i fælden:** nedbruddet efterlod dpkg i en brudt tilstand (pakken halvt
udpakket, 23 pakker ukonfigurerede). Reparation — og rækkefølgen betyder noget, for
`apt-get -f install` kan ikke konfigurere en pakke, hvis kontrolfiler mangler:

```bash
dpkg --remove --force-remove-reinstreq chromium
apt-get -f install          # konfigurerer resten
apt-get --purge autoremove  # rydder de pakker chromium trak med
```

---

### Fælde 49: `fb_fps` med 200 ms poll kan ikke måle over ~2-5/s — og en flyt-boks måler det forkerte
### Fælde 18: Daemonen dør med kode 42 — et tomt hul i hybris' funktionstabel

**Symptom:** `gles_daemon` svarer på `ping`/`fb`, men dør på den første `render`.
Klienten får BrokenPipe; loggen slutter lige efter den sidste kommando; `dmesg` er
tavs. Lige før døden kører processen "display-dansen" (`[system-shim]`-linjer med
`chvt 7` og `/sys/class/display/*/enable`-toggle) og afslutter med `exit(42)` —
den dør altså IKKE af et signal, den lukker sig selv pænt.

**Årsag:** hybris' `libGLESv2.so.2` (wrapperen) kalder den ægte GLES-funktion
gennem en slot i sin egen hukommelse (BSS, offset 0x101dc). For `glReadPixels`
var slottet aldrig udfyldt (init'ens `android_dlsym` løste symbolet ikke) →
kaldet går gennem NULL → SIGSEGV. machybrisegl's signal-fælde
(`catch_exit_signals` i libEGL) fanger det, kører `cleanup()` (= display-dansen)
og kalder `exit(42)` — derfor ser det ud som en bevidst nedlukning, ikke et
nedbrud.

**Kur:** `patch_readpixels()` i `devuan/gpu/gles_daemon.c` — efter EGL-init:
`hybris_dlopen("libGLESv2.so")` + `hybris_dlsym("glReadPixels")` (den ægte
funktion ligger i `/system/vendor/lib/egl/libGLESv2_POWERVR_ROGUE.so` og ER
eksporteret), og skriv pointeren ind i slottet (`base + 0x101dc`). Derefter
virker readback fra både FBO og default-framebuffer.

**Detektiv-sporet:** strace (dansen + `exit_group(42)`), grep "SIG" i strace
(`SIGSEGV si_addr=NULL`), gdb (`glReadPixels_wrapper` kaldte 0x0), disassembly af
wrapperen (slottet). Alt dokumenteret i docs/grafik/gpu-historien.md §5.15a.

### Fælde 19: Hybris' EGL-init skifter aktiv VT — X tegner ikke til fb0, før man skifter tilbage

**Symptom:** Et GLES-program opretter et X-vindue, `xwininfo` siger
`Map State: IsViewable` og XPutImage køres uden fejl — men `/dev/fb0` er urørt
(fbdump viser skrivebordet i vindue-området). Samme program virker pludselig, når
man manuelt kører `chvt <X' vt>`.

**Årsag:** Hybris' EGL-init (machybrisegl) kører en "display-dans" ved opstart og
efterlader den AKTIVE VT på en anden kanal end X' (målt: vt10; X lå på vt7/vt8).
fbdev-X' shadow-framebuffer kopieres kun til fb0, når X' egen VT er aktiv — er den
ikke, tegner X ind i skyggen, men intet når lærredet. Alle tegninger ser derfor ud
til at forsvinde, selvom vinduet og requestene er perfekte.

**Kur:** Skift tilbage til X' VT EFTER EGL-init (og helst ved første present):
find Xorgs VT via `/proc/<pid>/cmdline` og kør `chvt <vt>` / ioctl `VT_ACTIVATE` +
`VT_WAITACTIVE` på `/dev/tty0`. `eglplatform_x11` gør det selv i `ensure_x_vt()`.

**Detektiv-sporet:** `fgconsole` viste vt10 under kørslerne; `chvt 8` + gentest
genoprettede rendering (6.420 px forskel i fbdump). Alt andet (LD_PRELOAD,
forbindelse, XImage) var vildspor — "mål VT først".

### Fælde 20: Tegning fra en anden X-forbindelse når ikke fb0

**Symptom:** XPutImage/XFillRectangle uden X-fejl (XSync passerer), vinduet er
IsViewable — men intet vises, heller ikke efter fælde 19-fixet. Tegning fra
vinduets egen forbindelse virker derimod.

**Årsag:** På denne boks' fbdev-X-server renderer tegninger kun, når de kommer fra
den X-forbindelse, der oprettede vinduet. En "platform", der åbner sin egen
forbindelse (`XOpenDisplay` i init_module) og tegner derfra, afleverer sine
requests til serveren — men de når aldrig lærredet (serveren accepterer dem uden
fejl).

**Kur:** Tegn gennem vinduets egen forbindelse. I `eglplatform_x11` sender klienten
sit `Display*` som EGL-native-display (`eglGetDisplay((EGLNativeDisplayType)dpy)`),
og platformens `GetDisplay` gemmer det til `present()`.

**Detektiv-sporet:** xdraw-probe med `--secondconn` (0 px) vs. samme forbindelse
(6.420 px); XGetImage læste sort tilbage; request-strømme (strace `writev`) var
byte-identiske i begge tilfælde.

### Fælde 21: `popen`/`pgrep`/`system()` fejler i hybris-processer — ødelagt environ

**Symptom:** Et hybris-loadet program (fx `eglplatform_x11` eller `gles_daemon`)
kalder `system()`, `popen()` eller lignende for at køre et hjælpeprogram — og det
virker ikke (execve fejler med EFAULT, `popen` returnerer NULL uden forklaring).

**Årsag:** Efter hybris-init er processens `environ` ødelagt (målt i projektet:
glibc 2.41's `system()` på 3.10-kernen). Det rammer alt, der exec'er: `system()`,
`popen()`, og indirekte kommandoer der bygger på dem.

**Kur:** `system_shim.so` overtager `system()` (kører med RENT env). For alt andet:
undgå fork/exec — læs `/proc` direkte (`opendir`/`readdir` + `read` af `cmdline`)
og brug ioctl i stedet for `chvt`-kommandoen. Målt: `popen` fejler, direkte
`/proc`-scanning virker.

### Fælde 22: `/proc/<pid>/cmdline` har NUL-separerede argumenter — almindelig `strstr` stopper for tidligt

**Symptom:** Man scanner `/proc/*/cmdline` efter fx "vt8" hos Xorg — og finder det
ikke, selvom `cat` viser det. F.eks. fælde 19-fixet "virker ikke", når det bygges
med `strstr(cmd, "vt")`.

**Årsag:** `/proc/<pid>/cmdline` adskiller argumenterne med NUL-byte. `strstr`
stopper ved den første NUL (efter argv[0]=".../Xorg") og når aldrig "vt8".

**Kur:** Iterér argument-for-argument: `for (p = cmd; p < cmd + n; p += strlen(p)+1)`
og sammenlign hvert argument med `strncmp`/`strcmp`.

### Fælde 23: Firefox' EGL-probe rammer Android-loaderens `eglGetDisplay` — EGL_BAD_DISPLAY

**Symptom:** firefox-esr med `MOZ_X11_EGL=1` + vores env melder
`glxtest: libEGL no display` og renderer med Mesa/llvmpipe, selvom
`eglplatform_x11` virker for egne programmer. logd viser
`eglGetDisplay:218 error 300c` (EGL_BAD_DISPLAY), og strace viser at glxtest
loader `/system/lib/libEGL.so` + `/vendor/lib/egl/libEGL_POWERVR_ROGUE.so`.

**Årsag:** Firefox' GL-probe (`glxtest`) dlopen'er vores `libEGL.so.1`, og
hybris/bionic loader Android-EGL-kæden ind. I glxtest's proces rammer
`eglGetDisplay` Android-loaderens version (som kun forstår Android-skærme) —
med et ikke-default display (fx X-`Display*`) svarer den EGL_BAD_DISPLAY.
Vores hybris-wrapper (der kender `eglplatform_x11`) bliver ikke ramt, selvom
de samme kald virker i `dlopen_egl_test.cpp`/`egl_display_probe.cpp`.
Præcisering (målt 24. aug 2026): glxtest henter **alle** kerne-EGL-funktioner
gennem `eglGetProcAddress("eglGetDisplay")` (se `get_egl_status` i
`toolkit/xre/glxtest/glxtest.cpp`) — IKKE via dlsym. Wrapperens
`eglGetProcAddress`-kæde er: special-cases → dlsym(platform) →
`ws_eglGetProcAddress` (platformens egen) → Android-loaderens interne
funktioner. Vores platforms `ws_eglGetProcAddress` returnerede NULL for
kerne-EGL-navne (delegere til `eglplatformcommon`), så Android-intern
`eglGetDisplay` (+0x50c0 i `/system/lib/libEGL.so`, kun r0==0 accepteres)
vandt. De samme kald via direkte dlsym gav altid wrapperens version — derfor
var de "samme kald virker i kloner"-prober et vildspor: de testede dlsym-vejen.

**Kur (løst 24. aug 2026):** platformens `ws_eglGetProcAddress`
(`eglplatform_x11.cpp`) videresender nu kerne-EGL-navne til wrapperens egne
eksporter (`dlopen("/opt/hybris/libEGL.so.1", RTLD_NOW|RTLD_NOLOAD)` +
`dlsym`), undtagen `eglGetProcAddress` selv (rekursionsfare), og tilbyder
stubs for `eglQueryDeviceStringEXT`/`eglQueryDisplayAttribEXT` (glxtest
kræver dem non-NULL og kalder queryDisplayAttrib direkte). Derudover er
glxtest-binæren patchet: dybde-tjekket `cmp r1, #24` → `#16` (fil-offset
0x2777, `0x18`→`0x10`; backup `/root/glxtest.orig`) — boksens X er 16-bit,
og uden patchen smed proben det ellers vellykkede EGL-resultat væk (Bug
1667621). Resultat: `glxtest` = PowerVR Rogue G6110 / GLES 3.1 /
TEST_TYPE=EGL.

**Ny blokering (24. aug):** WebRender-hardwarekontekst fejlede stadig →
"Fallback WR to SW-WR" (mønstre 0x300c/0x3000). Begge er nu LØST (25. aug):
0x300c via Android-bindAPI/chooseConfig-patches, 0x3000 via stub-libGL (se
fælde 24), og kompositorvinduets 1x1-frys via platformens live-størrelse.
WebGL 2.0 er nu STABILT virkende i normale kørsler (`WEBGL_RESULT OK ...
WebGL 2.0`, `present #2 (1280x948)`, korrekt titel). To fælder bag de
sidste "fejlslagne" kørsler: (a) `MOZ_GL_SPEW=1` lammer compositoren via
KHR_debug-callback (ingen present, siden loader ikke) — kør UDEN variablen;
(b) `pkill -9 -x firefox-esr` rammer KUN main-processen (børnene hedder
"GPU Process", "file:// Content", "Socket Process", "RDD Process" via prctl)
— når main dør, lukker børnene kanalen og skriver `Exiting due to channel
error.` + `_exit(0)` (og hybris display-dans kører). Det er altså et
oprydningsresultat, ikke en browser-race. Alle spor:
`docs/log/2026-08-25-firefox-webcl.md`; docs/grafik/gpu-historien.md §5.15c;
`docs/grafik/firefox-webgl.md` eksperiment 2.

### Fælde 24: Firefox' GL-symboler snupper Mesa — kontekst-Init fejler stille

**Symptom:** fuld Firefox med hybris-EGL: `eglCreateContext` +
`eglMakeCurrent` (pbuffer) lykkes, men kontekst-`Init` fejler og Firefox
melder `Failed to create EGLContext!: 0x3000` (EGL-fejlen er 0, fordi fejlen
ikke er i EGL). Der kommer 0 `eglGetProcAddress`-kald efter MakeCurrent
(let at overse).

**Årsag:** Firefox' `SymbolLoader::GetProcAddress` (`GLLibraryLoader.cpp`)
slår navne op i `libGL.so.1` (dlsym) FØRST og kalder først
`eglGetProcAddress`, hvis dlsym fejler. Boksens `libGL.so.1` er Mesas
vendor-dispatch (allerede loadet, fordi hybris-wrapperens init kalder
`dlopen("libGL.so")`), så alle `gl*`-symboler peger på Mesa — og
`glGetError()`/`glGetString()` på en ikke-Mesa-kontekst fejler stille i
`InitImpl`.

**Kur (25. aug 2026):** tomme stub-`libGL.so` + `libGL.so.1` (ingen
gl*-eksporter, korrekt SONAME — `devuan/gpu/eglplatform_x11/build_stub_gl.sh`)
først i `LD_LIBRARY_PATH` (fx `/root/glstub:/opt/hybris`). Dlsym fejler på
hvert navn → fallback til `eglGetProcAddress` → wrapper → PowerVR GLES
(samme vej som glxtest, som var grøn). NB: stubben skal hedde BÅDE
`libGL.so` (wrapperens `dlopen`) og `libGL.so.1` (Firefox'
`PR_LoadLibrary`), og den må ikke eksportere gl*-navne — ellers vender
Mesa-symptomet tilbage.

**Relateret fælde (25. aug):** Firefox dlopen'er `libEGL.so` FØRST, derefter
`libEGL.so.1` — en trace-erstatning kun som `libEGL.so.1` bliver aldrig brugt.
Og `dlsym(libEGL-handle)` foretrækker bibliotekets egne eksporter frem for
LD_PRELOAD — interposer-vejen virker derfor ikke for EGL-symbolerne.

### Fælde 25: `MOZ_GL_SPEW=1` lammer WebRender-compositoren på hybris-stakken

**Symptom:** fuld Firefox med den grønne stak: shaders 61-64 kompilerer, men
der kommer ALDRIG en `x11ws: present`, siden loader ikke (titel forbliver
"Mozilla Firefox"), og alle processer sidder i vent (poll/condvar — målt med
gdb). Under strace virker det (timing ændres), hvilket fejlagtigt pegede på
en channel-error-race.

**Årsag:** `MOZ_GL_SPEW=1` får Firefox til at installere en KHR_debug-
callback, som på PowerVR-stakken stopper compositoren efter shader-
kompileringen. `MOZ_GL_SPEW` var en del af kørselskommandoen i session-notat
§6 fra før — den skal IKKE sættes.

**Kur (25. aug 2026):** kør uden `MOZ_GL_SPEW`. Derudover: `pkill -9 -x
firefox-esr` rammer kun main (børnene har prctl-titler), så `Exiting due to
channel error.` + display-dans ved kørslens slutning er oprydningsartefakt.
Og Firefox' kompositorvindue er depth 32 TrueColor — `XPutImage` skal bruge
vinduets visual/dybde + egen GC, ellers BadMatch og sort vindue (begge fixet
i `eglplatform_x11.cpp`).

**Kørsel som almindelig bruger (kristian):** hybris-stakken kræver desuden
enhedstilladelser — `/dev/pvrsrvkm`, `/dev/ion`, `/dev/pvr_sync` og
`/dev/video_state` til video-gruppen og `/dev/console` til tty-gruppen
(udev-regler; uden `/dev/pvr_sync` frigives overflade-buffere aldrig, og
skærmen forbliver tom trods `WEBGL_RESULT OK`). Og wrapperens `chvt()` er
patchet til at "lykkes" uden CAP_SYS_TTY (`/opt/hybris/libEGL.so*`: ioctl'erne
på 0x23c0/0x23e0 → `movs r0,#0; nop`; backup `/root/libEGL_hybris.orig`) —
file-caps dur ikke, fordi de sætter AT_SECURE og dermed slår vores
LD_PRELOAD/LD_LIBRARY_PATH-stak fra. Launcher: `/usr/local/bin/firefox-webgl`.

### Fælde 26: Ikke-root kan ikke oprette sockets (EACCES på `socket()`)

**Du ser:** Firefox som bruger kristian kan ikke nå nettet ("ingen internet"),
men root kan; `strace` viser `socket(AF_INET, SOCK_DGRAM) = -1 EACCES`.

**Årsag:** vores genbyggede 3.10-kerner har `CONFIG_ANDROID_PARANOID_NETWORK=y`
(marts-defconfig) — kun root (CAP_NET_RAW) eller gruppe 3003 (`inet`) må oprette
sockets.

**Fix:** `groupadd -g 3003 inet; usermod -aG inet kristian` + genstart sessionen
(07-scriptet gør det nu). Slå config'en FRA i næste kernel-byg.

### Fælde 27: Overskrivninger i system.img overlever ikke genstart (loop-mount)

**Du ser:** en fil du skrev ind i /system (via loop-mount, rw) er væk efter reboot
— men NYE filer overlever. (Loop/page-cache-aliasing på vendor-kernen.)

**Fix:** skriv overskrivninger med debugfs direkte i billedet:
```bash
umount /system; printf "rm <sti>\nwrite <lokal-fil> <sti>\n" > /tmp/x.cmd
debugfs -w -f /tmp/x.cmd /usr/local/share/libhybris/system.img
e2fsck -fy /usr/local/share/libhybris/system.img; mount -o loop,ro ... /system
```
Efter `mv` af billedet: detach/re-attach loop FØR skrivning. Billedet må aldrig
fyldes helt (var korrupt da det var 100 % fuldt).

### Fælde 28: Hybris-gralloc-headerne har forkerte GRALLOC_USAGE-værdier

**Du ser:** gralloc-alloc/lock fejler med EINVAL på usage-værdier som 0xCB.

**Årsag:** `/usr/local/include/android/hardware/gralloc.h` bruger forkerte værdier
(HW_FB=0x1000, SW_READ_OFTEN=0x3) i forhold til Android-standard (0x10 hhv. 0x80),
som 1.5-gralloc'en forventer. Det ramte x11ws' præsentation.

**Fix:** `eglplatform_x11.cpp` tvinger nu de korrekte konstanter (#undef/#define).

### Fælde 29: 3.10-compat mangler syscall 403 (clock_gettime64)

**Du ser:** konstant "syscall 403"-spam i dmesg fra 32-bit processer (fx Firefox'
GPU-proces), og bionic 6.0-kode kan fejle (fx gralloc-lock EINVAL).

**Årsag:** bionic 6.0-libc bruger clock_gettime64 (syscall 403); 3.10-kernens
compat-tabel har kun 384 poster.

**Fix:** `build_kernel.sh` udvider tabellen til 404 + 403 → `sys_clock_gettime`
(timespec64 matcher native på arm64). Verificeret: 0 "syscall 403"-spam.

### Fælde 30: 1.4-gralloc kan ikke bruges mod 1.5-stakken (SIGILL)

**Du ser:** 1.4-gralloc.rk3368.so kan ikke loade (mangler
`PVRSRVDeferredFreeDeviceMem` i 1.5-libsrv_um); selv efter symbol-patch → SIGILL.

**Løsning:** behold 1.5-gralloc'en (md5 `380658e4`). Præsentationsproblemet i
Firefox' GPU-proces er IKKE gralloc-versionen — se handoveren (gralloc-lock-sporet).

### Fælde 31: 1.5-shader-kompileren kan ikke heltals-varyings

### Fælde 32: `/dev/sw_sync` er 0600 root:root — gralloc-lock giver EINVAL for ikke-root
1.5-gralloc'ens `lock` laver en sw_sync-fence (CPU-læsning af
præsentationsbuffere). Firefox/GPU-processen kører som `kristian` →
`open("/dev/sw_sync")` = EACCES → lock returnerer -22 (EINVAL). Standalone som
root virker (derfor forvirrende). Fix: `chmod 666 /dev/sw_sync` — i myinit med
en retry-løkke, fordi enheden oprettes af kernen EFTER devtmpfs-mount.

### Fælde 33: `GRALLOC_USAGE_SW_READ_OFTEN=0x80` giver vaddr=NULL på 1.5
x11ws var patchet med Android-8-stil 0x80, men 1.5-gralloc'en (Android 5.1)
genkender kun 0x3 (SW-bit-maske 0x33) → lock rc=0 men vaddr=NULL → intet vist.
Brug 0x3.

### Fælde 34: GLESv2-proxyen brød WebGL1/ES1 — poki crashede ved load
`glesv2_proxy.c` (libGLESv2.so.2.0.0) fik ALLE poki-sider (SDK'ets
`getContext("webgl")`-probe) til at crashede Firefox ("WebGL actor Initialize
failed", channel error, minidump-generation fejler). Isoleret med lokal
webgl1-test. Fix: behold ORIGINAL libGLESv2 (md5 `ca71fb2c…`); EGL-proxyen har
selv shader-hooks via eglGetProcAddress.

### Fælde 35: alpha:false-WebGL-canvasser vises ikke med software-layers
Med `layers.acceleration.disabled=true` vises WebGL-canvasser med
`alpha:false` + `premultipliedAlpha:false` IKKE (tomt/transparent), mens
alpha:true vises. Spillet (PixiJS v8) anmoder alpha:false → shim tvinger
alpha:true. Symptom: spilområdet forsvinder/tomt trods at canvas'et renderer
(readPixels har indhold).

### Fælde 36: `--install-extension` og manuel extensions.json er upålidelige i ESR 140
Til test: indlæs udvidelsen via `about:debugging → Load Temporary Add-on`
(vælg manifest.json). Midlertidige udvidelser forsvinder ved genstart.

### Fælde 37: 3.10-kernen dræber processer ved ukendte compat-syscalls (fx clone3/435)
Firefox' `glean.upload`-tråd kaldte `clone3` (asm-generic nr. 435); 3.10-kernens
`do_ni_syscall` dræbte processen (SIGILL + minidump-forsøg) i stedet for at
returnere ENOSYS → hele Firefox crashede 1½–3 min efter start (målt 2× 6. sep).
Kun `dmesg`: `do_ni_syscall: … syscall 435` + registerdump af `glean.upload`.
Fix: kernel-compat-tabel udvidet til 450 poster; 404..449 →
`sys_ni_syscall` (ENOSYS) så glibc/Rust falder tilbage på `clone`.
`build_kernel.sh` har patchen; billede `out/clone3fix/ramfs-clone3fix.img`.

### Fælde 38: readPixels/toDataURL uden for frame er ubrugelig (preserveDrawingBuffer=false)
WebGL-canvas med `preserveDrawingBuffer:false` ryddes efter present → ekstern
readPixels giver variabelt ensartet sort/cyan og toDataURL altid sort. Mål i
stedet GL-side: efter-draw-readback i egl_proxy.c (postdraw-linjer i
`/tmp/cyan_draw_probe.log`) eller poki-frit replay-probe
(`scene_replay_probe.c`).

### Fælde 39: BiDi-session → poki `bot=1` → spillet fryser ved 0% ved reload
En WebDriver/BiDi-session får poki til at sætte `bot=1` i spil-iframe-URL'en;
reloader man siden under load, fryser Subway Surfers ved "Loading 0%" / blå
firkant uden netværksaktivitet. Load spillet NATURLIGT først; brug BiDi kun til
engangs-evaluering (scene/canvasdump) uden reload. Gentagne hurtige
Firefox-genstarter giver samme stall (server/rate) — kølepause 5+ min og evt.
ren profil (slet cache2/cookies/sessionstore).

### Fælde 40: `glGetBufferSubData` findes ikke via eglGetProcAddress på 1.5
Returnerer NULL (målt i replay-probe). Vertex-data må i stedet snappes ved
upload (`glBufferData`/`glBufferSubData`-hook). Proxy v3 med `glReadPixels`-hook
korrelerede desuden med load-stall → behold v2-funktionaliteten
(fbo/tex/draw-hooks; drawBuffers-logning md5 `715716d0` er nuværende).

**Du ser:** WebRender's `cs_blur`-vertex-shader fejler med kun "Compile failed."
(mens attributter + vec4[2]-retur virker).

**Årsag:** 1.5-kompileren afviser `flat varying ivec2/int` (heltals-varyings).

**Fix:** shader-omskrivning i `egl_proxy.c` (eglGetProcAddress-hook): vSupport
ivec2→vec2 + int()-casts. Generel regel: 1.5-kompileren er kræsen — verificér
konstruktioner isoleret med `compile_file_probe.c`/`vertex_tex_test.c`.

### Fælde 41: `pkill -f <mønster>` dræber din egen ssh-session
`pkill -f bidi_cyan.py` (og lignende) matcher også den *kommando-linje* du
kører via ssh, fordi mønsteret står i den — shellen dræber sig selv, og ssh
returnerer 255 uden output. Målt 17. sep 2026 tre gange i træk (`bidi_cyan`,
`crashreporter`). Brug `pkill -x <navn>` (match kun procesnavn), eller læg
mønsteret i et hjælpescript hvor strengen er delt, fx
`pgrep -f "bidi_cy""an"` (`devuan/gpu/eglplatform_x11/kill_bidi.sh`).

### Fælde 42: BiDi-sessionen frigøres ikke af en død klient
Firefox tillader kun **én** aktiv BiDi-session. En klient der dør, efterlader
sessionen hængende ("Maximum number of active sessions"), og hverken
`session.end` fra en ny klient eller et nyt `session.new` hjælper. Eneste
pålidelige frigørelse er **Firefox-genstart**. Følge: man kan ikke tage et
screenshot/domcheck fra en ny klient midt i en kørsel — læg funktionen ind i
den klient der allerede kører (se `SHOT_AT`/`SHOT_POLL` i `bidi_ctxloss.py`,
sat 17. sep 2026).

### Fælde 43: `/root` er ikke læsbar for brugeren `kristian`
Firefox kører som `kristian`, og `/root` er 0700. En testsides sti i `/root`
giver "Access to the file was denied" i browseren (målt 17. sep 2026). Læg
test-HTML i `/tmp` (mode 644) eller `/home/kristian`, og husk at `/tmp` ryddes
ved genstart — kopiér filen ind igen efter boot.

### Fælde 44: display-dansen ved Firefox-start kan efterlade X's fb-skrivning død
Ved hver Firefox-start kører hybris-/EGL-stien
`find /sys/class/display/*/enable | xargs ... echo 0/1` (ses som
`[system-shim]`-linjer i loggen), og dmesg viser `hdmi remove from lcdc0` →
`connect to lcdc0` hver gang. Efter mange sådanne genstart-toggles kan X holde
op med at skrive til framebufferen: skærmen står frosset, musemarkøren virker
stadig (X tegner den selv), og et direkte skriv til `/dev/fb0` er synligt på
skærmen (LCDC læser altså den rigtige buffer). `service nodm restart` gav
X-skrivningen tilbage (målt 17. sep 2026). Brug dette som første fix når
"billedet står stille men markøren virker".

### Fælde 45: 1080p-software-compositing + draw-kald sætter et hårdt fps-loft
Målt 17. sep 2026 på 1.5-stakken: `glReadPixels` 1920x1080 = **173 ms**
(≈5,8 fps), 836x470 = 34 ms, 300x150 = 4,9 ms; og et draw-kald koster
**~0,10-0,14 ms** (`glDrawElementsInstanced` med primcount=1 = 0,098 ms).
**RETTET 19. sep 2026 — "~2.000-2.700 kald pr. frame" var forkert.** Tallet kom
fra JS-tælleren i preloaden, som var oppustet ~8x (samme WebGL-kontekst blev
wrappet igen ved hvert `getContext`; 111 kald målt i én kørsel). Proxyens egen
tælling (vnext15) siger **~250-280 draw-kald pr. frame** ved 2,5 fps —
`drawbench_probe` måler desuden at det er **driveren alene** der koster 0,099 ms:
proben linker direkte til `libEGL_r.so` og går uden om proxyen, og proxyens
egne kald oveni er målt til **+0,004 ms/kald (8-11 ms/frame)** med probens
variant 4-8. Kernelmodulets `gPVRDebugLevel` (1 i stedet for default 0x7)
ændrede heller intet.

**Det reelle billede (målt 19. sep 2026):** spillet kører 2,4-2,6 fps og
skærmen opdaterer 2,4-2,6 gange/s (skærmen følger altså spillet). Af de ~400 ms
pr. frame er kun **~10 ms draw-kald** og 23-48 ms spillets egen JS; resten
ligger i browserens compositing/præsentation. Beviset: en **triviel CSS-side
uden WebGL** (`raf_test.html`) i samme opsætning giver kun **1,1
skærm-opdateringer/s og 5,6 rAF/s**. (17. sep-målingen af samme side gav 60
rAF/s, men dér var skærmen frosset, så rAF løb frit uden backpressure — når
præsentationen virker, drosles rAF til samme lave rate.)
**NB (20. sep 2026):** "1,1 skærm-opdateringer/s" er ikke en rate — tallet kom
fra en 200 ms-poll på en flyt-boks-side (fælde 49). Den rettede måling med en
fuldt gentegnet side og 20 ms poll giver **2,4/s ved 1920x1054 og 10,3/s i et
1000x600-vindue** (fælde 51). Konklusionen nedenfor står dog ved magt: loftet
er præsentationen, og den er arealbestemt.

Følge: fps-loftet ligger i browserens software-compositing på denne stak
(software-layers + fbdev + hybris-EGL), ikke i spillet, proxyen eller
driverens kald-pris. Prober: `drawbench_probe.c`, `readback_probe.c`,
`fb_fps.c`, `cyan_ab_run.sh` (alle i `devuan/gpu/eglplatform_x11/`).

### Fælde 46: `CYAN_LIGHT=1` (uden readbacks) frøser præsentationen
Målt 19. sep 2026 på den trivielle testsides `raf_test.html` (samme
Firefox-opskrift hele vejen):

| Konfiguration | Skærm-opdateringer/s |
|---|---|
| tung proxy vnext12 `dcc0a68f` (8.-sep-binæren) | **1,5** |
| light proxy vnext14/vnext15 (`CYAN_LIGHT=1`) | **0,2** |
| Firefox uden hybris/EGL-laget | **3,2** |

Dvs.: (a) hybris-EGL-laget koster præsentationsevne, og (b) de løbende
readbacks i den tunge proxy henter en stor del af den tilbage. Den "spilbare"
tilstand fra 8. sep var derfor (utilsigtet) afhængig af instrumenteringen —
det kostede ikke fps i JS-laget (rAF var ens, jf. 17. sep), men det holdt
skærmen i gang. **Driftsregel:** brug den tunge vnext12 når spillet skal kunne
ses; `CYAN_LIGHT=1` må kun bruges til isolerede målinger.

Hypotese (ikke bevist): det er flush-effekten (readbacks/`glFinish`) der får
den færdige frame ud til skærmen på denne driver. Kan testes med et billigt
`glFinish` pr. frame i stedet for fulde readbacks.

**NB (20. sep 2026):** tabellens tal er målt med `fb_fps`' gamle 200 ms poll
på en side der kun flytter en lille boks — begge dele gør dem ubrugelige som
rater (se fælde 49). Behandl dem kun som relative signaler mellem de tre
konfigurationer; driftsreglen ("brug den tunge vnext12 når billedet skal ses")
står ved magt.

### Fælde 47: Display-dansen ved Firefox-start kan slå X's fb-skrivning ihjel — og kan slås fra
Hybris' EGL-init kører ved hver Firefox-start en "display-dans" via `system()`:
`find /sys/class/display/*/enable | xargs … echo 0/1` **og** `chvt` frem og
tilbage (ses som `[system-shim]`-linjer, og i dmesg som `hdmi remove from
lcdc0` → `connect to lcdc0`). Målt 19. sep 2026: efter nok gentagelser holder X
op med at skrive til framebufferen — skærmen står stille, musemarkøren virker,
og et direkte skriv til `/dev/fb0` ses stadig på skærmen.

**Fix (opt-in, ingen systemfiler røres):** vores egen `devuan/gpu/system_shim.c`
har nu

```bash
SHIM_NO_DISPLAY_DANCE=1   # springer "echo 0/1 > /sys/class/display/*/enable" over
SHIM_NO_CHVT=1            # springer chvt-kaldene over (fælde 19)
```

Uden env er shim'en uændret. Med begge sat kørte alle målekørsler 19. sep aften
uden frysning (fb_fps målte 2,4-2,6 opdateringer/s hele vejen).
`start_cyan_probe.sh` sender begge videre til Firefox. Livlinen er fortsat
`service nodm restart` (giver X's skrivning tilbage uden genstart af boksen).

**Vigtigt: en tom skærm er ikke det samme som en frosset skærm.** Et
skrivebord uden animationer opdaterer 0 gange/s uden at være i stykker — se
fælde 48 om den falske vagt.

### Fælde 48: Tre målefælder fra 19. sep (JS-wrapper-multiplikation, falsk frysnings-vagt, 720p-mode uden fbset)
- **JS-wrapperne blev lagt på samme kontekst igen og igen.**
  `HTMLCanvasElement.prototype.getContext` kaldes mange gange på samme canvas
  (111 kald målt i én kørsel), og preloaden wrappede `drawArrays`/`drawElements`
  på det returnerede kontekst-objekt hver gang. Resultat: tælleren viste
  `draws=50.652/10 s` mod proxyens 620/s — **~8x for højt**, og draw-tiden
  (`drawms`) blev oppustet tilsvarende. Fix: wrap kun én gang
  (`if(r&&r.drawArrays&&!r.__cywrapdone){r.__cywrapdone=1; …}`) — herefter
  stemmer JS- og GL-tallene. **Konsekvens: alle kald-tal fra preloaden før
  19. sep 2026 (fx "2.000-2.700 draws/frame") skal ikke bruges.**
- **"Frosset skærm"-vagten gav falsk alarm.** Et `xmessage`-vindue som
  testvinkel viste sig ikke at blive oprettet (0 vinduer i `xwininfo`), så
  framebufferen stod naturligt stille, og scriptet afbrød en frisk kørsel med
  "FROSSET". Fix: fjern vindue-testen, brug VT-tjekket (aktiv VT vs. X's
  `vt`-argument) og husk at 0 opdateringer/s er normalt på et stille
  skrivebord.
- **720p via `/sys/class/display/HDMI/mode` alene ødelægger billedet.**
  `echo 1280x720p-60 > /sys/class/display/HDMI/mode` ændrer LCDC's timing,
  men **ikke** fb0's geometri (`fbset` blev ved med at vise 1920x1080,
  LineLength 3840). Skærmen viste lange streger, og X holdt op med at skrive.
  Rullet tilbage til `1920x1080p-60` + `service nodm restart`. Skal 720p
  prøves igen, skal fb-geometrien ændres i samme omgang (fx `fbset`) eller
  boksen genstartes, så X og scanout er enige.

### Fælde 49: `fb_fps` med 200 ms poll kan ikke måle over ~2-5/s — og en flyt-boks måler det forkerte
Målt 20. sep 2026. `fb_fps` sammenligner hver bloks indhold med **forrige poll**
og tæller "skift". Med poll-intervallet `T` (standard 200 ms, `argv[3]`) kan
tallet derfor **højst blive 1/T = 5 skift/s**, uanset hvor hurtigt skærmen
opdaterer. Alle "1,1-2,6 skærm-opdateringer/s"-tal fra 17.-19. sep ligger lige
under den grænse og er derfor ikke til at skelne fra hinanden.

Værre: på en side hvor kun et **lille element flytter sig** (fx den gamle
`raf_test.html`, der flytter en 180x180-boks), tæller værktøjet i praksis
**hvor længe boksen opholder sig i én blok** — ikke hvor ofte skærmen
opdateres. Samme side og samme vindue gav 1,9/s ved 200 ms poll og 3,6/s ved
50 ms poll: begge tal er artefakter af hvor boksen var, ikke en rate.

**Brug i stedet:** en kontrolside der gentegner **hele vinduet** hver frame
(`raf_test_full.html`), og et poll-interval der er mindst 10x hurtigere end
den rate man vil måle (`POLL=20` → op til 50/s). Så bliver hver præsenteret
frame et skift i alle blokke, og "skift/s" = præsentationsraten. Målt 20. sep:
fuld flade 1920x1054 = **2,4/s**, 1000x600 = **10,3/s** — og rAF-linjen viste
samme tal (2,3/s og 10,2/s), altså når hver frame faktisk frem til skærmen.

### Fælde 50: `x_focus` blev ALDRIG kørt — "env: '/root/x_focus': Permission denied"
Målt 20. sep 2026. `cyan_ab_run.sh` startede værktøjet med
`runuser -u kristian -- env … /root/x_focus firefox`. `/root` er 0700, så
brugeren `kristian` kan ikke engang eksekvere filen: `env:
'/root/x_focus': Permission denied` (exit 126). Fejlen blev dæmpet til
"x_focus fejlede", så **alle målinger til og med 20. sep har haft
`document.hasFocus()=false`**. Notatets forklaring ("der er ingen
`/home/kristian/.Xauthority`") var forkert — X tager imod root uden
authority-fil (hverken `/root/.Xauthority` eller `~/.Xauthority` findes).

Fix: kør værktøjet direkte som root:
`DISPLAY=:0 /root/x_focus -big firefox`. X bekræfter herefter fokus på
hovedvinduet, og `xprop -root _NET_ACTIVE_WINDOW` peger på det.

**Men:** selv med korrekt X-fokus på hovedvinduet melder Firefox fortsat
`document.hasFocus()=false` på denne stak. Det er altså Firefox' egen
opfattelse, ikke X'ens — og det er ikke det der sætter loftet: den fuldt
gentegnede kontrolside kørte 10,2 rAF/s i et 1000x600-vindue med
`focus=false`. 17. sep-forskellen (1,9 → 8,9 skift/s) skyldtes derfor
sandsynligvis at vinduet blev **rejst**, ikke fokus.

### Fælde 51: et maksimeret vindue kan ikke ændres med XMoveResizeWindow — og værktøjerne ramte det forkerte vindue
Målt 20. sep 2026. To ting spillede sammen:

- **WM'en tager størrelsen tilbage.** FireFox-vinduet stod maksimeret (openbox
  i LXDE). `x_resize -big firefox 1000 600` bad om 1000x600, og vinduet var
  **straks 1920x1054 igen** (`er nu 1920x1054`). Firefox selv havde
  `"sizemode":"maximized"` i profilens `xulstore.json` (plus en gemt
  990x590-størrelse fra 17. sep).
  **Fix:** med Firefox lukket, sæt `sizemode` til `normal` og `width`/`height`
  i `/home/kristian/ffprof/xulstore.json` **før** start (læses ved opstart).
  `cyan_ab_run.sh` gør det nu med `WIN="<b>x<h>"` og genskaber originalen ved
  afslutning.
- **Det forkerte vindue blev ramt.** Firefox har flere hjælpevinduer hvis
  WM_CLASS indeholder `firefox-esr` (200x200 og 10x10), og de ligger **før**
  hovedvinduet i en dybde-først-søgning. Både `x_resize` og `x_focus` tog
  derfor et hjælpevindue. **Fix:** begge har nu `-big`, der vælger det største
  match (hovedvinduet er 1010x610 mod hjælpevinduernes 200x200).

Følge: **17. sep-konklusionen "et mindre vindue hjalp ikke" er ugyldig** — der
blev målt på et vindue der aldrig blev mindre. Med `WIN=1000 600` +
`raf_test_full.html` måltes 20. sep 10,3 skærm-opdateringer/s mod 2,4/s på
fuld flade (samme side, samme opsætning).

### Fælde 52: `ssh ... 'cat > fil && …'` med `&` i samme kommando giver en TOM fil
Målt 25. sep 2026 (to gange på samme aften). Skal en fil kopieres til boksen og
der bagefter startes noget i baggrunden, er denne form fristende:

```bash
ssh -i ~/.ssh/geekbox_key root@<ip> 'cat > /root/fil.sh && chmod +x /root/fil.sh \
  && setsid nohup /root/fil.sh > /tmp/out 2>&1 & sleep 4; echo launched' < fil.sh
```

`&` deler fjernshellens kommandolinje: alt før `&` (også `cat > /root/fil.sh`)
bliver en baggrundsjobb, og den kører samtidig med resten. Resultatet blev en
**tom** `/root/fil.sh` (`md5 d41d8cd98f00b204e9800998ecf8427e` = den tomme fils
md5), og den efterfølgende kørsel startede uden at gøre noget — i det ene
tilfælde med et halvt startet målescript som følge.

**Regel:** kopiér filen i én ssh-kommando (uden `&`), verificér med `md5sum` mod
den lokale fil, og start kørslen i en *separat* ssh-kommando. Brug
`setsid nohup … < /dev/null &` til selve kørslen, så et ssh-drop ikke afbryder
den (jf. fælde 41 om `pkill -f`).

### Fælde 53: `MOZ_LOG=Compositor/LayerManager/WebRender` er TAVSE på denne ESR-build
Målt 25. sep 2026 på `/usr/lib/firefox-esr` 140 (build 20260609153453). En
`about:blank`-kørsel med `MOZ_LOG=gfxPlatform:5,gfxConfig:5,WebRender:5,
Compositor:5,LayerManager:5,Widget:5,GLContext:5` gav **kun** `D/Widget`
(108-112 linjer) — `Compositor`, `LayerManager`, `WebRender`, `gfxPlatform`,
`gfxConfig` og `GLContext` skrev **nul** linjer. `LayerManager` og `GLContext`
findes ikke engang som strenge i `libxul.so` (`strings | grep -x`), så
modulnavnene er væk i denne build. `nsRefreshDriver:5` virker, men druknede
loggen med 18.547 linjer på én kørsel — det er ikke et gratis måleværktøj.

**Regel:** vil du vide *hvilken* kompositor-vej Firefox valgte, kan MOZ_LOG ikke
bruges her. Brug proces-snapshottet i stedet: er der et barn med `-isForGPUProcess`,
hvilken proces har hybris-libEGL indlæst (`grep libEGL /proc/<pid>/maps`), og
`[GFX1-]`-linjerne på stderr (`DeviceReset`, `WaitFlushedEvent`, `RemoteTexture`).
Værktøj: `devuan/gpu/eglplatform_x11/s1_snapshot.sh`.

### Fælde 54: `service nodm restart` flytter X til en NY VT (tty8 → tty9)
Målt 25. sep 2026: efter `service nodm restart` startede X som
`/usr/lib/xorg/Xorg :0 -nolisten tcp vt9`, og aktiv VT var `tty9` — ikke tty8
som før genstarten. Alt virkede (lxpanel, pcmanfm, nodm-sessionen), men
**scripts og noter må ikke hardcode tty8**. Læs VT'en af processen:

```bash
XVTOPT=$(pgrep -ax Xorg | grep -o 'vt[0-9]*' | head -1)
ACTIVE=$(cat /sys/class/tty/tty0/active)
```

Det gør `cyan_ab_run.sh` (VT-vagten). Ved gentagne genstarter stiger nummeret
igen, så en notat-linje med "X kører på tty8" er kun sand indtil næste genstart.

### Fælde 55: WebRender på GPU'en (V3/V5) giver sort chrome og ~3x lavere rate
Målt 25. sep 2026 (S1, kontrolside ved 1080p). At slå WebRender på og lade den
køre på hybris-EGL giver **ikke** mere fart på denne stak — det giver et dødt
kompositor-lag:

* **V3** (`gfx.webrender.software=false`, `layers.acceleration.disabled=false`):
  Firefox starter en GPU-proces (barn med `… 9 gpu` og hybris-libEGL=14
  mappings). Den dør efter få sekunder:
  `[GFX1-]: Detect DeviceReset DeviceResetReason::DRIVER_ERROR
  DeviceResetDetectPlace::WR_POST_UPDATE in GPU process` efterfulgt af
  `CompositorBridgeChild receives IPC close with reason=AbnormalShutdown` og et
  data abort i EL0 (`PC is at 0x0`). Resultat: 0,9 skærm-opdateringer/s (mod
  2,6 ved baseline) og **browserens chrome bliver aldrig malet** — skærmen ser
  sort ud med et farvet felt, hvor siden er.
* **V5** (samme, men `layers.gpu-process.enabled=false`): ingen GPU-proces,
  kompositoren kører i *hovedprocessen* (samme libEGL=14/hybris=36), og fejler
  på samme måde — `Calling WaitFlushedEvent::Run: is delayed: 2636`, 1,0/s og
  sort chrome.

**Regel:** WebRender/hardware-kompositing er en blindgyde på DDK 1.5 + hybris
(bekræfter 17. sep og 25.-26. aug). Bliv på software-vejen, og behandl ethvert
forslag om "GPU-kompositing" som et forsøg der skal have `service nodm restart`
som livline.

### Fælde 56: ydelsen driver i løbet af en måleaften — mål altid en fersk baseline
Målt 25. sep 2026: den *samme* kontrolside (samme `user.js`, samme 1080p-vindue,
`POLL=20`) gav **2,6/s** kl. 21:18 og **1,9-2,0/s** kl. 21:48-21:53 — et fald på
~25 % uden at noget var ændret, efter at V3/V5 havde kørt GPU-forsøg med
DeviceReset imellem. `service nodm restart` gav **ikke** ydelsen tilbage, så det
er ikke X-klientens tilstand (kernedriver/system-formodet). Der er ingen
termiske zoner (`/sys/class/thermal` er tom) og ingen throttle-linjer i dmesg,
så årsagen er ikke målt.

**Regel:** mål en baseline i *samme* session som forsøgene, og sammenlign
varianter der ligger tæt på hinanden i tid. Et tal fra en tidligere aften (eller
en tidligere time) kan være 25 % forkert.

### Fælde 57: myinit's statiske nødnet giver en FORKERT default-rute — ingen internet
Målt 25. sep 2026 efter en strøm-cyklus. Symptomerne så helt uskyldige ud, men
hænger sammen:

- **Uret stod på 2013** (`Thu Feb 7 14:45:48 CET 2013`) selvom `myinit.sh`
  forsøger at synke via HTTP — fordi der ikke var nogen vej ud.
- **Spillet fejlede ved play:** "Sorry, game did not load properly. Try again",
  og i Firefox' log: `PAGE-REJECTION: Error: Game failed to load due to
  network problems` (fra `js/index.js`).
- `getent hosts poki.com` → *Temporary failure in name resolution*;
  `ip -4 addr show eth0` viser **både** `192.168.1.50/24` (statisk) og
  `192.168.0.171/24` (DHCP), og `ip route` viser
  `default via 192.168.1.254 dev eth0` — altså default-ruten på det forkerte net.

**Årsag:** `myinit.sh` kører `timeout 15 dhclient -1 eth0`; i carrier-racen kan
den time ud, og så lægges den statiske fallback (`192.168.1.50` +
`default via 192.168.1.254`) ind. Når `ifupdown`/`dhclient` i rcS senere får den
rigtige lease, kan dens `default via 192.168.0.1` ikke overskrive den
eksisterende default-route → boksen har to adresser men kun den forkerte vej ud.

**Rettelse (i drift):**

```bash
ip route del default via 192.168.1.254 dev eth0
ip addr del 192.168.1.50/24 dev eth0
ip route replace default via 192.168.0.1 dev eth0
getent hosts poki.com            # skal svare nu
```

**Rettelse (kode, `devuan/myinit.sh`):** fallback-ruten lægges ind med
`metric 100`, så en rigtig DHCP-default (metric 0) altid vinder; DNS-linjen
vælger den default der ikke er fallback'en. Den rettede fil skal lægges på
boksen (`/root/myinit.sh`) — ellers gentager fejlen ved næste strøm-cyklus.

**Lære:** "spillet vil ikke loade" i denne opsætning kan være et
*netværksproblem i boksen*, ikke grafik. Tjek altid `ip route` + `getent hosts
<navn>` + `date` (et ur der står på 2013 betyder næsten altid ingen vej ud).

### Fælde 58: Gecko-profileren dumper KUN ved pæn lukning — og MOZ_LOG må ikke køre samtidig
Målt 25. sep 2026 (S2). Tre ting kostede hver sin kørselsrunde:

1. **`MOZ_PROFILER_SHUTDOWN` skriver kun ved en ordentlig afslutning.**
   Med `MOZ_PROFILER_STARTUP=1` så man at profileren kørte (en `SamplerThread`
   i Firefox-processen, `MOZ_PROFILER_STARTUP_SHUTDOWN`-env i `/proc/<pid>/environ`),
   men `/tmp/prof.json` blev **aldrig** skrevet — heller ikke efter 90 s — fordi
   `cyan_ab_run.sh`s oprydning sender `pkill -TERM`/`-9`. Løsning: luk browseren
   pænt med BiDi: `python3 /root/bidi_cyan.py close` (ny mode, sender
   `browser.close`). Så kom dumpet (66 MB for ~150 s ved 1 ms sampling; skrivningen
   tager ~1 min på eMMC'en, så vent på at filstørrelsen holder op med at vokse).
2. **Kør ikke `MOZ_LOG=nsRefreshDriver:5` samtidig.** 18.467 linjer på én kørsel
   udsulter main-tråden, og spillets loader melder så
   "Sorry, game did not load properly" / `Game failed to load due to network
   problems` — en **falsk positiv**. Det er samme besked som ved den ægte
   netværksfejl (fælde 57), så tjek `ip route`/`getent` *før* du tror på den.
3. **Profil-format v31 (Firefox 140) har ingen `funcTable`.** `frameTable`s
   `location`-kolonne indekserer direkte i trådens `stringTable` (ældre
   versioner: `func` → `funcTable` → `stringArray`). `prof_top.py` i repoet
   håndterer begge. Adresse-frames (`0x…`) mappes til bibliotek via profilens
   `libs`, fordi Debian stripper `libxul`/`libc`.

**Opdatering 5. nov 2026:** Pæn lukning er ikke længere den foretrukne
profildump. Med `MOZ_PROFILER_STARTUP=1` hænger Firefox efter `browser.close`,
og Web Content/Utility Process crashede i pthread-mutex, så JSON blev afkortet
til 12,6 MB. Brug i stedet:

```bash
MOZ_PROFILER_STARTUP=1 MOZ_PROFILER_STARTUP_INTERVAL=5 \
  /root/start_cyan_probe.sh

# Efter aktiv gameplay; profilering stopper og dumpes uden shutdown:
kill -USR2 <Firefox-parent-PID>
```

Filen skrives til `/home/kristian/Downloads/profile_0_<parent-pid>.json`.
Vent til filstørrelsen er stabil, og validér JSON før browseren lukkes.
`salvage_gecko_profile.py` kan lukke et afkortet JSON syntaktisk, men kan ikke
genskabe tråde, der aldrig blev skrevet.

### Fælde 59: BiDi-sessionen fra preload-klienten blokerer `browser.close`
Målt 25. sep 2026 (S2). Efter at have kørt `bidi_cyan.py preload …` (som spillet
har brug for til alpha-shim'en) kan man **ikke** lukke browseren pænt:
`browser.close` afvises med `session not created: Maximum number of active
sessions` — også når preload-klienten selv er afsluttet (og selv om scriptet
sender `session.end`), og også når klienten blev dræbt. Det er fælde 42:
sessionen frigives reelt først ved en Firefox-genstart. Målt i praksis: 8
forsøg over ~5 minutter, alle afvist.

**Konsekvens/regel:** skal du have en **pæn** afslutning (profil-dump, sidste
målinger), så kør uden preload-klient, eller accepter at profilen ikke kan
skrives. Alternativet er at genstarte Firefox og køre profilen uden klienten.

### Fælde 60: Chromium 150 på 3.10/hybris — `--use-gl=egl`, MV2 og SwiftShader
Målt 30. sep 2026 i `chromium-fps`-branchen. Tre separate fælder:

1. **`--use-gl=egl` findes ikke længere som EGL-tvang.** Chromium 150 svarer
   `Requested GL implementation (gl=egl-gles2,angle=none) not found in allowed
   implementations: [(gl=egl-angle,angle=default)]`. Brug `--use-gl=angle` og
   vælg backend med `--use-angle=...`. Den foreslåede `chromium --kiosk
   --use-gl=egl`-kommando ender derfor uden GPU.
2. **Hardware-ANGLE mod hybris fejler på config/visual-match.** Med
   `--use-angle=gles-egl` loades `/opt/hybris`-proxyen, men Chromium logger
   `No suitable EGL configs found for initialization`; med `gl-egl` kommer
   `eglInitialize OpenGLEGL failed with error EGL_NOT_INITIALIZED`. WebGL går
   derefter `lost` (37442). Det er ikke fordi hybris mangler configs —
   `es3_config_probe` viser både RGB565 og RGBA8888 med ES2/ES3.
3. **SwiftShader virker kun for simple sider.** Med
   `--use-angle=swiftshader --enable-unsafe-swiftshader` får en triviel
   WebGL-side `WebGL 2.0`; spillet får canvas og lyd, men mister konteksten,
   GPU-processen falder tilbage til `--use-gl=disabled`, og skærmen opdaterer
   kun ~5,7 gange/s. Spillet kræver desuden at
   `failIfMajorPerformanceCaveat` fjernes, ellers melder det “This browser does
   not support WebGL.”

**Bonus:** uBlock Origin 1.67 i Devuan-arkivet er Manifest V2 og afvises af
Chromium 150 (`unsupported manifest version`); `ExtensionManifestV2Availability`
hjalp ikke. Brug en MV3-adblocker eller CDP-blokering i testøjemed. Undgå
Debian-wrapperens automatiske MV2-load til målinger: start
`/usr/lib/chromium/chromium` direkte.

### Fælde 61: `MOZ_LOG_FILE` i `/root` giver ingen Firefox-log
Firefox kører som brugeren `kristian`, mens `/root` er 0700 og ikke skrivbar
for brugeren. `MOZ_LOG_FILE=/root/nsrefresh.log` starter Firefox normalt, men
der kommer ingen logfil; fejlen er tavs i den normale udskrift.

**Regel:** læg `MOZ_LOG_FILE` i `/tmp` eller under `/home/kristian`, og brug
`timestamp` som speciel MOZ_LOG-modul. Filnavnet får suffikser som
`.moz_log`, `.child-2.moz_log` osv. pr. proces. Eksempel:

```bash
MOZ_LOG=timestamp,nsRefreshDriver:5 \
MOZ_LOG_FILE=/tmp/nsrefresh.log \
  nohup /root/start_cyan_probe.sh > /root/cyan_launch.log 2>&1 &
```

### Fælde 62: Canvas-halvering under preload kan fryse spillet
Målt 5. nov 2026. Hvis `HTMLCanvasElement.prototype.width/height` patches i
BiDi-preloadet, får spillet ganske vist `516x290` backing ved `1031x580` CSS,
men Poki/Unity bliver hængende på load-skærmen med `raf=300/10s` og `draws=0`.

**Virkende måde:** start spillet normalt i `1031x580`, vent til gameplay er
stabilt, og skalér derefter canvas live via BiDi. `bidi_cyan.py` understøtter
dette med `CANVAS_SCALE_POLL=/tmp/canvas_scale_now`; filens indhold er
faktoren, fx `0.5`. Live-skaleringen holdt spillet kørende, men gav ingen FPS-
gevinst på denne stak.

### Fælde 63: PulseAudio kan gentage den sidste lydbuffer efter hård stop
Målt 5. nov 2026. Efter at Firefox var stoppet med SIGTERM under aktivt
spil, fortsatte PulseAudio med en konstant dunkende/skydende lyd. `pactl`
kunne ikke få forbindelse, og den gamle proces stod på cirka 12 % CPU.

**Regel:** send SIGTERM til kun BiDi-klienten med `CLOSE_WHEN_DONE=1`, så
klienten selv kalder `browser.close`. Hvis lydserveren alligevel hænger:
stop den fastlåste PulseAudio-PID og start den som `kristian`. Kontrollér
med `pactl list short sink-inputs`; et `auto_null`-sink alene beviser ikke
at den fysiske lyd er væk.

### Fælde 64: `gfx.logging.slow_frames` giver ikke nødvendigvis `about:support`-poster
Målt 5. nov 2026. Med `gfx.logging.slow_frames.enabled=true` og aktivt
gameplay var `about:support` tom for `Slow Frame`-poster. `FrameStats` sendes
kun for bestemte WebRender-transaktioner; game-pipelinen er root-bridge, så
denne vej kan ikke bruges som generel stage-måling.

**Brug i stedet:** Gecko-profilerens `CONTENT_FRAME_TIME`,
`CONTENT_FULL_PAINT_TIME`, `Composite #1`, `CompositeToTarget`,
`VsyncTimestamp`, `SkippedComposite` og `NumDrawCalls`-markers.

### Fælde 65: `gfx.webrender.software.opengl` er ikke hardware-WebRender
Målt 5. nov 2026. `gfx.webrender.software.opengl=true` lader SWGL-rasterizeren
bruge en OpenGL-rendercompositor. Det er stadig software-rasterisering, og på
denne boks var resultatet dårligere: 960x540 faldt fra 3,2 til 2,2
skærmopdateringer/s, og game-rAF fra 37-44/10 s til 31-32/10 s.

**Regel:** rul prefen tilbage efter testen og bland den ikke sammen med
hardware-WebRender (`layers.acceleration.disabled=false`).

### Fælde 66: vinduesstørrelse skal måles før Firefox åbner hovedvinduet
Målt 5. nov 2026. Et maksimeret Firefox-vindue kan ikke pålideligt gøres mindre
med `x_resize` bagefter, fordi openbox maximerer det igen.

**Virkende måde:** `cyan_ab_run.sh` patcher `xulstore.json` før start
(`sizemode=normal` og ønsket størrelse), starter Firefox og verificerer den
faktiske geometri med `xwininfo`. Restaurér `xulstore.json` i cleanup.

### Fælde 67: vinduesdetektion og Openbox-rammen giver falske geometrifejl
Målt 7. nov 2026 under den første fast-play-smoke-test. To små fejl fik en
korrekt start til at se forkert ud:

1. `xwininfo ... | grep -q ...` blev falsk med `set -o pipefail`, fordi
   `grep -q` lukkede røret før `xwininfo` var færdig. Gem outputtet i en
   variabel og grep i variablen i stedet.
2. Openbox' `Navigator`-klientramme kan vise 970x550, mens den underliggende
   renderflade er præcis 960x540. `x_resize` kan samtidig rapportere en
   mellemtilstand, før WM'en har anvendt størrelsen.

**Regel:** Poll den største underliggende X-vinduesflade, indtil den ønskede
bredde og højde er nået. Brug ikke den ydre Firefox-ramme som bevis på
spilstørrelsen. Den faktiske flade er også den `x11ws`-flade, som screenshot
og FPS-målinger bruger.

### Fælde 68: `pkill -x firefox-esr` efterlader Firefox-helpers som orphans
Målt 8. nov 2026. Efter et tab-crash levede en `WebExtensions`-proces fra en
tidligere Firefox-kørsel med parent PID 1 og cirka 63 % CPU. Content-, RDD-,
Socket-, Utility- og crashhelper-processer har andre procesnavne end
`firefox-esr`, så `pkill -x firefox-esr` stopper ikke hele Firefox-træet.

**Regel:** Brug `kill_firefox.sh`, som matcher den fulde `argv[0]` for både
Firefox-binæren og crashhelper. Den sender SIGTERM og derefter SIGKILL til
resterende processer. Ved testen blev syv processer stoppet, og den gamle
WebExtensions-helper krævede SIGKILL. Undgå et bredt `pkill -f`, som kan ramme
egen SSH-session (fælde 41).

### Fælde 69: EGL/X11-destroy kan få et allerede frigivet window-objekt
Målt 16. nov 2026. Firefox-lukning gav et crashreporter-vindue. Gdb fangede
`SIGSEGV` i Renderer-tråden:

```text
#0  0x20202020
#1  ws_DestroyWindow
#2  eglDestroySurface
```

Strace viste `SEGV_MAPERR` på `0x20202020`. Ved indgangen til vores
`x11ws_DestroyWindow()` var `X11NativeWindow`-objektet allerede fyldt med
allocator-data. `ws_module_info` og callback-funktionen var korrekte. Det er
derfor ikke en korrupt funktionstabel, men en livscyklusfejl mellem EGL-surface
og native window.

**Fix:** Platformen kalder `dispose()` for at flytte buffere til retired-køen,
men beholder window-objektet til procesafslutning. Dermed undgås
virtual-destructor på frigivet hukommelse, også hvis libEGL kalder destroy
flere gange eller genbruger pointeradressen. En simpel pointer-baseret guard er
ikke nok på grund af ABA-problemet.

### Fælde 70: chrony får EACCES på socket uden gruppe 3003/inet
Målt 16. nov 2026 på vendor-kernen. Chrony havde ingen reachable kilder, mens
både laptoppen og en direkte UDP/123-test fra boksen kunne hente NTP.

Strace viste:

```text
socket(AF_INET, SOCK_DGRAM|SOCK_CLOEXEC|SOCK_NONBLOCK, IPPROTO_IP)
    = -1 EACCES (Permission denied)
```

Kernen kræver Android-paranoid netværksgruppe for IPv4-sockets. Det er ikke
nok at sætte `_chrony` som supplerende medlem af `inet`, fordi chronyd rydder
supplerende grupper under privilege-drop. `_chrony` skal have **primær GID
3003**. Numeriske NTP-servere omgår samtidig en DNS-race tidligt i boot.

### Fælde 71: D-Bus kan ikke starte systemtjenester efter forkert helper-gruppe
Målt 25. nov 2026 på en nyflashet boks. Skrivebordet startede, men viste:

```text
Error initializing authority: Error calling StartServiceByName for
org.freedesktop.PolicyKit1: Failed to execute program
org.freedesktop.PolicyKit1: Permission denied
```

`polkitd` kunne køres direkte som root, og bibliotekerne var intakte. Den
fælles D-Bus-helper havde derimod:

```text
-rwsr-xr-- 4754 root:_ssh /usr/lib/dbus-1.0/dbus-daemon-launch-helper
```

`_ssh` er GID 105, men D-Bus kører som `messagebus` med GID 106. Da helperens
gruppebit kun var læs/eksekver for GID 105, kunne D-Bus ikke eksekvere den.
Samme fejl ramte `PolicyKit1`, `fi.w1.wpa_supplicant1` og
`org.freedesktop.nm_dispatcher`.

**Fix:**

```bash
chown root:messagebus /usr/lib/dbus-1.0/dbus-daemon-launch-helper
chmod 4754 /usr/lib/dbus-1.0/dbus-daemon-launch-helper
```

Efterfølgende skal filen vise `4754 root:messagebus`. `09` og
`provision_game_box.sh` håndhæver dette. En direkte kørsel som root beviser
ikke, at D-Bus kan aktivere tjenesten.

### Fælde 72: død eth0-rute blokerer WiFi efter kabeludtræk
Målt 26. nov 2026. Ethernet-kablet blev flyttet fra en kørende boks til en
anden. `eth0` stod derefter som `DOWN`/`NO-CARRIER`, men beholdt både
`192.168.0.152` og en metric-0-default-rute. `wlan0` havde en fungerende
default-rute med `metric 600`, men den blev ikke valgt:

```text
default via 192.168.0.1 dev eth0
default via 192.168.0.1 dev wlan0 ... metric 600
```

Symptomet var `Midlertidig fejl i navneopslag`. Selv `sudo` stoppede, fordi
det skulle slå maskinnavnet `geekbox` op. `sudo -h 127.0.0.1 ...` kan bruges
som nødomgåelse.

`myinit.sh` holder nu eth0 synkroniseret med carrier: adresse og default-rute
fjernes ved kabeltab, og DHCP startes igen ved kabelretur. `09` tilføjer
også `127.0.1.1 geekbox` til `/etc/hosts`.

**Bekræftet 16. dec 2026:** Da den gode boks igen blev testet sammen med den
nye, var den gamle `eth0`-adresse væk. Et `ping gnu.org` gav en midlertidig
navneopslagsfejl, som forsvandt efter WiFi blev afbrudt og genopkoblet; begge
bokse var derefter synlige på netværket.

### Fælde 73: bcmdhd giver op efter ét SDIO-power-up-forsøg
Målt 26. nov 2026. AP6354 blev tændt, men `mmc2` svarede ikke på `CMD52`
(`ETIMEDOUT`, `-110`). `bcmdhd` havde:

```c
#define POWERUP_MAX_RETRY 0
#define POWERUP_WAIT_MS 2000
```

Efter to sekunder blev driveren afregistreret for resten af booten. Samme
kernel havde tidligere bootet med `Register interface [wlan0]` og
`Firmware up`, så fejlen var intermittent SDIO-init.

En testkernel med `POWERUP_MAX_RETRY=1`, `POWERUP_WAIT_MS=5000`,
`WIFI_TURNON_DELAY=500` og `WIFI_TURNOFF_DELAY=200` virkede over to kolde
starter og blev testflashet med `DI -b`. Bygge- og flashdetaljer:
`docs/log/2026-11-26-god-boks-wifi.md`.

### Fælde 74: game-kittet er ikke hele den kørende GPU-runtime
Målt 25. nov 2026. Et 6,2 MB game-kit med Firefox-profil, proxy og scripts
var ikke tilstrækkeligt. Den kendte boks' patchede `system.img` var 262 MB
hvor `vendor_root` havde 198 MB, og kildens patchede `glxtest` var ikke i
kittet. En ny boks fik derfor `WEBGL_EXHAUSTED_DRIVERS`, selv efter at
proxy, bind-api og IMGegl-minor var rettet.

Brug kildens komplette `system.img` og GPU-biblioteker, og sammenlign SHA-256
før installation. `gpu_setup.sh` foretrækker nu `source-cache`, men store
filer skal overføres komprimeret og hash-verificeres, fordi en direkte
262 MB `scp` blev korrupt med samme størrelse.

### Fælde 75: Manglende udev-regler og tty-gruppe giver WebGL-fejl
Målt 16. dec 2026 på den nye boks. `GETCONTEXT ... type=webgl` gav `NULL`, og
Firefox loggede `FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS` og
`glxtest: ManageChildProcess failed`. `machybrisegl` skrev også
`Couldn't get a file descriptor referring to the console`.

`ls -l /dev/console /dev/ion /dev/video_state /dev/pvr_sync /dev/pvrsrvkm`
viste `root:root 0600`, og `id kristian` manglede gruppen `tty`. Den gode boks
havde fem udev-regler og `tty`-gruppen, men de var håndtilføjede og var ikke
kommet med i base-image eller provisioning.

**Fix:** reglerne ligger nu i `devuan/gpu/udev/99-*-webgl.rules`:

```text
console                   root:tty   0660
ion, video_state          root:video 0660
pvr_sync, pvrsrvkm        root:video 0660
```

De indbygges af `09`, installeres af `gpu_setup.sh` og provisioneringen og
medtages i kittet fra `export_game_kit.sh`; `07`, `09` og
`provision_game_box.sh` sikrer `kristian` i `video,tty,inet`.
`start_game_all.sh` har et idempotent rettighedsnet som ekstra værn.

### Fælde 76: Gammel IMGegl-bind-mount fra 198 MB-imaget ødelagde WebGL
Målt 16. dec 2026. Efter udev/tty-fixet fejlede WebGL stadig, og launcher-loggen
viste, at `start_game_all.sh` patchede IMGegl. `mount | grep IMGegl` viste et
bind-mount på den nye boks, men ikke på den gode.

`/root/libIMGegl.orig` var en rest fra det tidligere 198 MB
`vendor_root`-image. Launcheren brugte den til at bind-mounte en gammel patchet
`libIMGegl.so` (`6450e2…`) oven på det nye 262 MB kilde-images egen fil
(`6718ee…`). Den gode boks brugte imagets egen fil uden bind-mount og virkede.

**Fix:** IMGegl-patchning og bind-mount er fjernet fra `start_game_all.sh`.
Kun Android-`libEGL.so` bind-api-lappen er tilbage. Efter genstart og
afmontering af den gamle mount gav Firefox `GETCONTEXT ... type=webgl result=OK`
og `FAST-PLAY KLAR: 960x540`.

### Fælde 77: EDID-headerfejl blev maskeret som SUCCESS — DVI og rystelser
Målt 16. dec 2026. Skærmen stod i 1920x1080/60, men hele billedet vibrerede
i små bølger, også på et stille skrivebord uden Firefox. `fbset` og
VOP-skaleringen var korrekte; overscan-testen ændrede intet.

`dmesg` viste `[EDID] check header error`, `no CEA video mode parsed` og
`sucess output DVI`. Den gode boks læste gyldig Samsung-EDID og kørte HDMI.
Efter omstikning af HDMI-kabel og TV-indgang virkede både det oprindelige kabel
og begge indgange uden rystelser, men efter reboot kom fejlen igen — kablet var
altså ikke rodårsagen.

I `drivers/video/rockchip/hdmi/rockchip-hdmi-edid.c` returnerede
`hdmi_edid_parse_base()` altid `SUCCESS` ved header-/checksumfejl, fordi
betingelsen `extend_num < 1 && extend_num > 4` er ulogisk. Dermed blev de tre
genforsøg i `hdmi_wq_parse_edid()` og driverens tilsigtede HDMI-fallback i
`hdmi_ouputmode_select()` sprunget over; `sink_hdmi` forblev 0, og DVI blev valgt.

**Fix:** fejlen returneres nu korrekt. `build_kernel.sh` patcher kilden, og
`out/wifi-retry-edidfix/ramfs-wifi-retry-edidfix.img` indeholder både
WiFi-retry og EDID-fallback. Ved boot fejler EDID fortsat tre gange, men
driveren logger `EDID error, assume sink as HDMI` og `sucess output HDMI`.
Skærmen er stabil, og base-imaget indeholder nu denne kernel.

### Fælde 78: `upgrade_tool` v1.23 har en 100-byte stibuffer
Målt 16. dec 2026. `upgrade_tool DI -b` med en absolut billedsti på 108 tegn gav
`*** buffer overflow detected ***` i `upgrade_tool` og ingen flashning.

Binæren er den rigtige v1.23 og matcher arkivets SHA-256
`ad584e6125...`; v1.39 er Windows-værktøjet, og moderne Linux-værktøjer
fejler med `Check Chip Fail` mod RK3368. Fejlen er i
`handle_command()` (`main.cpp:3370`), som kopierer billedstien med
`__strcpy_chk` til en 100-byte buffer.

**Fix:** kør fra repo-roden med en relativ billedsti under 100 tegn:

```bash
sudo Linux_Upgrade_Tool_v1.23/Linux_Upgrade_Tool_v1.23/upgrade_tool \
  uf devuan/update_devuan.img
```

### Fælde 79: Kernelbyg på Debian 13 med 2 kerner og `/tmp` som tmpfs
Målt 17. dec 2026. `gcc-9-aarch64-linux-gnu` findes ikke i Debian 13
(Trixie). En bygning i `/tmp` fyldte den 1,9 GB store tmpfs, og `-j8` på en
2-kernet maskine oversubscribed CPU'en.

**Fix:** brug `gcc-12-aarch64-linux-gnu`, og lad `build_kernel.sh` bygge i
`devuan/gpu/kernelbuild/work/<mode>` med `JOBS=$(nproc)`. Host-`cc` bruges
desuden til at kompilere `devuan/crc32_rk_host.c` under RKFW-repakningen.

### Fælde 80: Manuel `pactl` uden `XDG_RUNTIME_DIR` autospawner en ekstra PulseAudio
Målt 16. dec 2026. Efter en manuel `pactl info` fra SSH fejlede
`ensure_audio.sh` med `en ukendt PulseAudio-proces overlevede stop`, og
`pactl` viste `Default Sink: auto_null`.

Årsagen var, at den manuelle test manglede `XDG_RUNTIME_DIR=/run/user/1000`.
PulseAudio autospawnede derfor en ekstra server i `/tmp/pulse-...` med moderne
libasound og `auto_null`, mens den rigtige server på `/run/user/1000` stadig
brugte `/opt/alsa-da` og `alsa_output.dmixer`.

**Fix:** sæt altid `XDG_RUNTIME_DIR=/run/user/1000` i manuelle
PulseAudio-kommandoer som `kristian`, og fjern kun den ekstra PID. Bekræft
den rigtige sink med `pactl list sinks short` under den korrekte runtime-sti.

---

## 5. Fejlfinding: de fem første kommandoer

Når noget ikke virker, så kør disse fem, i denne rækkefølge, **før** du begynder at tænke:

```bash
df -h /                                    # 1. er disken fuld?      (fælde 1)
pgrep -a udevd                             # 2. er der én eller to?  (fælde 2)
grep -c "Adding extended input device" /var/log/Xorg.0.log   # 3. har X mus/tastatur?
pactl list sinks short                     # 4. alsa_output.dmixer eller auto_null? (fælde 3)
/usr/local/bin/fb_overscan.py --show       # 5. kører skærmkompensationen? (fælde 4)
```

Fem kommandoer, et halvt minut, og de dækker alt hvad der er gået galt indtil nu.

Hjælper det ikke: hent framebufferen hjem som et billede og se på den. Er panelet i
billedet men ikke på skærmen, ligger fejlen efter framebufferen — chip, kabel eller
fjernsyn. Er det heller ikke i billedet, er det skrivebordet der er noget i vejen med.

---

## 7. De tre store lærepunkter

**Skift mellem at læse kode og at måle.** Vi læste driverkode i timevis og byggede en
overbevisende teori om producentens grafikdriver. Fem farvede bjælker på skærmen og ét
spørgsmål om hvad der kunne ses, væltede den på to minutter. Når en teori bliver stor og
elegant, er det tid til at måle noget simpelt.

**Kontrollér altid at en rettelse virkede — og mål det rigtige sted.** Tre gange var
rettelsen på plads uden at have nogen effekt: en genvej der pegede ingen steder, en gruppe
uden det tilhørende program, et program i en startliste der ikke måtte åbne den fil det
skulle bruge. Ingen af dem gav en fejlbesked. Og en fjerde gang målte vi vores eget
testmiljø og meldte succes for tidligt.

**Sørg for at der er logs.** Halvdelen af aftenens tidsspild skyldtes at boksen ikke havde
nogen syslog-tjeneste, og at en fuld disk gjorde selv de tomme logfiler tomme. Et system
uden logning kan ikke fejlsøges — kun gættes på.

---
