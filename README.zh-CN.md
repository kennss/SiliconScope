# SiliconScope

[English](README.md) · [Deutsch](README.de.md) · **简体中文** · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="下载 Mac 版 SiliconScope"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="通过 TestFlight 获取 iPhone 和 iPad 应用"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="下载 Android 应用"></a>

已通过 Apple 公证，并会自动更新。使用 Homebrew：`brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai) [![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest) [![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases) [![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **同一位开发者的新作 — [SpectaShell](https://www.calidalab.ai/spectashell/)：** 面向 AI 智能体的终端，同时也是 SSH 客户端，一个 App 覆盖 Mac、iPad 和 iPhone。Shell 一直在原来的机器上运行；Claude Code 需要你时，锁屏会提醒你。免费测试版 — [Mac 下载](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [GitHub 源码](https://github.com/kennss/spectashell)

**不用 `sudo`，就能看清你的 Apple Silicon Mac 到底在做什么。** SiliconScope 是一款系统监控工具，包含原生仪表盘和一整套菜单栏组件。除了 CPU、GPU、内存、功耗和温度，它还显示活动监视器和终端监控工具看不到的 **Neural Engine**、**Media Engine** 和**内存带宽**。

它也能照看你的其他机器。Mac、Linux GPU 主机和服务器通过加密连接出现在同一个窗口里，在 iPhone、iPad 或 Android 手机上也能全部看到。

*媒体报道：[OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/)（美国）、[AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html)（日本）、[ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/)（德国）、[MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/)（巴西）。*

![SiliconScope 仪表盘](docs/img/dashboard.png)

*一台所有引擎都在工作的 M1 Max：[SpectaLing](https://spectaling.calidalab.ai/) 在运行 Core ML 模型，同时 HandBrake 在编码视频。**Neural Engine** 100 % 活跃，数据吞吐 23 GB/s，**Media Engine** 为 10.6 GB/s，整台 Mac 的功耗是 49.8 W。*

## 安装

```sh
brew install --cask siliconscope
```

或者 **[⬇ 下载最新 DMG](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)**，打开后把 **SiliconScope** 拖进**应用程序**。应用已签名并通过 **Apple 公证**，之后会自动更新。

需要 **macOS 14 或更高版本，Apple Silicon**。另外还有 [iPhone、iPad 和 Android 应用](#在手机或-ipad-上查看)，以及安装在其他机器上的小型 [agent](#fleet其他机器)。

> **不支持 macOS 预览版（Beta）。** 本项目只有一台 Mac，装的是正式版，没法复现或验证开发者 Beta 上的问题。不过仍然欢迎反馈，之前的反馈也确实帮上了忙：SiliconScope 读取的是 Apple 私有的 IOReport 接口，Apple 会在不同版本之间给它们改名，发现得越早，就越能赶在影响所有用户之前修好。只是修复会随正式版发布，不会针对某个 Beta 版本单独适配。

## 在你的 Mac 上

- **CPU**：E 核与 P 核分开显示，并给出各自的实际频率
- **GPU**：使用率、功耗、频率，以及频率被压低时的降频提示
- **Neural Engine 与 Media Engine**：有多忙，读写了多少内存
- **内存**：Wired、Active、Compressed、Free、内存压力，以及**各引擎的带宽**
- **功耗**：CPU、GPU、Neural Engine、内存和整台 Mac
- **温度**：按核心组、GPU、内存分别显示，还有风扇
- **网络、磁盘和电池**：包括电池健康度和循环次数
- **进程**：排序、筛选、结束，点击可查看详情

### 菜单栏

CPU、GPU、内存、网络、SSD、传感器、电池，任意一张卡片都能固定成单独的菜单栏组件。每个组件的样式（条形、曲线、双行、单个数值或图标）和显示的读数都可以自己选。

![菜单栏组件](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU、Media Engine 与 Neural Engine 下拉面板">
  <img src="docs/img/menubar-sensors.png" width="250" alt="每个核心的温度和风扇">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="一个面板看完整台 Mac">
</p>

### 本地模型卡在哪里

**AI Workload** 卡片会告诉你哪个引擎在工作、瓶颈是什么：内存带宽、算力、发热，还是内存压力，并以你这颗芯片的能力为准来判断。**AI Runtime** 卡片显示已加载的模型，以及还能放下多大的模型。点击 **Measure tok/s** 会做一次简短的生成，给出**每秒 token 数**和**每瓦时 token 数**。

![本地模型的速度与能效](docs/img/benchmark.png)

测过了吗？欢迎[发到 Discussions](https://github.com/kennss/SiliconScope/discussions/5)。按芯片整理的数据多了，别人挑硬件时就有参考。

### 只看一个进程

点击某个进程会打开 **Inspector**：它在 P 核和 E 核上的占用、每周期指令数（IPC）、功耗（W）、内存、磁盘，以及 **Neural Engine 内存**，由此可以看出哪个应用在用 ANE。GPU、Media Engine 和带宽，macOS 只提供整机数值，界面上也会如实标明。

![查看单个进程的 Inspector](docs/img/inspector.png)

### 录制与回放

点击 **Record**，所有指标都会存进你 Mac 上的一个文件。之后打开它，整个仪表盘会重新播放，可以暂停、单步、拖动进度、改变速度。那些还没来得及看就过去的峰值，可以这样找回来。

![回放控制条](docs/img/replaybar.png)

## Fleet：其他机器

在另一台机器上运行一个小型 agent，它就会出现在 This Mac 旁边。同一网络里的机器会自动被发现。

![所有机器一屏看完](docs/img/fleet-overview.png)

| 机器 | 能看到什么 |
|---|---|
| **另一台 Mac** | 和本机一样的仪表盘，包括 Neural Engine |
| **带 NVIDIA 显卡的 Linux** | 使用率、显存、功耗、温度，**是什么限制了显卡**，哪个进程或容器占着显存，Ollama 模型和 ComfyUI 队列 |
| **服务器或 NAS** | CPU、内存、磁盘和容器；有传感器时还显示 CPU 和内存温度 |
| **Intel Mac、Windows** | CPU 和内存，以及该机器能提供的其他数据 |

![一台 Linux GPU 主机，以及上面运行的东西](docs/img/fleet-linux.png)

*一块功耗 387 W（上限 390 W）的 RTX 3090。它的频率受**功耗上限**限制，显存由 Ollama、一个 Whisper 服务和 ComfyUI 共用。*

安装 agent 只需一行命令，Linux 和 macOS 都一样：

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

它会打印一条 `sscope://pair…` 链接，粘贴到 **Add machine…** 里，添加和配对就完成了。你正在使用的 Mac 不需要 agent，在那台 Mac 上打开 **Settings → Share this Mac to Fleet** 即可。

