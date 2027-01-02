# SiliconScope

**English** · [Deutsch](README.de.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="Download SiliconScope for Mac"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="Get the iPhone and iPad app on TestFlight"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="Download the Android app"></a>

Signed and notarized by Apple, and updates itself. With Homebrew: `brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **New from the same developer — [SpectaShell](https://www.calidalab.ai/spectashell/):** the terminal for AI agents and the SSH client, in one app for Mac, iPad and iPhone. Your shells keep running on their machine; when Claude Code needs you, your lock screen says so. Free beta — [Mac download](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [Source on GitHub](https://github.com/kennss/spectashell)

**See what your Apple Silicon Mac is really doing, without `sudo`.** SiliconScope is a native
dashboard and a full set of menu-bar items. Beside CPU, GPU, memory, power and temperatures it shows
what Activity Monitor and terminal monitors don't: the **Neural Engine**, the **Media Engine** and
**memory bandwidth**.

It watches your other machines too. Macs, Linux GPU boxes and servers join the same window over an
encrypted connection, and an iPhone, iPad or Android phone can show them all.

*Featured on [OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/) (US), [AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html) (JP), [ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/) (DE) and [MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/) (BR).*

![SiliconScope dashboard](docs/img/dashboard.png)

*An M1 Max with every engine busy: [SpectaLing](https://spectaling.calidalab.ai/) runs Core ML models
while HandBrake encodes video. The **Neural Engine** is 100 % active and moves 23 GB/s, the **Media
Engine** 10.6 GB/s, and the whole Mac draws 49.8 W.*

## Install

```sh
brew install --cask siliconscope
```

Or **[⬇ download the latest DMG](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)**, open it and
drag **SiliconScope** into **Applications**. It is signed and **notarized by Apple**, and updates
itself from then on.

Requires **macOS 14 or later on Apple Silicon**. There is also an
[app for iPhone, iPad and Android](#on-your-phone-or-ipad), and a small
[agent](#fleet-your-other-machines) for the other machines you want to watch.

> **Pre-release macOS is not supported.** This project has one Mac and it runs the release
> version, so a developer beta cannot be reproduced or verified here. Reports from one are
> still welcome and have already been useful — SiliconScope reads private IOReport interfaces
> that Apple renames between builds, and a rename found early is a rename fixed before it
> reaches everyone — but fixes land when the OS ships, not against a beta seed.

## On your Mac

- **CPU** split into E-cores and P-cores, each with its real clock speed
- **GPU**: use, power, clock, and throttling when the clock is held down
- **Neural Engine and Media Engine**: how busy they are and how much memory they move
- **Memory**: wired, active, compressed and free, pressure, and **bandwidth per engine**
- **Power** for the CPU, GPU, Neural Engine, memory and the whole Mac
- **Temperatures** per core group, GPU and memory, plus fans
- **Network, disks and battery**, including battery health and cycle count
- **Processes**: sort, filter, quit, and click one to inspect it

### In the menu bar

Pin any card as its own menu-bar item: CPU, GPU, Memory, Network, SSD, Sensors or Battery. Choose how
each one is drawn (bars, graph, two lines, one value or an icon) and which readings it shows.

![The menu-bar items](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU, Media Engine and Neural Engine dropdown">
  <img src="docs/img/menubar-sensors.png" width="250" alt="Temperature of each core, and the fans">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="The whole Mac in one dropdown">
</p>

### What is limiting your local model

The **AI Workload** card says which engine is working and what holds it back: memory bandwidth,
compute, heat or memory pressure. It is judged against what your chip can do. The **AI Runtime** card
shows the model that is loaded and the largest one that would still fit. **Measure tok/s** runs one
short generation and reports **tokens per second** and **tokens per watt-hour**.

![A local model's speed and efficiency](docs/img/benchmark.png)

Measured yours? [Post it in Discussions](https://github.com/kennss/SiliconScope/discussions/5): a table
per chip helps others choose hardware.

### One process at a time

Click a process to open the **Inspector**: its CPU on P- and E-cores, instructions per cycle, power in
watts, memory and disk, and its **Neural Engine memory**, which shows which app is using the ANE.
macOS reports GPU, Media Engine and bandwidth for the whole Mac only, and they are labelled that way.

![The Inspector on one process](docs/img/inspector.png)

### Record and replay

**Record** saves every metric to a file on your Mac. Open it later and the whole dashboard plays back:
pause, step, scrub, change the speed. Useful for a spike that was over before you looked.

![The Replay controls](docs/img/replaybar.png)

## Fleet: your other machines

Run a small agent on another machine and it appears beside This Mac. Machines on your network are
found by themselves.

![Every machine on one screen](docs/img/fleet-overview.png)

| Machine | What you see |
|---|---|
| **Another Mac** | The same dashboard as your own, Neural Engine included |
| **Linux with an NVIDIA card** | Use, VRAM, power and temperature, **what is holding the card back**, which process or container holds its memory, Ollama models and the ComfyUI queue |
| **A server or NAS** | CPU, memory, disks and containers; CPU and memory temperatures where the machine has sensors |
| **Intel Mac, Windows** | CPU and memory, plus what else the machine can report |

![A Linux GPU box and what runs on it](docs/img/fleet-linux.png)

*An RTX 3090 at 387 of 390 W. Its clock is held by the **power cap**, and its memory is shared by
Ollama, a Whisper server and ComfyUI.*

One command installs the agent, on Linux and macOS alike:

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

It prints one `sscope://pair…` link. Paste it into **Add machine…** and the machine is added and
paired. A Mac you sit at needs no agent: turn on **Settings → Share this Mac to Fleet** there.

The agent only reports; nothing on the machine can be changed through it. Every connection is
encrypted and needs the machine's token, and a machine whose certificate has changed is refused.

**📖 [Fleet manual](docs/fleet.md)**: headless Macs, GPU boxes, cloud servers over Tailscale without
root, Intel Macs, Windows, and what to do when a machine doesn't connect.

<a id="on-an-android-phone"></a>

### On your phone or iPad

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="Four machines on a phone">
  <img src="docs/img/phone-gpu.png" width="260" alt="A Linux GPU box on a phone">
  <img src="docs/img/phone-mac.png" width="260" alt="A Mac on a phone">
</p>

See your machines on a phone or an iPad:

- **iPhone and iPad**: **[join the beta on TestFlight](https://testflight.apple.com/join/EhqYGfw2)** (iOS 15 or later). An iPad with
  iPadOS 17 or later shows the same screens as the Mac app.
- **Android**: **[⬇ download the APK](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)** (Android 7 or later). The first time, Android asks
  you to allow installs from your browser. This app doesn't update itself: new versions appear on the
  [releases page](https://github.com/kennss/SiliconScope/releases).

Both are first test versions. They show what the machines in your Fleet are doing now, and control
nothing.

1. On the Mac, in SiliconScope 5.0 or later, turn on **Settings → Share this Mac to Fleet** and click
   **Show QR Code**. For another paired machine, right-click it in **Devices**.
2. In the app, tap **+**, then **Scan QR code**.

The app connects straight to your machines, over your own network or Tailscale.

## When a machine needs you: SpectaShell

Fleet shows what a machine is doing. To do something about it, you need a shell there.
**[SpectaShell](https://www.calidalab.ai/spectashell/)** is my terminal and SSH client for the Mac, iPad
and iPhone.

- **Your shells keep running** on their machine when the connection drops, the iPad sleeps or the app
  quits, and come back with their screen on any of your devices.
- **You see when Claude Code or Codex is waiting for you**, on your iPhone's lock screen too.
- It is plain SSH, with no account to make.

Free beta: [Mac download](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) ·
[TestFlight for iPad and iPhone](https://testflight.apple.com/join/wMgwwcKb) · [source](https://github.com/kennss/spectashell)

![SpectaShell on the Mac: Claude Code and Codex wait for an answer, beside the page they are working on](docs/img/spectashell-mac.jpg)

## Why I built it

I was working on an on-device AI app and kept two monitors open to see how it drove the chip.
**asitop** and **NeoAsitop** had the chip's numbers but little else. **btop** was beautiful and dense,
but couldn't see the Neural Engine, the Media Engine or memory bandwidth. So I built one native app
that shows both, for people who don't live in a terminal. It has since replaced iStat Menus on my own
Mac.

## How it works

The numbers come from Apple's private **IOReport** framework, the **SMC**, HID sensors and public
system calls, all without `sudo`. A value it can't read is left blank, not guessed. There is no
telemetry: the app connects only to check for updates and to the machines you add.

**📖 [How SiliconScope reads the chip](docs/how-it-works.md)**: using IOReport without an SDK stub,
naming temperature sensors, real core clocks, Neural Engine activity, and per-process power.

Because of those private interfaces it can't be on the Mac App Store. The same is true of
NeoAsitop, macmon, mactop and Stats.

## Build & run

Requires macOS on Apple Silicon and the Xcode toolchain.

```bash
xcrun swift run SiliconScope        # SwiftUI GUI (dashboard + menu bar)
xcrun swift run -q sscope-cli       # data-layer verification CLI
xcrun swift build                   # build everything
scripts/build-app.sh                # create dist/SiliconScope.app locally
open dist/SiliconScope.app          # launch the local app bundle
```

> Use `xcrun`. A non-Xcode `swift` (e.g. swiftly) may not match the macOS SDK and
> will fail with `Failed to build module 'Foundation'`.

The measurement layer is a Swift library, `SiliconScopeCore`, and it can be linked into your own
tool. See [Using SiliconScopeCore as a library](docs/library.md). It is not a stable API.

## Contributing

PRs are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). What helps most is a measurement from a chip
this project doesn't own. One command makes it:

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## More from Calida Lab

On-device and private by design, mostly for Apple Silicon:

- **[SpectaLing](https://spectaling.calidalab.ai/)** — on-device transcription + live translation & interpretation (Mac/iPad). A privacy-first MacWhisper alternative.
- **[SpectArk](https://spectark.calidalab.ai/)** — realtime, versioned backup for the Mac folders you care about: every change saved within seconds, Time Machine–style restore points, to any disk or NAS.
- **[SpectaBooks](https://spectabooks.calidalab.ai/)** — one reader for the books you already have: text, EPUB, PDF and comics from your own folders, iCloud Drive or Google Drive, with your place synced across iPhone, iPad and Mac, and on-device read-aloud and translation.
- **[SnowChat](https://snowchat.calidalab.ai/)** — end-to-end encrypted messenger on our own Signal-protocol library.
- **[SnowClaw](https://snowclaw.calidalab.ai/)** — a reference architecture for privacy-preserving agentic AI (working paper).
- **[Spectalo](https://spectalo.calidalab.ai/)** — a video player with on-device AI subtitles and translation.

**→ [www.calidalab.ai](https://www.calidalab.ai/)** · [@kennss](https://github.com/kennss)

## Acknowledgements

### Contributors

**Most of the chips SiliconScope reads correctly are chips it has never run on.** This project owns
one M1 Max; M2 Max, M3 Ultra, M4 Max, M5 Max, M5 Ultra and Intel support exist because people measured
on their own hardware carefully enough that nothing had to be guessed. Others wrote parts of the app outright —
the name, the AI-workload classifier, the Windows agent — or found numbers that were wrong without
looking wrong.

**👥 [Everyone who made it, and what each of them did](CONTRIBUTORS.md)**

- IOReport / SMC / HID sensor knowledge referenced from **NeoAsitop** (MIT) and
  **SocPowerBuddy**; the per-generation SMC temperature key→name tables are adapted from
  **[Stats](https://github.com/exelban/stats)** (MIT). The data layer is written from
  scratch — declarations/facts referenced, no code copied.
- Auto-update by **[Sparkle](https://sparkle-project.org)**.
- Design language inspired by **btop**.
- Further reading on *why* local LLMs run on the GPU (Metal) rather than the ANE — the very
  distinction SiliconScope's AI view is built around:
  [**muramoto's measured deep-dive on the ANE for LLM inference**](https://zenn.dev/salescore/articles/776dff7a85f781)
  (Japanese, Zenn) — shows the ANE wins for small fixed-shape models (Whisper, ViT, embeddings)
  but loses to the GPU on 4B+ LLMs. Shared by
  [@KoheiKanagu](https://github.com/KoheiKanagu)

## License

MIT © 2026 Kennt Kim — see [LICENSE](LICENSE).

The **SiliconScope** name and app icon are not covered by the MIT license. If you distribute a modified
version, please give it a different name and icon.
