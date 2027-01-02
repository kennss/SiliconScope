# SiliconScope

[English](README.md) · **Deutsch** · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="SiliconScope für den Mac herunterladen"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="App für iPhone und iPad über TestFlight"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="Android-App herunterladen"></a>

Von Apple notarisiert, aktualisiert sich selbst. Mit Homebrew: `brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **Neu vom selben Entwickler — [SpectaShell](https://www.calidalab.ai/spectashell/):** das Terminal für KI-Agenten und der SSH-Client in einer App, für Mac, iPad und iPhone. Deine Shells laufen auf ihrem Rechner weiter; wenn Claude Code dich braucht, zeigt es dein Sperrbildschirm. Kostenlose Beta — [Mac-Download](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [Quellcode auf GitHub](https://github.com/kennss/spectashell)

**Sieh, was dein Mac mit Apple Silicon wirklich tut, ganz ohne `sudo`.** SiliconScope ist ein natives
Dashboard mit einem kompletten Satz Menüleisten-Anzeigen. Neben CPU, GPU, Speicher, Leistung und
Temperaturen zeigt es, was der Aktivitätsanzeige und Terminal-Monitoren fehlt: die **Neural Engine**,
die **Media Engine** und die **Speicherbandbreite**.

Auch deine anderen Rechner hat es im Blick. Macs, Linux-Rechner mit GPU und Server erscheinen über eine
verschlüsselte Verbindung im selben Fenster, und iPhone, iPad oder ein Android-Handy
können sie alle anzeigen.

*Darüber berichtet haben [ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/) (DE), [OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/) (US), [AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html) (JP) und [MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/) (BR).*

![SiliconScope-Dashboard](docs/img/dashboard.png)

*Ein M1 Max, auf dem alle Einheiten arbeiten: [SpectaLing](https://spectaling.calidalab.ai/) führt Core-ML-Modelle aus, während
HandBrake ein Video kodiert. Die **Neural Engine** ist zu 100 % aktiv und bewegt 23 GB/s, die **Media
Engine** 10,6 GB/s, und der ganze Mac zieht 49,8 W.*

## Installation

```sh
brew install --cask siliconscope
```

Oder **[⬇ das neueste DMG herunterladen](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)**, öffnen und **SiliconScope** in den Ordner **Programme**
ziehen. Die App ist signiert und **von Apple notarisiert** und aktualisiert sich danach selbst.

Voraussetzung ist **macOS 14 oder neuer auf Apple Silicon**. Dazu gibt es eine
[App für iPhone, iPad und Android](#auf-handy-oder-ipad) und einen kleinen
[Agent](#fleet-deine-anderen-rechner) für die anderen Rechner, die du beobachten willst.

> **Vorabversionen von macOS (Betas) werden nicht unterstützt.** Für dieses Projekt gibt es genau
> einen Mac, und auf dem läuft die finale Version. Was in einer Developer-Beta passiert, lässt sich
> hier also weder nachstellen noch überprüfen. Meldungen aus Betas sind trotzdem willkommen und haben
> schon geholfen: SiliconScope liest private IOReport-Schnittstellen, die Apple zwischen einzelnen
> Builds umbenennt, und eine früh entdeckte Umbenennung ist behoben, bevor sie alle trifft.
> Korrekturen erscheinen aber erst zur finalen macOS-Version, nicht für einen Beta-Seed.

## Auf deinem Mac

- **CPU**, getrennt nach E- und P-Kernen, jeweils mit dem tatsächlichen Takt
- **GPU**: Auslastung, Leistung, Takt und Drosselung, wenn der Takt gesenkt wird
- **Neural Engine und Media Engine**: wie beschäftigt sie sind und wie viele Daten sie bewegen
- **Speicher**: Wired, Active, Compressed und Free, Speicherdruck und **Bandbreite je Einheit**
- **Leistung** von CPU, GPU, Neural Engine, Speicher und dem ganzen Mac
- **Temperaturen** je Kerngruppe, GPU und Speicher, dazu die Lüfter
- **Netzwerk, Laufwerke und Batterie**, mit Batteriezustand und Ladezyklen
- **Prozesse**: sortieren, filtern, beenden und per Klick genauer ansehen

### In der Menüleiste

Jede Karte lässt sich als eigene Anzeige in die Menüleiste legen: CPU, GPU, Speicher, Netzwerk, SSD,
Sensoren oder Batterie. Du bestimmst für jede, wie sie aussieht (Balken, Verlauf, zwei Zeilen, ein Wert
oder ein Symbol) und welche Werte sie zeigt.

![Die Anzeigen in der Menüleiste](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="Menü für GPU, Media Engine und Neural Engine">
  <img src="docs/img/menubar-sensors.png" width="250" alt="Temperatur jedes Kerns und die Lüfter">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="Der ganze Mac in einem Menü">
</p>

### Was dein lokales Modell ausbremst

Die Karte **AI Workload** sagt, welche Einheit arbeitet und was sie begrenzt: Speicherbandbreite,
Rechenleistung, Hitze oder Speicherdruck, gemessen an dem, was dein Chip kann. Die Karte **AI Runtime**
zeigt das geladene Modell und wie groß ein weiteres höchstens sein darf. **Measure tok/s** erzeugt einmal
einen kurzen Text und nennt **Token pro Sekunde** und **Token pro Wattstunde**.

![Tempo und Effizienz eines lokalen Modells](docs/img/benchmark.png)

Selbst gemessen? [Trag deine Werte in den Discussions ein](https://github.com/kennss/SiliconScope/discussions/5): Eine Tabelle je Chip hilft anderen
bei der Wahl ihrer Hardware.

### Ein einzelner Prozess

Ein Klick auf einen Prozess öffnet den **Inspector**: CPU auf P- und E-Kernen, Befehle pro Takt (IPC),
Leistung in Watt, Speicher, Laufwerk und der **Speicher der Neural Engine**. So siehst du, welche App die
ANE nutzt. GPU, Media Engine und Bandbreite meldet macOS nur für den ganzen Mac, und so sind sie auch
beschriftet.

![Der Inspector für einen Prozess](docs/img/inspector.png)

### Aufzeichnen und wiedergeben

**Record** speichert alle Messwerte in einer Datei auf deinem Mac. Später spielt das ganze Dashboard sie
wieder ab: anhalten, schrittweise weitergehen, spulen, Tempo ändern. Praktisch für eine Spitze, die schon
vorbei war, bevor du hingesehen hast.

![Die Steuerung der Wiedergabe](docs/img/replaybar.png)

## Fleet: deine anderen Rechner

Starte auf einem anderen Rechner einen kleinen Agent, und er erscheint neben This Mac. Rechner in deinem
Netzwerk werden von selbst gefunden.

![Alle Rechner auf einem Bildschirm](docs/img/fleet-overview.png)

| Rechner | Was du siehst |
|---|---|
| **Ein anderer Mac** | Dasselbe Dashboard wie bei deinem eigenen, Neural Engine inklusive |
| **Linux mit NVIDIA-Karte** | Auslastung, VRAM, Leistung und Temperatur, **was die Karte ausbremst**, welcher Prozess oder Container ihren Speicher belegt, Ollama-Modelle und die ComfyUI-Warteschlange |
| **Server oder NAS** | CPU, Speicher, Laufwerke und Container; CPU- und Speichertemperaturen, sofern Sensoren da sind |
| **Intel-Mac, Windows** | CPU und Speicher und was der Rechner sonst noch meldet |

![Ein Linux-Rechner mit GPU und was darauf läuft](docs/img/fleet-linux.png)

*Eine RTX 3090 bei 387 von 390 W. Ihren Takt begrenzt das **Leistungslimit**, ihren Speicher teilen sich
Ollama, ein Whisper-Server und ComfyUI.*

Ein Befehl installiert den Agent, unter Linux wie unter macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

Er gibt einen `sscope://pair…`-Link aus. Füge ihn unter **Add machine…** ein, und der Rechner ist
hinzugefügt und gekoppelt. Ein Mac, an dem du selbst sitzt, braucht keinen Agent: Schalte dort
**Settings → Share this Mac to Fleet** ein.

