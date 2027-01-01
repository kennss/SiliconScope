# SiliconScope

[English](README.md) · **Deutsch** · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **Neu vom selben Entwickler — [SpectaShell](https://www.calidalab.ai/spectashell/):** das Terminal für KI-Agenten und der SSH-Client in einer App, für Mac, iPad und iPhone. Deine Shells laufen auf ihrem Rechner weiter; wenn Claude Code dich braucht, zeigt es dein Sperrbildschirm. Kostenlose Beta — [Mac-Download](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [Quellcode auf GitHub](https://github.com/kennss/spectashell)

**Ein Systemmonitor für Apple Silicon, der ohne sudo auskommt**: ein natives SwiftUI-Dashboard
**und** eine vollständige Menüleisten-Suite. Er erfasst auch das, was weder die Aktivitätsanzeige
noch Terminal-Monitore zeigen: **ANE (Neural Engine)**, **Media Engine** und **Speicherbandbreite**.

Den Anstoß gab der Wunsch, zu *sehen*, wie On-Device-KI- und Medien-Workloads die Beschleuniger
von Apple Silicon auslasten. Daraus ist inzwischen ein Monitor für den täglichen Einsatz geworden,
der iStat Menus ersetzen kann.

**Seit Version 4.0 behält SiliconScope auch deine *anderen* Rechner im Blick.** Ob Mac mini ohne
Bildschirm, Linux-Rechner mit GPU unter dem Schreibtisch oder gemietete Cloud-Instanz: Dort läuft
ein kleiner Agent, und die Maschine erscheint über eine verschlüsselte, gekoppelte Verbindung im
selben Dashboard. Entfernte Macs werden dabei vollständig dargestellt, **Neural Engine inklusive**.

*Darüber berichtet haben [ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/) (DE), [OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/) (US), [AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html) (JP) und [MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/) (BR).*

![SiliconScope-Dashboard](docs/img/dashboard.png)

*Ein M1 Max unter macOS 27, bei dem alle Engines gleichzeitig arbeiten: [SpectaLing](https://spectaling.calidalab.ai/) führt seine Core-ML-Modelle aus, während HandBrake ein Video kodiert. Der Workload-Klassifikator meldet **ANE (CoreML)**, die Neural Engine ist **zu 100 % aktiv und bewegt 23 GB/s**. Dieser Wert beruht auf der gemessenen Aktivzeit der Cluster (Residency) und bleibt deshalb auch unter macOS 27 aktuell, wo die Energiezähler dieses Chips nur etwa alle halbe Stunde aktualisiert werden. HandBrakes Hardware-Encoder erscheint als **Media Engine mit 10,6 GB/s**, und das Bandbreiten-Panel teilt die 54 GB/s Speicherverkehr nach Engine auf (CPU, GPU, Media, ANE). **system 49.8 W** in der Kopfzeile ist die Leistungsaufnahme des gesamten Macs. Jede Engine hat ihre eigene Farbe, Violett für die ANE, Orange für Media; was ruht, bleibt neutral. Die Leiste am unteren Rand ist **Replay** (seit 3.0): Jede Metrik wird aufgezeichnet, sodass du eine Sitzung wie mit einem Festplattenrekorder zurückspulen kannst.*

### Menüleiste: jede Metrik, wie bei iStat

Jede Karte lässt sich als eigenes Menüleisten-Element anheften (**CPU · GPU · Speicher · Netzwerk · SSD · Sensoren · Akku**), jeweils mit laufend aktualisierter Mini-Anzeige und ausführlichem Dropdown. Für jedes Element legst du die **Darstellung** fest (Balken · Verlaufsgraph · zwei Zeilen · Einzelwert · Symbol) und bestimmst, welche Messwerte es anzeigt. Eine Metrik kann so sogar doppelt auftauchen: CPU als Balken *und* als Graph. Das alles ohne sudo.

![Die Menüleisten-Suite pro Metrik](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU- / Media- / Neural-Dropdown">
  <img src="docs/img/menubar-sensors.png" width="250" alt="Temperaturen pro Kern">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="Kombiniertes SS-Cockpit — Workload, alle Engines, Trends, Top-Prozesse">
</p>

*Die ausführlichsten Dropdowns. **GPU / Media / Neural**: GPU, GPU-Speicher, ANE und Media als Live-Anzeigen, dazu ein 60-Sekunden-Verlauf mit 4 Linien. **Sensoren**: Temperaturen je Komponente aus echten **E-Core- / P-Core- / GPU- / Memory**-Sensoren (SMC-Schlüssel, für jede Chipgeneration von M1–M5 eigens zusammengestellt, sonst HID als Fallback). **SS-Cockpit**: der ganze Rechner in einem Dropdown mit Workload-Einschätzung, allen Engines, 60-Sekunden-Verläufen und den Top-Prozessen.*

![Geschwindigkeit und Effizienz lokaler Modelle messen](docs/img/benchmark.png)

*Benchmark auf Abruf: „Measure tok/s" startet eine kurze Generierung, misst Dekodiergeschwindigkeit und Energieeffizienz des Modells (**tokens/sec · tokens/Wh**) und speichert die Werte je Modell.*

> 📊 **Schon tok/s auf deinem Mac gemessen?** [Trag deine Werte in den Discussions ein](https://github.com/kennss/SiliconScope/discussions/5). Eine gemeinsam gepflegte Tabelle je Chip hilft anderen, die passende Hardware zu finden.

## Neu in 4.0

### 🛰 Fleet: deine anderen Rechner im selben Dashboard

Sobald auf einem entfernten Rechner ein Agent läuft, erscheint er in der Seitenleiste **Devices**
neben **This Mac**. Rechner im lokalen Netz findet SiliconScope per mDNS automatisch, IP-Adressen
musst du nicht eintragen.

![Die Fleet-Übersicht — alle Rechner auf einem Bildschirm](docs/img/fleet-overview.png)

*Vier Rechner auf einen Blick, jeder gerade unter Last gesetzt: dieser Mac, ein Rechner mit RTX 3090
bei **79 %** und **388 W**, ein Synology-NAS bei **53 %** und ein Cloud-Droplet, das bei **100 %**
anschlägt. Jede Kachel zeigt **GPU neben VRAM** und **CPU neben RAM** als Balken, auf Apple Silicon
zusätzlich **ANE neben Speicherbandbreite**. Jedes Metrik-Kürzel ist in der Farbe seiner Balken
eingefärbt, eine Legende ist daher überflüssig. Unten steht, was auf dem Rechner läuft: auf der
GPU-Kiste das geladene **gemma4:12b** (grün) und **4 Container**, auf dem Droplet **9 Container**.
Dieser Mac ist immer die erste Kachel.*

- **Ein entfernter Mac erscheint in genau demselben Dashboard wie der lokale**: E-/P-Kerne, GPU,
  **ANE**, Media, Speicherbandbreite, Leistungsaufnahme, Lüfter. Meines Wissens zeigt kein anderes
  Tool die **Neural Engine eines entfernten Macs** an.
- **Ein Linux-Rechner mit NVIDIA-Karte bekommt eine auf die GPU zugeschnittene Ansicht**: Auslastung,
  VRAM, Leistungsaufnahme im Verhältnis zum Limit der Karte, Temperatur – und die Fragen, die man
  Apple Silicon stellt: Ist sie **durch die Bandbreite begrenzt**, wie nah liegen die Takte am
  Maximum, und **was bremst sie** (Power-Limit, thermische Drosselung)? Dazu, was darauf läuft:
  welche Prozesse VRAM belegen, mit Skript- und Containernamen, die **Ollama**-Modelle, eine
  **ComfyUI**-Warteschlange und die **Container** mit ihrer Zahl an Neustarts. E-Kerne dichtet sie
  einer 3090 nicht an.
- **Ein Server ohne GPU** – etwa ein Cloud-Droplet mit Docker – zeigt Container, CPU, Speicher und
  Platten, und das, ohne dem Agent root-Rechte zu geben.

![Ein ferner Mac im vollen lokalen Dashboard, ANE inklusive](docs/img/fleet-remote-mac.png)

*Ein M1 Air ohne Bildschirm, von einem anderen Mac aus betrachtet: **4E+4P**-Kerne, GPU/Media/**ANE
(geschätzt)** und die tatsächliche Speicheraufteilung (**wired 1,0 / active 2,7 / compressed 0,5 GB**,
Speicherdruck 19 %). Die Sensoren melden korrekt **fanless**, statt einen Lüfterwert zu erfinden.
Karten, die ein Agent über das Netzwerk nicht füllen kann, fallen weg; vorgetäuscht wird nichts.*

![Eine Linux-GPU-Kiste: warum die Karte so läuft, wie sie läuft, und was darauf läuft](docs/img/fleet-linux.png)

*Dieselbe App, eine andere Rechnerklasse: eine RTX 3090 bei **387 / 390 W**, und warum sie so läuft:
Speicherbandbreite zu **73 % ausgelastet**, Kerntakt **1785 von 2130 MHz** in P2, gebremst vom
**Power-Limit**, denn die Karte steht an ihrer 390-W-Grenze. Wer den VRAM belegt, steht mit Namen da
– Ollamas `llama-server` mit **8,9 GB** für das geladene **gemma4:12b**, `whisper-bench` **5,4 GB**,
ComfyUI **0,4 GB** –, daneben die ComfyUI-Warteschlange, die Ollama-Modelle auf der Platte und die
Container. E-Kerne und ANE fehlen, weil dieser Rechner beides nicht hat.*

![Ein Cloud-Server ohne GPU, über Tailscale erreicht](docs/img/fleet-vps.png)

*Ein Cloud-Droplet mit 2 vCPUs bei **100 %** CPU, über Tailscale erreicht. Ohne GPU beginnt die
Seite mit dem, was darauf läuft: neun Container, gelesen über einen schreibgeschützten Docker-Proxy,
damit der Agent nie root-Rechte hat. Darunter CPU, Speicher und Platten. Wie man das einrichtet,
steht im [Fleet-Handbuch](docs/fleet.md#a-cloud-server-vps) (Englisch).*

Jede Verbindung ist **TLS-verschlüsselt und per Token authentifiziert**. Beim ersten
Verbindungsaufbau pinnt der Viewer das Zertifikat des Agents (TOFU). Ein Agent mit neuem Schlüssel
oder ein untergeschobener Agent wird deshalb abgelehnt, statt stillschweigend als vertrauenswürdig
zu gelten.

![This Mac unverändert, mit der neuen Devices-Seitenleiste](docs/img/fleet-sidebar.png)

*Wer nur einen Mac nutzt, merkt davon nichts: Das Dashboard ist dasselbe, lediglich ergänzt um die
einklappbare Seitenleiste **Devices**. Klappst du sie ein, sieht alles exakt so aus wie in 3.x.*

#### Einen Agent installieren

Ein Befehl, unter Linux und macOS derselbe:

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

Am Ende steht ein `sscope://pair…`-Link. Füge ihn in der App unter **Add machine…** ein, und die
Maschine ist in einem Schritt hinzugefügt *und* gekoppelt. Für einen Mac, an dem du selbst sitzt,
brauchst du keinen Agent: **Settings → Share this Mac to Fleet**.

**📖 [Fleet-Handbuch](docs/fleet.md)** (Englisch) – Macs ohne Bildschirm, Linux-GPU-Rechner, ein
Cloud-Server über Tailscale, ohne dem Agent root zu geben, Intel-Macs, Windows, Token wechseln, Agent
entfernen und was zu tun ist, wenn eine Maschine keine Verbindung bekommt.

## Neu in 3.0

### 🧠 Prozess-Inspektor: Metriken je Prozess, ohne sudo

Ein Klick auf einen Prozess öffnet den Inspektor. Er zeigt, was die Aktivitätsanzeige nicht kann:
**CPU (P/E-Aufteilung) · IPC · Leistung pro Prozess (W) · Speicher · Disk**, jeweils mit
Live-Sparkline. Dazu kommt das eine Signal, das sonst kein Tool pro Prozess ausweist: der
**Neural-Engine-Speicher**. So siehst du genau, welche App die ANE nutzt und wie viel Speicher sie
dort belegt.

![Prozess-Inspektor — CPU, IPC, Leistung und Neural-Engine-Speicher pro Prozess](docs/img/inspector.png)

*Rechts läuft live eine App für On-Device-Transkription: 65 % CPU bei **2,43 IPC**, **0,64 W** und
**762 MB Neural-Engine-Speicher**. Diesen ANE-Speicherbedarf zeigt kein anderer Monitor pro Prozess
an. Beschleuniger, die macOS nur systemweit meldet (GPU / ANE-Leistung / Media / Bandbreite), sind
entsprechend gekennzeichnet; erfundene Werte pro Prozess gibt es nicht.*

### ⏺ Aufzeichnen & Abspielen: ein Rekorder für die Messwerte deines Macs

Nach einem Klick auf **Record** schreibt SiliconScope jede Metrik (CPU, GPU, ANE, Media, Bandbreite,
Leistung, Sensoren, Prozesse) in eine kompakte `.ssrec`-Datei. Anschließend spielst du das gesamte
Dashboard mit **Play / Pause / Scrub / Geschwindigkeit** ab und erwischst so auch eine Lastspitze,
die längst vorbei war, als du hingeschaut hast. Alle Daten bleiben auf deinem Mac. Eine Aufzeichnung
lässt sich exportieren, um sie weiterzugeben oder später mit einem anderen Durchlauf zu vergleichen.

![Die Replay-Leiste — Play / Pause / Einzelschritt, Scrubben, Geschwindigkeit und Save](docs/img/replaybar.png)

*Die Replay-Leiste: Play / Pause / Einzelschritt, in der Zeitleiste spulen, Geschwindigkeit ändern und die Aufzeichnung speichern.*

## Warum ich es gebaut habe

SiliconScope entstand, während ich an **[Spectalo](https://spectalo.calidalab.ai/)** arbeitete,
einem Videoplayer mit On-Device-KI. Um zu sehen, wie er den Chip tatsächlich auslastet, hatte ich
ständig zwei Monitore gleichzeitig offen, und keiner passte wirklich:

- **asitop / NeoAsitop** lieferten zwar die Werte auf Chip-Ebene, aber die TUI war unansehnlich
  und detailarm.
- **btop** war schön und informationsdicht, zeigte aber ausgerechnet das nicht, was ich brauchte:
  **ANE (Neural Engine), Media Engine und Speicherbandbreite**.

Beide Fenster nebeneinander offen zu halten, war mühsam und kostete Bildschirmfläche. Zunächst
wollte ich NeoAsitop und btop forken, um die Lücken zu stopfen. Dann habe ich mich entschieden, es
gleich richtig zu machen: **eine einzige native, gut lesbare Oberfläche**, die die für Apple Silicon
spezifischen Signale zeigt und auch ohne Vorliebe fürs Terminal verständlich ist.

Also habe ich es gebaut.

Als es fertig war, war klar, dass ich mich endlich von **iStat Menus** verabschieden konnte, das
jahrelang mein Systemmonitor für den Alltag gewesen war. Dafür steht **2.0**: die Version, mit der
SiliconScope die vollständige Menüleisten-Suite, Sensoren je Komponente und die Anzeige der
Akkugesundheit bekam, die es brauchte, um iStat zu ersetzen.

## Installation

Am einfachsten geht es mit **Homebrew**:

```sh
brew install --cask siliconscope
```

Alternativ lädst du das DMG herunter: **[⬇ Neuestes DMG herunterladen](https://github.com/kennss/SiliconScope/releases/latest)**. Danach:

1. Das heruntergeladene `SiliconScope-*.dmg` öffnen
2. **SiliconScope** in den Ordner **Programme** ziehen
3. Die App starten

Die App ist mit einer Developer ID signiert und **von Apple notarisiert**, Gatekeeper warnt beim
Öffnen also nicht. Voraussetzung sind **macOS 14+ · Apple Silicon**. Updates installiert die App
danach **selbst** (Sparkle); ein DMG musst du also nie wieder von Hand herunterladen.

> **Vorabversionen von macOS (Betas) werden nicht unterstützt.** Für dieses Projekt gibt es genau
> einen Mac, und auf dem läuft die finale Version. Was in einer Developer-Beta passiert, lässt sich
> hier also weder nachstellen noch überprüfen. Meldungen aus Betas sind trotzdem willkommen und haben
> schon geholfen: SiliconScope liest private IOReport-Schnittstellen, die Apple zwischen einzelnen
> Builds umbenennt, und eine früh entdeckte Umbenennung ist behoben, bevor sie alle trifft.
> Korrekturen erscheinen aber erst zur finalen macOS-Version, nicht für einen Beta-Seed.

Du willst selbst bauen? Die Anleitung steht unter [Build & run](README.md#build--run) im englischen README.

Die Messschicht ist eine Swift-Bibliothek, `SiliconScopeCore`, die du in eigene Tools einbinden kannst. Siehe [Using SiliconScopeCore as a library](docs/library.md) (Englisch). Eine stabile API ist sie nicht.

### Auf einem Android-Handy

Deine Rechner auch auf dem Handy im Blick: **[⬇ APK herunterladen](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)**
(ab Android 7). Das ist eine erste Testversion. Sie zeigt, was die Maschinen in deiner Fleet gerade
tun, und steuert nichts.

1. Öffne die APK auf dem Handy. Beim ersten Mal fragt Android, ob dein Browser Apps installieren darf.
2. Schalte auf dem Mac in SiliconScope 5.0 oder neuer **Settings → Share this Mac to Fleet** ein und
   klicke auf **Show QR Code**. Bei einer anderen gekoppelten Maschine geht das per Rechtsklick unter
   **Devices**.
3. Tippe in der App auf **+** und dann auf **Scan QR code**.

Das Handy verbindet sich direkt mit deinen Rechnern, über dein eigenes Netz oder Tailscale. Die App
aktualisiert sich nicht selbst; neue Versionen erscheinen auf der [Release-Seite](https://github.com/kennss/SiliconScope/releases).

## Hauptfunktionen

- **Prozess-Inspektor** *(seit 3.0)*: nimmt einen einzelnen Prozess in den Fokus und zeigt CPU
  (P/E-Aufteilung), IPC, Leistung pro Prozess **(W)**, Speicher, Disk und **Neural-Engine-Speicher**,
  alles ohne sudo
- **Aufzeichnen & Abspielen** *(seit 3.0)*: zeichnet jede Metrik in eine `.ssrec`-Datei auf und
  spielt das Dashboard wie ein Festplattenrekorder mit **Play / Pause / Scrub / Geschwindigkeit** ab
- **AI-Workload-Ansicht**: ein Engpass-Klassifikator (*bandwidth-bound* / *compute-bound* /
  *thermal-throttled* / *memory-pressured*), der sich an der spezifizierten maximalen
  Speicherbandbreite des jeweiligen Chips orientiert. Er beantwortet die Frage: „Was bremst mein
  lokales LLM gerade aus?"
- **Trennung von E- und P-Kernen**: Auslastung je Cluster plus echte DVFS-Frequenzen
- **GPU**: Auslastung, Leistungsaufnahme, Frequenz
- **ANE & Media Engine**: Aktivität der Neural Engine (gemessene Cluster-Residency),
  Leistungsaufnahme und Speicherverkehr, dazu die Bandbreite der Medien-Codecs; hier hebt sich
  SiliconScope von anderen Monitoren ab
- **Speicherbandbreite**: CPU / GPU / Media / ANE / gesamt in GB/s (bei lokalen LLMs das
  entscheidende Signal für Engpässe)
- **Speicher**: gestapelter Balken aus Wired / Active / Compressed / Free, dazu Warnungen von macOS
  bei hohem **Speicherdruck**
- **Netzwerk** ↑/↓ und **Festplatte** (Lesen/Schreiben, freier Platz) mit Live-Graphen
- **Temperaturen je Komponente**: echte **E-Core- / P-Core- / GPU- / Memory**-Sensoren über
  SMC-Schlüssel, die für jede Generation eigens zusammengestellt sind (M1–M5, sonst HID-Fallback),
  Lüfterdrehzahl (RPM), thermischer Druck und **Erkennung von GPU-Throttling** (ob der Takt unter
  thermischem Druck unter dem gleitenden Spitzenwert bleibt)
- **Akku**: Ladezustand, **Akkugesundheit in %, Ladezyklen, Zustand** (AppleSmartBattery)
- **Leistungsaufnahme**: je Domäne CPU / GPU / ANE / DRAM / SoC sowie Akku
- **Prozesse**: sortieren, filtern, beenden und **per Klick inspizieren** (scrollbar innerhalb der
  Karte)
- **Menüleisten-Elemente je Metrik**: CPU / GPU / Speicher / Netzwerk / SSD / Sensoren / Akku lassen
  sich jeweils als eigene Anzeige mit Dropdown anheften (plus die kombinierte „SS"-Cockpit-Anzeige)
- **Automatische Updates**: eingebauter Sparkle-Updater, „Check for Updates…" im Menü
- **Kein `sudo` nötig.**

## Mitwirkende

**Die meisten Chips, die SiliconScope korrekt ausliest, sind Chips, auf denen es nie gelaufen ist.**
Dieses Projekt besitzt einen einzigen M1 Max. Dass M2 Max, M4 Max, M5 Max und Intel unterstützt
werden, verdankt es Leuten, die auf ihrer eigenen Hardware so sorgfältig gemessen haben, dass nichts
geraten werden musste. Andere haben Teile der App selbst geschrieben – den Namen, den
KI-Workload-Klassifikator, den Windows-Agent – oder Zahlen gefunden, die falsch waren, ohne falsch
auszusehen.

**👥 [Wer was beigetragen hat](CONTRIBUTORS.md)** (Englisch)

## Verwandtes Projekt

**[Spectalo](https://spectalo.calidalab.ai/)** ist ein schöner Videoplayer, der Untertitel und
Übersetzungen per KI **On-Device** erzeugt (Whisper + Apple Intelligence). Er stammt ebenfalls von
Calida Lab, und SiliconScope ist bei der Arbeit daran entstanden. Die offene Beta über TestFlight
ist kostenlos, und es gilt derselbe Grundsatz: Nichts verlässt dein Gerät.

<a href="https://spectalo.calidalab.ai/"><img src="docs/img/spectalo-library.jpg" width="520" alt="Spectalo — On-Device-KI-Videoplayer"></a>

---

👉 Die Build-Anleitung, wie das Ganze ohne sudo funktioniert (IOReport / SMC / HID), und
technische Hintergründe findest du im **[englischen README](README.md)**.


### Mehr von Calida Lab

Software, die lokal auf dem Gerät läuft und den Datenschutz an erste Stelle setzt, überwiegend für Apple Silicon:

- **[SpectaShell](https://www.calidalab.ai/spectashell/)**: Terminal für KI-Agenten und SSH-Client in einer App (Mac/iPad/iPhone). Shells laufen auf dem Host weiter, auch wenn das WLAN abbricht, der Rechner schläft oder du die App beendest; fragt Claude Code nach einer Erlaubnis, antwortest du direkt vom Sperrbildschirm des iPhones. Normales SSH auf Port 22, kein Konto, Schlüssel hinter Face ID; Open Source sind die [App](https://github.com/kennss/spectashell) (GPL-3.0) und ihr [Keeper](https://github.com/kennss/spectashell-keeper) (Apache 2.0). Kostenlose Beta.
- **[SpectaLing](https://spectaling.calidalab.ai/)**: Transkription direkt auf dem Gerät, dazu Live-Übersetzung und Simultandolmetschen (Mac/iPad). Eine datenschutzfreundliche Alternative zu MacWhisper.
- **[SpectArk](https://spectark.calidalab.ai/)**: versionierte Echtzeit-Backups für die Mac-Ordner, die dir wichtig sind. Jede Änderung ist binnen Sekunden gesichert, mit Wiederherstellungspunkten wie bei Time Machine, auf jeder beliebigen Festplatte oder jedem NAS.
- **[SpectaBooks](https://spectabooks.calidalab.ai/)**: ein Reader für die Bücher, die du bereits besitzt. Text, EPUB, PDF und Comics aus eigenen Ordnern, iCloud Drive oder Google Drive; die Leseposition wird zwischen iPhone, iPad und Mac synchronisiert, Vorlesen und Übersetzen laufen direkt auf dem Gerät.
- **[SnowChat](https://snowchat.calidalab.ai/)**: Ende-zu-Ende-verschlüsselter Messenger auf Basis unserer eigenen Bibliothek für das Signal-Protokoll.
- **[SnowClaw](https://snowclaw.calidalab.ai/)**: eine Referenzarchitektur für agentische KI, die die Privatsphäre wahrt (Arbeitspapier).

## Lizenz

MIT © 2026 Kennt Kim — siehe [LICENSE](LICENSE).

Der Name **SiliconScope** und das App-Symbol fallen nicht unter die MIT-Lizenz. Wer eine veränderte
Fassung weitergibt, verwendet bitte einen anderen Namen und ein anderes Symbol.

**→ [www.calidalab.ai](https://www.calidalab.ai/)** · [@kennss](https://github.com/kennss)


Verbesserungsvorschläge für die deutsche Fassung sind jederzeit willkommen, am liebsten als PR.
