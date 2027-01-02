# SiliconScope

[English](README.md) · [Deutsch](README.de.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [日本語](README.ja.md) · [한국어](README.ko.md)

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="下載 Mac 版 SiliconScope"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="透過 TestFlight 取得 iPhone 和 iPad App"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="下載 Android 應用程式"></a>

已通過 Apple 公證，並會自動更新。使用 Homebrew：`brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **同一位開發者的新作 — [SpectaShell](https://www.calidalab.ai/spectashell/)：** 為 AI 代理打造的終端機，同時也是 SSH 用戶端，一個 App 涵蓋 Mac、iPad 和 iPhone。Shell 會一直在原本的機器上執行；Claude Code 需要你時，鎖定畫面會通知你。免費測試版 — [Mac 下載](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [GitHub 原始碼](https://github.com/kennss/spectashell)

**不用 `sudo`，就能看清你的 Apple Silicon Mac 到底在做什麼。** SiliconScope 是一款系統監控工具，包含原生儀表板和一整套選單列項目。除了 CPU、GPU、記憶體、功耗和溫度，它還會顯示活動監視器與終端機監控工具看不到的 **Neural Engine**、**Media Engine** 和**記憶體頻寬**。

它也能照看你的其他機器。Mac、Linux GPU 主機和伺服器透過加密連線出現在同一個視窗裡，在 iPhone、iPad 或 Android 手機上也能全部看到。

*曾獲 [OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/)（美國）、[AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html)（日本）、[ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/)（德國）與 [MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/)（巴西）報導。*

![SiliconScope 儀表板](docs/img/dashboard.png)

*一台所有引擎都在工作的 M1 Max：[SpectaLing](https://spectaling.calidalab.ai/) 正在執行 Core ML 模型，同時 HandBrake 在編碼影片。**Neural Engine** 100 % 活躍，資料流量 23 GB/s，**Media Engine** 為 10.6 GB/s，整台 Mac 的耗電量是 49.8 W。*

## 安裝

```sh
brew install --cask siliconscope
```

或者 **[⬇ 下載最新 DMG](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)**，打開後把 **SiliconScope** 拖到**應用程式**資料夾。App 已簽署並通過 **Apple 公證**，之後會自動更新。

需要 **macOS 14 或更新版本，Apple Silicon**。另外還有 [iPhone、iPad 和 Android 應用程式](#在手機或-ipad-上查看)，以及安裝在其他機器上的小型 [agent](#fleet其他機器)。

> **不支援 macOS 預覽版（Beta）。** 本專案只有一台 Mac，而且跑的是正式版，所以沒辦法在這裡重現或驗證開發者 Beta 上的問題。
> 不過仍然歡迎回報，過去也確實幫上了忙：SiliconScope 讀取的私有 IOReport 介面，Apple 會在不同版本之間改名，越早發現改名，就能在影響所有人之前修好。只是修正會配合正式版推出，不會針對個別 Beta 版本發布。

## 在你的 Mac 上

- **CPU**：E 核心與 P 核心分開顯示，並列出各自的實際時脈
- **GPU**：使用率、功耗、時脈，以及時脈被壓低時的降頻提示
- **Neural Engine 與 Media Engine**：有多忙，讀寫了多少記憶體
- **記憶體**：Wired、Active、Compressed、Free、記憶體壓力，以及**各引擎的頻寬**
- **功耗**：CPU、GPU、Neural Engine、記憶體和整台 Mac
- **溫度**：依核心群組、GPU、記憶體分別顯示，還有風扇
- **網路、磁碟和電池**：包括電池健康度和循環次數
- **程序**：排序、篩選、結束，點一下可查看細節

### 選單列

CPU、GPU、記憶體、網路、SSD、感測器、電池，任何一張卡片都能釘選成獨立的選單列項目。每個項目的樣式（長條、圖表、雙行、單一數值或圖示）和顯示的讀數都可以自己選。

![選單列項目](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU、Media Engine 與 Neural Engine 下拉選單">
  <img src="docs/img/menubar-sensors.png" width="250" alt="每個核心的溫度和風扇">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="一個選單看完整台 Mac">
</p>

### 本機模型卡在哪裡

**AI Workload** 卡片會告訴你哪個引擎在工作、瓶頸是什麼：記憶體頻寬、運算能力、發熱，還是記憶體壓力，並以你這顆晶片的能力為準來判斷。**AI Runtime** 卡片顯示已載入的模型，以及還放得下多大的模型。按下 **Measure tok/s** 會做一次簡短的生成，列出**每秒 token 數**和**每瓦時 token 數**。

![本機模型的速度與能源效率](docs/img/benchmark.png)

量過了嗎？歡迎[貼到 Discussions](https://github.com/kennss/SiliconScope/discussions/5)。依晶片整理的數據多了，別人挑硬體時就有參考。

### 只看一個程序

點一下某個程序會打開 **Inspector**：它在 P 核心和 E 核心上的用量、每週期指令數（IPC）、功耗（W）、記憶體、磁碟，以及 **Neural Engine 記憶體**，由此可以看出哪個 App 在使用 ANE。GPU、Media Engine 和頻寬，macOS 只提供整機數值，畫面上也會如實標明。

![查看單一程序的 Inspector](docs/img/inspector.png)

### 錄製與回放

按下 **Record**，所有指標都會存進你 Mac 上的一個檔案。之後打開它，整個儀表板會重新播放，可以暫停、單步、拖曳時間軸、改變速度。那些還沒來得及看就過去的尖峰，可以這樣找回來。

![回放控制列](docs/img/replaybar.png)

## Fleet：其他機器

在另一台機器上執行一個小型 agent，它就會出現在 This Mac 旁邊。同一個網路裡的機器會自動被找到。

![所有機器都在同一個畫面](docs/img/fleet-overview.png)

| 機器 | 能看到什麼 |
|---|---|
| **另一台 Mac** | 和本機一樣的儀表板，包括 Neural Engine |
| **有 NVIDIA 顯示卡的 Linux** | 使用率、VRAM、功耗、溫度，**是什麼限制了顯示卡**，哪個程序或容器占著記憶體，Ollama 模型和 ComfyUI 佇列 |
| **伺服器或 NAS** | CPU、記憶體、磁碟和容器；有感測器時還會顯示 CPU 和記憶體溫度 |
| **Intel Mac、Windows** | CPU 和記憶體，以及該機器能提供的其他數據 |

![一台 Linux GPU 主機，以及上面執行的東西](docs/img/fleet-linux.png)

*一張功耗 387 W（上限 390 W）的 RTX 3090。它的時脈受**功耗上限**限制，記憶體由 Ollama、一個 Whisper 伺服器和 ComfyUI 共用。*

安裝 agent 只要一行指令，Linux 和 macOS 都一樣：

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

它會印出一條 `sscope://pair…` 連結，貼到 **Add machine…** 裡，新增和配對就完成了。你正在使用的 Mac 不需要 agent，在那台 Mac 上打開 **Settings → Share this Mac to Fleet** 即可。

agent 只負責回報，無法透過它更改機器上的任何東西。所有連線都經過加密，並且需要該機器的 token；憑證有變動的機器會被拒絕連線。

**📖 [Fleet 使用手冊](docs/fleet.md)**（英文）：不接螢幕的 Mac、GPU 主機、不給 root 權限並透過 Tailscale 連線的雲端伺服器、Intel Mac、Windows，以及連不上時該檢查什麼。

<a id="在-android-手機上查看"></a>

### 在手機或 iPad 上查看

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="手機上的四台機器">
  <img src="docs/img/phone-gpu.png" width="260" alt="手機上的 Linux GPU 主機">
  <img src="docs/img/phone-mac.png" width="260" alt="手機上的 Mac">
</p>

在手機或 iPad 上也能看到你的機器：

- **iPhone 和 iPad**：**[加入 TestFlight 測試版](https://testflight.apple.com/join/EhqYGfw2)**（iOS 15 以上）。在 iPadOS 17 以上的 iPad 上，畫面與 Mac App 相同。
- **Android**：**[⬇ 下載 APK](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)**（Android 7 以上）。第一次安裝時，Android 會詢問是否允許透過瀏覽器安裝應用程式。應用程式不會自動更新，新版本請到[發布頁面](https://github.com/kennss/SiliconScope/releases)下載。

兩者都是第一個測試版，只顯示 Fleet 中各台機器的目前狀態，沒有任何控制功能。

1. 在 Mac 的 SiliconScope（5.0 或更新版本）中打開 **Settings → Share this Mac to Fleet**，按一下 **Show QR Code**。其他已配對的機器，在 **Devices** 裡按右鍵就能找到同樣的選單。
2. 在應用程式裡點 **+**，再選 **Scan QR code**。

應用程式透過你自己的網路或 Tailscale 直接連線到各台機器。

## 需要動手處理時：SpectaShell

Fleet 讓你看到機器在做什麼。要動手處理，就需要那台機器上的 Shell。**[SpectaShell](https://www.calidalab.ai/spectashell/)** 是我做的終端機兼 SSH 用戶端，支援 Mac、iPad 和 iPhone。

- 連線中斷、iPad 睡眠或關掉 App 之後，**Shell 仍在原本的機器上繼續執行**，在你的任何裝置上都能接著用，畫面內容也還在。
- **Claude Code 或 Codex 在等你時，一眼就能看到**，iPhone 鎖定畫面上也會提醒。
- 就是一般的 SSH，不需要註冊帳號。

免費測試版：[Mac 下載](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [iPad 和 iPhone 的 TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [原始碼](https://github.com/kennss/spectashell)

![Mac 上的 SpectaShell：Claude Code 和 Codex 在等待回覆，旁邊是它們正在做的頁面](docs/img/spectashell-mac.jpg)

## 開發緣由

當時我在做一款裝置端 AI 應用程式，為了看清楚它怎麼使用晶片，總是同時開著兩個監控工具。**asitop** 和 **NeoAsitop** 有晶片數據，但也差不多只有這些；**btop** 漂亮又資訊豐富，卻看不到 Neural Engine、Media Engine 和記憶體頻寬。於是我做了一個把兩者合在一起的原生 App，讓不常用終端機的人也看得懂。現在它已經在我自己的 Mac 上取代了 iStat Menus。

## 運作原理

數據來自 Apple 的私有框架 **IOReport**、**SMC**、HID 感測器和公開的系統呼叫，全程不需要 `sudo`。讀不到的數值會留空，不會用猜的。App 沒有遙測，只會在檢查更新時連網，以及連線到你自己新增的機器。

詳情請見 **📖 [SiliconScope 如何讀取晶片](docs/how-it-works.md)**（英文）。因為用到私有介面，它無法在 Mac App Store 上架。

想自己建置？請參考英文 README 的 [Build & run](README.md#build--run)。

量測部分是名為 `SiliconScopeCore` 的 Swift 函式庫，可以整合進你自己的工具。請參考[當作函式庫使用](docs/library.md)（英文）。它不是穩定的 API。

最有幫助的貢獻，是這個專案手上沒有的晶片的量測數據。一行指令就能產生，詳見 [CONTRIBUTING.md](CONTRIBUTING.md)（英文）。

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## 貢獻者

**SiliconScope 能正確讀取的晶片，大多是這個專案從沒跑過的晶片。** 手上只有一台 M1 Max。M2 Max、M3 Ultra、M4 Max、M5 Max、M5 Ultra 和 Intel 的支援，靠的是有人在自己的機器上量得夠仔細，不必用猜的。也有人直接寫了 App 的一部分——名字、AI 工作負載分類器、Windows agent——還有人找出了看起來沒問題、其實是錯的數字。

**👥 [每個人做了什麼](CONTRIBUTORS.md)**（英文）

## Calida Lab 的其他產品

重視隱私、在裝置端執行的軟體（大多針對 Apple Silicon）：

- **[SpectaLing](https://spectaling.calidalab.ai/)**：裝置端語音轉錄，加上即時翻譯與口譯（Mac/iPad）。重視隱私的 MacWhisper 替代方案。
- **[SpectArk](https://spectark.calidalab.ai/)**：即時備份你在乎的 Mac 資料夾並保留每個版本，任何變更都會在幾秒內存下，提供類似 Time Machine 的還原點，可以備份到任何磁碟或 NAS。
- **[SpectaBooks](https://spectabooks.calidalab.ai/zh/)**：一個 App 讀遍你手邊已有的書。自己的資料夾、iCloud Drive 或 Google Drive 裡的文字檔、EPUB、PDF 與漫畫都能讀，閱讀進度在 iPhone、iPad 與 Mac 之間同步，朗讀與翻譯也都在裝置端完成。
- **[SnowChat](https://snowchat.calidalab.ai/)**：以自行開發的 Signal 協定函式庫打造的端對端加密通訊軟體。
- **[SnowClaw](https://snowclaw.calidalab.ai/)**：兼顧隱私的代理式 AI（agentic AI）參考架構（工作論文）。
- **[Spectalo](https://spectalo.calidalab.ai/zh/)**：具備裝置端 AI 字幕與翻譯的影片播放器。

## 授權

MIT © 2026 Kennt Kim —— 詳見 [LICENSE](LICENSE)。

**SiliconScope** 名稱與應用程式圖示不在 MIT 授權範圍內。散布修改版本時，請使用不同的名稱與圖示。

**→ [www.calidalab.ai](https://www.calidalab.ai/zh/)** · [@kennss](https://github.com/kennss)

歡迎協助改進翻譯，直接送 PR 即可。