Der Agent meldet nur; ändern lässt sich über ihn nichts. Jede Verbindung ist verschlüsselt und braucht das
Token des Rechners, und ein Rechner mit geändertem Zertifikat wird abgewiesen.

**📖 [Fleet-Handbuch](docs/fleet.md)** (Englisch): Macs ohne Bildschirm, GPU-Rechner, Cloud-Server über
Tailscale ohne root, Intel-Macs, Windows und was zu tun ist, wenn sich ein Rechner nicht verbindet.

<a id="auf-einem-android-handy"></a>

### Auf Handy oder iPad

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="Vier Rechner auf dem Handy">
  <img src="docs/img/phone-gpu.png" width="260" alt="Ein Linux-Rechner mit GPU auf dem Handy">
  <img src="docs/img/phone-mac.png" width="260" alt="Ein Mac auf dem Handy">
</p>

Deine Rechner auch auf dem Handy oder iPad im Blick:

- **iPhone und iPad**: **[an der Beta über TestFlight teilnehmen](https://testflight.apple.com/join/EhqYGfw2)** (ab iOS 15). Ein iPad mit
  iPadOS 17 oder neuer zeigt dieselben Ansichten wie die Mac-App.
- **Android**: **[⬇ APK herunterladen](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)** (ab Android 7). Beim ersten Mal fragt Android, ob dein
  Browser Apps installieren darf. Diese App aktualisiert sich nicht selbst; neue Versionen erscheinen
  auf der [Release-Seite](https://github.com/kennss/SiliconScope/releases).

Beides sind erste Testversionen. Sie zeigen, was die Maschinen in deiner Fleet gerade tun, und steuern
nichts.

1. Schalte auf dem Mac in SiliconScope 5.0 oder neuer **Settings → Share this Mac to Fleet** ein und
   klicke auf **Show QR Code**. Bei einer anderen gekoppelten Maschine geht das per Rechtsklick unter
   **Devices**.
2. Tippe in der App auf **+** und dann auf **Scan QR code**.

Die App verbindet sich direkt mit deinen Rechnern, über dein eigenes Netz oder Tailscale.

## Wenn ein Rechner dich braucht: SpectaShell

Fleet zeigt, was ein Rechner tut. Um einzugreifen, brauchst du dort eine Shell.
**[SpectaShell](https://www.calidalab.ai/spectashell/)** ist mein Terminal und SSH-Client für Mac, iPad und
iPhone.

- **Deine Shells laufen weiter** auf ihrem Rechner, wenn die Verbindung abbricht, das iPad schläft oder du
  die App beendest, und sind auf jedem deiner Geräte samt Bildschirminhalt wieder da.
- **Du siehst, wenn Claude Code oder Codex auf dich wartet**, auch auf dem Sperrbildschirm des iPhones.
- Es ist ganz normales SSH, ein Konto brauchst du nicht.

Kostenlose Beta: [Mac-Download](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) ·
[TestFlight für iPad und iPhone](https://testflight.apple.com/join/wMgwwcKb) · [Quellcode](https://github.com/kennss/spectashell)

![SpectaShell auf dem Mac: Claude Code und Codex warten auf eine Antwort, daneben die Seite, an der sie arbeiten](docs/img/spectashell-mac.jpg)

## Warum ich es gebaut habe

Ich arbeitete an einer App mit KI auf dem Gerät und hatte ständig zwei Monitore offen, um zu sehen, wie sie
den Chip nutzt. **asitop** und **NeoAsitop** kannten die Werte des Chips, aber kaum mehr. **btop** war schön
und dicht, sah aber weder Neural Engine noch Media Engine noch Speicherbandbreite. Also habe ich eine native
App gebaut, die beides zeigt, auch für Leute, die nicht im Terminal leben. Auf meinem eigenen Mac hat sie
inzwischen iStat Menus abgelöst.

## Wie es funktioniert

Die Werte stammen aus Apples privatem Framework **IOReport**, dem **SMC**, HID-Sensoren und öffentlichen
Systemaufrufen, alles ohne `sudo`. Was sich nicht lesen lässt, bleibt leer und wird nicht geschätzt. Es gibt
keine Telemetrie: Die App verbindet sich nur, um nach Updates zu suchen, und mit den Rechnern, die du
hinzufügst.

Mehr dazu unter **📖 [How SiliconScope reads the chip](docs/how-it-works.md)** (Englisch). Wegen dieser
privaten Schnittstellen kann die App nicht in den Mac App Store.

Du willst selbst bauen? Die Anleitung steht unter [Build & run](README.md#build--run) im englischen README.

Die Messschicht ist eine Swift-Bibliothek, `SiliconScopeCore`, die du in eigene Tools einbinden kannst. Siehe [Using SiliconScopeCore as a library](docs/library.md) (Englisch). Eine stabile API ist sie nicht.

Am meisten hilft eine Messung von einem Chip, den dieses Projekt nicht besitzt. Ein Befehl erstellt sie; mehr
dazu in [CONTRIBUTING.md](CONTRIBUTING.md) (Englisch).

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## Mitwirkende

**Die meisten Chips, die SiliconScope korrekt ausliest, sind Chips, auf denen es nie gelaufen ist.**
Dieses Projekt besitzt einen einzigen M1 Max. Dass M2 Max, M3 Ultra, M4 Max, M5 Max, M5 Ultra und Intel unterstützt
werden, verdankt es Leuten, die auf ihrer eigenen Hardware so sorgfältig gemessen haben, dass nichts
geraten werden musste. Andere haben Teile der App selbst geschrieben – den Namen, den
KI-Workload-Klassifikator, den Windows-Agent – oder Zahlen gefunden, die falsch waren, ohne falsch
auszusehen.

**👥 [Wer was beigetragen hat](CONTRIBUTORS.md)** (Englisch)

## Mehr von Calida Lab

Software, die lokal auf dem Gerät läuft und den Datenschutz an erste Stelle setzt, überwiegend für Apple Silicon:

- **[SpectaLing](https://spectaling.calidalab.ai/)**: Transkription direkt auf dem Gerät, dazu Live-Übersetzung und Simultandolmetschen (Mac/iPad). Eine datenschutzfreundliche Alternative zu MacWhisper.
- **[SpectArk](https://spectark.calidalab.ai/)**: versionierte Echtzeit-Backups für die Mac-Ordner, die dir wichtig sind. Jede Änderung ist binnen Sekunden gesichert, mit Wiederherstellungspunkten wie bei Time Machine, auf jeder beliebigen Festplatte oder jedem NAS.
- **[SpectaBooks](https://spectabooks.calidalab.ai/)**: ein Reader für die Bücher, die du bereits besitzt. Text, EPUB, PDF und Comics aus eigenen Ordnern, iCloud Drive oder Google Drive; die Leseposition wird zwischen iPhone, iPad und Mac synchronisiert, Vorlesen und Übersetzen laufen direkt auf dem Gerät.
- **[SnowChat](https://snowchat.calidalab.ai/)**: Ende-zu-Ende-verschlüsselter Messenger auf Basis unserer eigenen Bibliothek für das Signal-Protokoll.
- **[SnowClaw](https://snowclaw.calidalab.ai/)**: eine Referenzarchitektur für agentische KI, die die Privatsphäre wahrt (Arbeitspapier).
- **[Spectalo](https://spectalo.calidalab.ai/)**: ein Videoplayer mit Untertiteln und Übersetzungen durch KI auf dem Gerät.

## Lizenz

MIT © 2026 Kennt Kim — siehe [LICENSE](LICENSE).

Der Name **SiliconScope** und das App-Symbol fallen nicht unter die MIT-Lizenz. Wer eine veränderte
Fassung weitergibt, verwendet bitte einen anderen Namen und ein anderes Symbol.

**→ [www.calidalab.ai](https://www.calidalab.ai/)** · [@kennss](https://github.com/kennss)

Verbesserungsvorschläge für die deutsche Fassung sind jederzeit willkommen, am liebsten als PR.
