# SiliconScope

[English](README.md) · [Deutsch](README.de.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · **한국어**

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="Mac용 SiliconScope 다운로드"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="TestFlight에서 iPhone·iPad 앱 받기"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="안드로이드 앱 다운로드"></a>

Apple 공증을 마쳤고 업데이트는 앱이 알아서 받습니다. Homebrew: `brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **같은 개발자의 새 앱 — [SpectaShell](https://www.calidalab.ai/ko/spectashell/):** AI 에이전트를 위한 터미널과 SSH 클라이언트를 한 앱에 담았습니다(Mac·iPad·iPhone). 셸은 원래 기계에서 계속 돌아가고, Claude Code가 나를 찾으면 잠금 화면에 알림이 뜹니다. 무료 베타 — [Mac 다운로드](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [GitHub 소스](https://github.com/kennss/spectashell)

**Apple Silicon Mac이 실제로 무슨 일을 하고 있는지, `sudo` 없이 보여 줍니다.** SiliconScope는 네이티브
대시보드와 메뉴바 아이템으로 이루어진 시스템 모니터입니다. CPU, GPU, 메모리, 전력, 온도는 물론이고 활성 상태 보기나
터미널 모니터에서는 볼 수 없는 **Neural Engine**, **Media Engine**, **메모리 대역폭**까지 보여 줍니다.

다른 기계도 함께 볼 수 있습니다. Mac, Linux GPU 박스, 서버가 암호화된 연결로 같은 창에 들어오고, iPhone, iPad,
안드로이드 폰에서도 모두 볼 수 있습니다.

*[OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/)(미국), [AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html)(일본), [ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/)(독일), [MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/)(브라질)에 소개됐습니다.*

![SiliconScope 대시보드](docs/img/dashboard.png)

*모든 엔진이 일하고 있는 M1 Max입니다. [SpectaLing](https://spectaling.calidalab.ai/)이 Core ML 모델을 돌리는 동안 HandBrake가 영상을
인코딩합니다. **Neural Engine**은 100 % 활성 상태로 23 GB/s, **Media Engine**은 10.6 GB/s를 주고받고, Mac 전체는
49.8 W를 씁니다.*

## 설치

```sh
brew install --cask siliconscope
```

또는 **[⬇ 최신 DMG 다운로드](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)** 후 열어서 **SiliconScope**를 **응용 프로그램** 폴더로 끌어다 놓습니다.
서명과 **Apple 공증**을 마쳤고, 이후 업데이트는 앱이 알아서 받습니다.

**macOS 14 이상, Apple Silicon**이 필요합니다. [iPhone, iPad, 안드로이드용 앱](#폰과-ipad에서-보기)과, 함께 지켜볼 다른
기계에 설치하는 작은 [에이전트](#fleet-다른-기계들)도 있습니다.

> **정식 출시 전 macOS(베타)는 지원하지 않습니다.** 이 프로젝트에는 Mac이 한 대뿐이고 정식 버전을
> 쓰고 있어서, 개발자 베타에서 생긴 문제는 여기서 재현하거나 확인할 수 없습니다. 그래도 제보는 반갑고
> 실제로 도움도 됐습니다. SiliconScope는 Apple이 빌드마다 이름을 바꾸는 비공개 IOReport 인터페이스를
> 읽기 때문에, 이름이 바뀐 걸 일찍 알면 모두에게 퍼지기 전에 고칠 수 있습니다. 다만 수정은 베타
> 시드가 아니라 정식 출시에 맞춰 나갑니다.

## 내 Mac에서

- **CPU**: E코어와 P코어를 나눠서, 각각의 실제 클럭과 함께
- **GPU**: 사용률, 전력, 클럭, 그리고 클럭이 눌릴 때의 스로틀링
- **Neural Engine과 Media Engine**: 얼마나 바쁜지, 메모리를 얼마나 주고받는지
- **메모리**: Wired, Active, Compressed, Free와 압력, 그리고 **엔진별 대역폭**
- **전력**: CPU, GPU, Neural Engine, 메모리, Mac 전체
- **온도**: 코어 그룹, GPU, 메모리별 온도와 팬
- **네트워크, 디스크, 배터리**: 배터리 성능 상태와 사이클 수 포함
- **프로세스**: 정렬, 검색, 종료. 클릭하면 자세히 볼 수 있습니다

### 메뉴바에서

CPU, GPU, 메모리, 네트워크, SSD, 센서, 배터리 중 원하는 카드를 메뉴바 아이템으로 꺼내 둘 수 있습니다. 모양(막대, 그래프,
두 줄, 값 하나, 아이콘)과 표시할 값은 아이템마다 고릅니다.

![메뉴바 아이템](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU, Media Engine, Neural Engine 드롭다운">
  <img src="docs/img/menubar-sensors.png" width="250" alt="코어별 온도와 팬">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="Mac 전체를 한눈에 보는 드롭다운">
</p>

### 로컬 모델의 발목을 잡는 것

**AI Workload** 카드는 지금 어느 엔진이 일하고 있고 무엇이 한계인지 알려 줍니다. 메모리 대역폭인지, 연산인지, 발열인지,
메모리 부족인지를 내 칩의 성능에 견줘 판단합니다. **AI Runtime** 카드는 올라가 있는 모델과, 더 올릴 수 있는 가장 큰 모델의
크기를 보여 줍니다. **Measure tok/s**를 누르면 짧게 한 번 생성해서 **초당 토큰 수**와 **Wh당 토큰 수**를 잽니다.

![로컬 모델의 속도와 효율](docs/img/benchmark.png)

내 Mac에서 재 봤다면 [Discussions에 올려 주세요](https://github.com/kennss/SiliconScope/discussions/5). 칩별 결과가 모이면 다른 사람이 하드웨어를 고를 때 도움이 됩니다.

### 프로세스 하나만 들여다보기

프로세스를 클릭하면 **Inspector**가 열립니다. P코어와 E코어 사용률, 사이클당 명령 수(IPC), 전력(W), 메모리, 디스크, 그리고
**Neural Engine 메모리**가 나와서 어떤 앱이 ANE를 쓰는지 알 수 있습니다. GPU, Media Engine, 대역폭은 macOS가 Mac 전체
값만 알려 주기 때문에 그렇게 표시합니다.

![프로세스 하나를 보는 Inspector](docs/img/inspector.png)

### 기록하고 다시 보기

**Record**를 누르면 모든 지표가 내 Mac의 파일에 저장됩니다. 나중에 열면 대시보드 전체가 그대로 재생되고, 멈추거나 한 칸씩
넘기거나 원하는 곳으로 건너뛰거나 속도를 바꿀 수 있습니다. 보기도 전에 지나가 버린 순간을 찾을 때 좋습니다.

![Replay 조작 막대](docs/img/replaybar.png)

## Fleet: 다른 기계들

다른 기계에 작은 에이전트를 실행하면 This Mac 옆에 나타납니다. 같은 네트워크에 있는 기계는 알아서 찾습니다.

![모든 기계를 한 화면에](docs/img/fleet-overview.png)

| 기계 | 보이는 것 |
|---|---|
| **다른 Mac** | 내 Mac과 똑같은 대시보드. Neural Engine도 나옵니다 |
| **NVIDIA 카드가 있는 Linux** | 사용률, VRAM, 전력, 온도, **카드를 누르고 있는 원인**, 메모리를 잡고 있는 프로세스와 컨테이너, Ollama 모델, ComfyUI 대기열 |
| **서버나 NAS** | CPU, 메모리, 디스크, 컨테이너. 센서가 있으면 CPU와 메모리 온도도 나옵니다 |
| **Intel Mac, Windows** | CPU와 메모리, 그 밖에 그 기계가 알려 줄 수 있는 값 |

![Linux GPU 박스와 그 위에서 돌아가는 것들](docs/img/fleet-linux.png)

*390 W 중 387 W를 쓰고 있는 RTX 3090입니다. 클럭은 **전력 제한**에 걸려 있고, 메모리는 Ollama, Whisper 서버, ComfyUI가
나눠 쓰고 있습니다.*

에이전트 설치는 Linux와 macOS 모두 명령 한 줄입니다.

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

`sscope://pair…` 링크가 하나 출력됩니다. <b>Add machine…</b>에 붙여 넣으면 추가와 페어링이 끝납니다. 직접 앞에 앉아 쓰는
Mac에는 에이전트가 필요 없습니다. 그 Mac에서 **Settings → Share this Mac to Fleet**을 켜면 됩니다.

에이전트는 상태를 알려 주기만 하고, 이를 통해 기계의 무언가를 바꿀 수는 없습니다. 모든 연결은 암호화되고 그 기계의 토큰이
있어야 하며, 인증서가 바뀐 기계에는 연결하지 않습니다.

**📖 [Fleet 매뉴얼](docs/fleet.md)** (영어): 헤드리스 Mac, GPU 박스, root 권한 없이 Tailscale로 붙이는 클라우드 서버,
Intel Mac, Windows, 연결이 안 될 때 확인할 것.

<a id="안드로이드-폰에서-보기"></a>

### 폰과 iPad에서 보기

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="폰에서 본 기계 네 대">
  <img src="docs/img/phone-gpu.png" width="260" alt="폰에서 본 Linux GPU 박스">
  <img src="docs/img/phone-mac.png" width="260" alt="폰에서 본 Mac">
</p>

폰이나 iPad에서도 기계들의 상태를 볼 수 있습니다.

- **iPhone, iPad**: **[TestFlight 베타 참여](https://testflight.apple.com/join/EhqYGfw2)** (iOS 15 이상). iPadOS 17 이상의 iPad에서는 Mac 앱과
  같은 화면이 나옵니다.
- **안드로이드**: **[⬇ APK 다운로드](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)** (Android 7 이상). 처음에는 브라우저로 받은 앱의 설치를 허용할지
  묻습니다. 앱이 스스로 업데이트하지는 않으므로, 새 버전은 [릴리즈 페이지](https://github.com/kennss/SiliconScope/releases)에서 받으면 됩니다.

둘 다 첫 시험 버전입니다. Fleet에 있는 기계들의 지금 상태를 보여 주기만 하고, 제어 기능은 없습니다.

1. Mac의 SiliconScope(5.0 이상)에서 **Settings → Share this Mac to Fleet**을 켜고 **Show QR Code**를
   누릅니다. 페어링한 다른 기계는 **Devices**에서 우클릭하면 같은 메뉴가 나옵니다.
2. 앱에서 <b>+</b>를 누르고 **Scan QR code**를 고릅니다.

앱은 내 네트워크나 Tailscale로 기계에 직접 연결합니다.

## 기계를 직접 손봐야 할 때: SpectaShell

Fleet은 기계가 무엇을 하고 있는지 보여 줍니다. 무언가 손보려면 그 기계의 셸이 필요합니다.
<b>[SpectaShell](https://www.calidalab.ai/ko/spectashell/)</b>은 제가 만든 Mac, iPad, iPhone용 터미널 겸 SSH
클라이언트입니다.

- 연결이 끊기거나 iPad가 잠들거나 앱을 꺼도 **셸은 원래 기계에서 계속 돌아갑니다.** 어느 기기에서든 화면 그대로 다시 이어집니다.
- **Claude Code나 Codex가 나를 기다리면 바로 보입니다.** iPhone 잠금 화면에도 뜹니다.
- 평범한 SSH라서 따로 만들 계정이 없습니다.

무료 베타: [Mac 다운로드](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [iPad·iPhone TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [소스](https://github.com/kennss/spectashell)

![Mac의 SpectaShell. Claude Code와 Codex가 답을 기다리고 있고, 옆에는 작업 중인 페이지가 있습니다](docs/img/spectashell-mac.jpg)

## 만든 이유

온디바이스 AI 앱을 만들면서, 앱이 칩을 어떻게 쓰는지 보려고 모니터 두 개를 늘 같이 켜 두었습니다. **asitop**과
**NeoAsitop**에는 칩 수치가 있었지만 그게 거의 전부였고, **btop**은 아름답고 촘촘했지만 Neural Engine, Media Engine,
메모리 대역폭을 보지 못했습니다. 그래서 둘을 합친 네이티브 앱을, 터미널에 살지 않는 사람도 읽을 수 있게 만들었습니다. 지금은
제 Mac에서 iStat Menus의 자리를 대신하고 있습니다.

## 동작 원리

수치는 Apple의 비공개 **IOReport** 프레임워크, **SMC**, HID 센서, 공개 시스템 호출에서 읽으며 `sudo`는 전혀 필요
없습니다. 읽을 수 없는 값은 추측하지 않고 비워 둡니다. 원격 측정도 없습니다. 앱은 업데이트를 확인할 때와 직접 추가한 기계에만
연결합니다.

**📖 [SiliconScope가 칩을 읽는 방법](docs/how-it-works.md)** (영어)에 자세한 내용이 있습니다. 비공개 인터페이스를 쓰기
때문에 Mac App Store에는 올릴 수 없습니다.

직접 빌드하려면 영어 README의 [Build & run](README.md#build--run)을 보세요.

측정 부분은 `SiliconScopeCore`라는 Swift 라이브러리라서 자기 도구에 넣어 쓸 수 있습니다. [라이브러리로 쓰기](docs/library.md)(영어)를 보세요. 안정된 API는 아닙니다.

가장 도움이 되는 기여는 이 프로젝트에 없는 칩의 측정값입니다. 명령 하나로 만들 수 있습니다. 자세한 내용은
[CONTRIBUTING.md](CONTRIBUTING.md)(영어)에 있습니다.

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## 기여자

**SiliconScope가 정확히 읽는 칩 대부분은 이 프로젝트가 한 번도 돌려 본 적 없는 칩입니다.** 가진 건 M1
Max 한 대뿐입니다. M2 Max, M3 Ultra, M4 Max, M5 Max, M5 Ultra, Intel 지원은 사람들이 자기 기계에서 추측할 게 남지 않을
만큼 꼼꼼히 측정해 준 덕분입니다. 이름, AI 워크로드 분류기, Windows 에이전트처럼 앱의 일부를 직접 만든
사람들도 있고, 멀쩡해 보이던 틀린 숫자를 찾아낸 사람들도 있습니다.

**👥 [누가 무엇을 했는지 전부](CONTRIBUTORS.md)** (영어)

## Calida Lab의 다른 제품

개인정보를 기기 안에 두는 소프트웨어를 만듭니다. 대부분 Apple Silicon용입니다.

- **[SpectaLing](https://spectaling.calidalab.ai/)** — 기기 안에서 하는 받아쓰기와 실시간 번역·통역(Mac/iPad). 개인정보를 지키는 MacWhisper 대안입니다.
- **[SpectArk](https://spectark.calidalab.ai/)** — 중요한 폴더만 골라 실시간으로 버전을 남기는 Mac 백업. 바뀐 내용은 몇 초 안에 저장되고, Time Machine처럼 복원 지점으로 되돌릴 수 있으며, 어떤 디스크나 NAS에도 백업할 수 있습니다.
- **[SpectaBooks](https://spectabooks.calidalab.ai/ko/)** — 이미 가진 책을 한곳에서 읽는 리더. 내 폴더, iCloud Drive, Google Drive에 있는 텍스트·EPUB·PDF·만화를 읽고, 읽던 위치는 iPhone·iPad·Mac에서 이어집니다. 읽어 주기와 번역은 기기 안에서 처리합니다.
- **[SnowChat](https://snowchat.calidalab.ai/)** — 직접 만든 Signal 프로토콜 라이브러리로 종단 간 암호화하는 메신저.
- **[SnowClaw](https://snowclaw.calidalab.ai/)** — 개인정보를 지키는 에이전트형 AI의 참조 아키텍처(연구 논문).
- **[Spectalo](https://spectalo.calidalab.ai/ko/)** — 온디바이스 AI 자막과 번역을 갖춘 비디오 플레이어.

## 라이선스

MIT © 2026 Kennt Kim — 자세한 내용은 [LICENSE](LICENSE)를 참고하시기 바랍니다.

**SiliconScope**라는 이름과 앱 아이콘은 MIT 라이선스 대상이 아닙니다. 수정한 버전을 배포할 때는 다른 이름과 아이콘을 사용해 주시기 바랍니다.

**→ [www.calidalab.ai](https://www.calidalab.ai/ko/)** · [@kennss](https://github.com/kennss)

번역이 어색한 곳이 있으면 PR로 알려 주세요.