agent 只负责上报，无法通过它更改机器上的任何东西。所有连接都经过加密，并且需要该机器的 token；证书发生变化的机器会被拒绝连接。

**📖 [Fleet 使用手册](docs/fleet.md)**（英文）：无头 Mac、GPU 主机、不给 root 权限并通过 Tailscale 接入的云服务器、Intel Mac、Windows，以及连不上时该查什么。

<a id="在-android-手机上查看"></a>

### 在手机或 iPad 上查看

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="手机上的四台机器">
  <img src="docs/img/phone-gpu.png" width="260" alt="手机上的 Linux GPU 主机">
  <img src="docs/img/phone-mac.png" width="260" alt="手机上的 Mac">
</p>

在手机或 iPad 上也能看到你的机器：

- **iPhone 和 iPad**：**[加入 TestFlight 测试版](https://testflight.apple.com/join/EhqYGfw2)**（iOS 15 及以上）。在 iPadOS 17 及以上的 iPad 上，界面与 Mac 应用相同。
- **Android**：**[⬇ 下载 APK](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)**（Android 7 及以上）。第一次安装时，Android 会询问是否允许通过浏览器安装应用。应用不会自动更新，新版本请到[发布页面](https://github.com/kennss/SiliconScope/releases)下载。

两者都是第一个测试版，只显示 Fleet 中各台机器的当前状态，没有任何控制功能。

1. 在 Mac 的 SiliconScope（5.0 或更高版本）中打开 **Settings → Share this Mac to Fleet**，点击 **Show QR Code**。其他已配对的机器，在 **Devices** 里右键点击即可找到同样的菜单。
2. 在应用里点 **+**，再选 **Scan QR code**。

应用通过你自己的网络或 Tailscale 直接连接各台机器。

## 需要动手处理时：SpectaShell

Fleet 让你看到机器在做什么。要动手处理，就需要那台机器上的 Shell。**[SpectaShell](https://www.calidalab.ai/spectashell/)** 是我做的终端兼 SSH 客户端，支持 Mac、iPad 和 iPhone。

- 连接断开、iPad 休眠或退出应用后，**Shell 仍在原来的机器上继续运行**，在你的任何设备上都能接着用，屏幕内容也还在。
- **Claude Code 或 Codex 在等你时，一眼就能看到**，iPhone 锁屏上也会提醒。
- 就是普通的 SSH，不需要注册账号。

免费测试版：[Mac 下载](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [iPad 和 iPhone 的 TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [源码](https://github.com/kennss/spectashell)

![Mac 上的 SpectaShell：Claude Code 和 Codex 在等待回复，旁边是它们正在做的页面](docs/img/spectashell-mac.jpg)

## 为什么做它

当时我在做一款端侧 AI 应用，为了看清它怎么使用芯片，总是同时开着两个监控工具。**asitop** 和 **NeoAsitop** 有芯片数据，但也差不多只有这些；**btop** 漂亮又信息丰富，却看不到 Neural Engine、Media Engine 和内存带宽。于是我做了一个把两者合在一起的原生应用，让不常用终端的人也能看懂。现在它已经在我自己的 Mac 上取代了 iStat Menus。

## 工作原理

数据来自 Apple 的私有框架 **IOReport**、**SMC**、HID 传感器和公开的系统调用，全程不需要 `sudo`。读不到的数值会留空，不会去猜。应用没有遥测，只会在检查更新时联网，以及连接你自己添加的机器。

详情见 **📖 [SiliconScope 如何读取芯片](docs/how-it-works.md)**（英文）。因为用到了私有接口，它无法上架 Mac App Store。

想自己构建？请看英文 README 的 [Build & run](README.md#build--run)。

测量部分是一个名为 `SiliconScopeCore` 的 Swift 库，可以集成到你自己的工具里。请看[作为库使用](docs/library.md)（英文）。它不是稳定的 API。

最有帮助的贡献，是这个项目手上没有的芯片的测量数据。一行命令就能生成，详见 [CONTRIBUTING.md](CONTRIBUTING.md)（英文）。

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## 贡献者

**SiliconScope 能正确读取的芯片，大多是这个项目从没跑过的芯片。** 手上只有一台 M1 Max。M2 Max、M3 Ultra、M4 Max、M5 Max、M5 Ultra 和 Intel 的支持，靠的是有人在自己的机器上测得足够仔细，不必靠猜。还有人直接写了应用的一部分——名字、AI 负载分类器、Windows agent——也有人找出了看起来没问题、其实是错的数字。

**👥 [每个人做了什么](CONTRIBUTORS.md)**（英文）

## Calida Lab 的其他产品

注重隐私、在设备端运行的软件（主要面向 Apple Silicon）：

- **[SpectaLing](https://spectaling.calidalab.ai/)** — 端侧转录，外加实时翻译和同声传译（Mac/iPad）。注重隐私的 MacWhisper 替代品。
- **[SpectArk](https://spectark.calidalab.ai/)** — 只备份你在意的 Mac 文件夹，实时保留每个版本：每次改动几秒内存档，提供 Time Machine 式的恢复点，可备份到任意磁盘或 NAS。
- **[SpectaBooks](https://spectabooks.calidalab.ai/zh-Hans/)** — 给你手头已有的书用的阅读器：读取你自己的文件夹、iCloud Drive 或 Google Drive 里的文本、EPUB、PDF 和漫画，阅读进度在 iPhone、iPad 和 Mac 之间同步，朗读和翻译都在设备端完成。
- **[SnowChat](https://snowchat.calidalab.ai/)** — 端到端加密的即时通讯应用，基于自研的 Signal 协议库。
- **[SnowClaw](https://snowclaw.calidalab.ai/)** — 注重隐私保护的智能体 AI 参考架构（工作论文）。
- **[Spectalo](https://spectalo.calidalab.ai/zh-Hans/)** — 带端侧 AI 字幕和翻译的视频播放器。

## 许可证

MIT © 2026 Kennt Kim —— 详见 [LICENSE](LICENSE)。

**SiliconScope** 名称与应用图标不在 MIT 许可范围内。发布修改版本时，请使用不同的名称和图标。

**→ [www.calidalab.ai](https://www.calidalab.ai/zh-Hans/)** · [@kennss](https://github.com/kennss)

翻译有改进建议？欢迎提交 PR。
