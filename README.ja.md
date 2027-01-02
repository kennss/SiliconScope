# SiliconScope

[English](README.md) · [Deutsch](README.de.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · **日本語** · [한국어](README.ko.md)

<a href="https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg"><img src="docs/img/download-mac.svg" height="64" alt="Mac 用 SiliconScope をダウンロード"></a>&nbsp;
<a href="https://testflight.apple.com/join/EhqYGfw2"><img src="docs/img/download-ios.svg" height="64" alt="TestFlight で iPhone・iPad アプリを入手"></a>&nbsp;
<a href="https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk"><img src="docs/img/download-android.svg" height="64" alt="Android アプリをダウンロード"></a>

Apple の公証済みで、自動でアップデートされます。Homebrew の場合：`brew install --cask siliconscope`

[![Website](https://img.shields.io/badge/website-siliconscope.calidalab.ai-5c9efa)](https://siliconscope.calidalab.ai)
[![Release](https://img.shields.io/github/v/release/kennss/SiliconScope?color=2b9348)](https://github.com/kennss/SiliconScope/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/kennss/SiliconScope/total?color=2b9348)](https://github.com/kennss/SiliconScope/releases)
[![License: MIT](https://img.shields.io/github/license/kennss/SiliconScope)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20·%20Apple%20Silicon-111)

[![#2 Swift Repository Of The Day](https://trendshift.io/api/badge/trendshift/repositories/57307/daily?language=Swift)](https://trendshift.io/repositories/57307)

> **同じ開発者の新しいアプリ — [SpectaShell](https://www.calidalab.ai/spectashell/)：** AI エージェントのためのターミナルと SSH クライアントを一つにしたアプリです（Mac・iPad・iPhone）。シェルは元のマシンで動き続け、Claude Code があなたを必要とするとロック画面に通知が届きます。無料ベータ — [Mac 版ダウンロード](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [GitHub のソース](https://github.com/kennss/spectashell)

**Apple Silicon 搭載 Mac が実際に何をしているのかを、`sudo` なしで表示します。** SiliconScope は、ネイティブのダッシュボードとメニューバー項目からなるシステムモニターです。CPU、GPU、メモリ、電力、温度に加えて、アクティビティモニタやターミナル系のモニターでは見えない **Neural Engine**、**Media Engine**、**メモリ帯域幅**も表示します。

ほかのマシンも一緒に見られます。Mac、Linux GPU マシン、サーバーが暗号化された接続で同じウインドウに並び、iPhone、iPad、Android スマートフォンからもすべて確認できます。

*[AAPL Ch.](https://applech2.com/archives/20260620-siliconscope-apple-silicon-mac-system-monitor.html)（日本語）、[OWC Rocket Yard](https://eshop.macsales.com/blog/99094-siliconscope-improves-upon-macos-activity-monitor-with-apple-silicon-insights/)（英語）、[ifun.de](https://www.ifun.de/siliconscope-ueberwacht-apple-ki-neural-engine-und-speicher-in-echtzeit-282222/)（ドイツ語）、[MacMagazine](https://macmagazine.com.br/post/2026/09/02/monitore-todos-os-aspectos-do-seu-mac-com-o-aplicativo-siliconscope/)（ポルトガル語）で紹介されました。*

![SiliconScope ダッシュボード](docs/img/dashboard.png)

*すべてのエンジンが動いている M1 Max です。[SpectaLing](https://spectaling.calidalab.ai/) が Core ML モデルを実行し、その間に HandBrake が動画をエンコードしています。**Neural Engine** は 100 % アクティブで 23 GB/s、**Media Engine** は 10.6 GB/s、Mac 全体の消費電力は 49.8 W です。*

## インストール

```sh
brew install --cask siliconscope
```

または **[⬇ 最新の DMG をダウンロード](https://github.com/kennss/SiliconScope/releases/latest/download/SiliconScope.dmg)** して開き、**SiliconScope** を **アプリケーション** にドラッグします。署名と **Apple の公証**を済ませており、以降は自動でアップデートされます。

動作環境は **macOS 14 以降 · Apple Silicon** です。[iPhone・iPad・Android 用アプリ](#スマートフォンや-ipad-で見る)と、一緒に監視したいほかのマシンに入れる小さな[エージェント](#fleet-ほかのマシンも見る)もあります。

> **リリース前の macOS（ベータ版）はサポートしていません。** このプロジェクトで使える Mac は正式版の入った 1 台だけなので、開発者ベータで起きる問題をこちらで再現・検証できません。それでも報告は歓迎しますし、実際に役立ってきました。SiliconScope は、Apple がビルドごとに名前を変える非公開の IOReport インターフェースを読んでいます。名前の変更を早く知ることができれば、一般に配布される前に修正できます。ただし、修正はベータのシードではなく正式リリースに合わせて公開します。

## この Mac で見られるもの

- **CPU**：E コアと P コアを分け、それぞれの実際のクロックとともに表示
- **GPU**：使用率、電力、クロック、クロックが抑えられたときのスロットリング
- **Neural Engine と Media Engine**：どれだけ動いているか、メモリをどれだけ読み書きしているか
- **メモリ**：Wired、Active、Compressed、Free、メモリプレッシャー、そして**エンジンごとの帯域幅**
- **電力**：CPU、GPU、Neural Engine、メモリ、Mac 全体
- **温度**：コアのグループ、GPU、メモリごとの温度とファン
- **ネットワーク、ディスク、バッテリー**：バッテリーの状態と充放電回数を含む
- **プロセス**：並べ替え、絞り込み、終了。クリックすると詳細を表示

### メニューバー

CPU、GPU、メモリ、ネットワーク、SSD、センサー、バッテリーのどのカードも、メニューバー項目として出しておけます。見た目（バー、グラフ、2 行、単一の値、アイコン）と表示する値は項目ごとに選べます。

![メニューバー項目](docs/img/menubar.png)

<p align="center">
  <img src="docs/img/menubar-gpu.png" width="250" alt="GPU・Media Engine・Neural Engine のドロップダウン">
  <img src="docs/img/menubar-sensors.png" width="250" alt="コアごとの温度とファン">
  <img src="docs/img/menubar-cockpit.png" width="250" alt="Mac 全体をまとめたドロップダウン">
</p>

### ローカルモデルの足かせは何か

**AI Workload** カードは、どのエンジンが動いていて、何が限界になっているのかを示します。メモリ帯域幅、演算、発熱、メモリ不足のどれなのかを、お使いのチップの性能に照らして判定します。**AI Runtime** カードは、読み込まれているモデルと、まだ載せられる最大のモデルの大きさを表示します。**Measure tok/s** を押すと短い生成を一度行い、**1 秒あたりのトークン数**と **1 Wh あたりのトークン数**を測ります。

![ローカルモデルの速度と効率](docs/img/benchmark.png)

測ってみたら、ぜひ [Discussions に投稿してください](https://github.com/kennss/SiliconScope/discussions/5)。チップごとの結果が集まると、ほかの人がハードウェアを選ぶときに役立ちます。

### プロセスを一つだけ見る

プロセスをクリックすると **Inspector** が開きます。P コアと E コアの使用率、サイクルあたりの命令数（IPC）、電力（W）、メモリ、ディスク、そして **Neural Engine メモリ**を表示するので、どのアプリが ANE を使っているかがわかります。GPU、Media Engine、帯域幅は macOS が Mac 全体の値しか公開していないため、そのように表示しています。

![一つのプロセスを表示した Inspector](docs/img/inspector.png)

### 記録と再生

**Record** を押すと、すべての指標が Mac 上のファイルに保存されます。あとで開くとダッシュボード全体が再生され、一時停止、コマ送り、シーク、速度の変更ができます。見る前に終わってしまった瞬間を確かめるのに便利です。

![Replay の操作バー](docs/img/replaybar.png)

## Fleet: ほかのマシンも見る

ほかのマシンで小さなエージェントを動かすと、This Mac の隣に表示されます。同じネットワークにあるマシンは自動で見つかります。

![すべてのマシンを 1 画面で](docs/img/fleet-overview.png)

| マシン | 表示されるもの |
|---|---|
| **別の Mac** | 手元の Mac と同じダッシュボード。Neural Engine も表示 |
| **NVIDIA カード搭載の Linux** | 使用率、VRAM、電力、温度、**カードを抑えている原因**、メモリを使っているプロセスとコンテナ、Ollama のモデル、ComfyUI のキュー |
| **サーバーや NAS** | CPU、メモリ、ディスク、コンテナ。センサーがあれば CPU とメモリの温度も表示 |
| **Intel Mac、Windows** | CPU とメモリ、そのほかそのマシンが報告できる値 |

![Linux GPU マシンと、その上で動いているもの](docs/img/fleet-linux.png)

*390 W のうち 387 W を使っている RTX 3090 です。クロックは**電力制限**で抑えられ、メモリは Ollama、Whisper サーバー、ComfyUI が分け合っています。*

エージェントのインストールは、Linux でも macOS でもコマンド 1 行です。

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

`sscope://pair…` のリンクが 1 行表示されます。**Add machine…** に貼り付ければ、追加とペアリングが済みます。自分が使っている Mac にエージェントは不要です。その Mac で **Settings → Share this Mac to Fleet** をオンにしてください。

エージェントは状態を知らせるだけで、これを通してマシンの何かを変えることはできません。接続はすべて暗号化され、そのマシンのトークンが必要です。証明書が変わったマシンへの接続は拒否します。

**📖 [Fleet マニュアル](docs/fleet.md)**（英語）：ヘッドレスの Mac、GPU マシン、root 権限なしで Tailscale につなぐクラウドサーバー、Intel Mac、Windows、つながらないときの確認点。

<a id="android-スマートフォンで見る"></a>

### スマートフォンや iPad で見る

<p align="center">
  <img src="docs/img/phone-fleet.png" width="260" alt="スマートフォンで見た 4 台のマシン">
  <img src="docs/img/phone-gpu.png" width="260" alt="スマートフォンで見た Linux GPU マシン">
  <img src="docs/img/phone-mac.png" width="260" alt="スマートフォンで見た Mac">
</p>

スマートフォンや iPad からもマシンの状態を確認できます。

- **iPhone・iPad**：**[TestFlight でベータ版に参加](https://testflight.apple.com/join/EhqYGfw2)**（iOS 15 以降）。iPadOS 17 以降の iPad では、Mac アプリと同じ画面が表示されます。
- **Android**：**[⬇ APK をダウンロード](https://github.com/kennss/SiliconScope/releases/download/v5.0.0/SiliconScope-Android-0.1.0.apk)**（Android 7 以降）。初回は、ブラウザからのアプリのインストールを許可するかどうかを Android が確認します。アプリは自動では更新されません。新しいバージョンは[リリースページ](https://github.com/kennss/SiliconScope/releases)で公開します。

どちらも最初のテスト版です。Fleet にあるマシンの現在の状態を表示するだけで、操作する機能はありません。

1. Mac の SiliconScope（5.0 以降）で **Settings → Share this Mac to Fleet** をオンにし、**Show QR Code** をクリックします。ペアリング済みの別のマシンは、**Devices** で右クリックすると同じメニューが出ます。
2. アプリで **+** をタップし、**Scan QR code** を選びます。

アプリは、自分のネットワークまたは Tailscale を通じてマシンに直接接続します。

## マシンを操作したくなったら: SpectaShell

Fleet はマシンが何をしているかを見せてくれます。何か手を打つには、そのマシンのシェルが必要です。**[SpectaShell](https://www.calidalab.ai/spectashell/)** は、私が作っている Mac・iPad・iPhone 用のターミナル兼 SSH クライアントです。

- 接続が切れても、iPad がスリープしても、アプリを終了しても、**シェルは元のマシンで動き続けます**。どのデバイスからでも、画面もそのままに再開できます。
- **Claude Code や Codex があなたを待っていると、すぐにわかります**。iPhone のロック画面にも表示されます。
- 普通の SSH なので、アカウントを作る必要はありません。

無料ベータ：[Mac 版ダウンロード](https://github.com/kennss/spectashell/releases/latest/download/SpectaShell.dmg) · [iPad・iPhone 版 TestFlight](https://testflight.apple.com/join/wMgwwcKb) · [ソース](https://github.com/kennss/spectashell)

![Mac の SpectaShell。Claude Code と Codex が返事を待っていて、隣に作業中のページが見えます](docs/img/spectashell-mac.jpg)

## 開発の経緯

オンデバイス AI アプリを作っていたころ、アプリがチップをどう使っているかを見るために、いつも二つのモニターを並べて開いていました。**asitop** と **NeoAsitop** にはチップの数値がありましたが、ほぼそれだけでした。**btop** は美しく情報量も豊富ですが、Neural Engine、Media Engine、メモリ帯域幅は見えませんでした。そこで、両方を一つにしたネイティブアプリを、ターミナルに慣れていない人にも読めるように作りました。いまでは私の Mac で iStat Menus の代わりを務めています。

## 仕組み

数値は、Apple の非公開フレームワーク **IOReport**、**SMC**、HID センサー、公開されているシステムコールから読み取ります。`sudo` は一切不要です。読み取れない値は推測せず、空欄にします。テレメトリもありません。アプリが接続するのは、アップデートの確認と、自分で追加したマシンだけです。

詳しくは **📖 [SiliconScope がチップを読む方法](docs/how-it-works.md)**（英語）をご覧ください。非公開のインターフェースを使うため、Mac App Store では配布できません。

自分でビルドする場合は、英語版 README の [Build & run](README.md#build--run) を参照してください。

計測部分は `SiliconScopeCore` という Swift ライブラリなので、自分のツールに組み込んで使えます。[ライブラリとして使う](docs/library.md)（英語）を参照してください。安定した API ではありません。

いちばん助かる貢献は、このプロジェクトの手元にないチップの測定結果です。コマンド一つで作れます。詳しくは [CONTRIBUTING.md](CONTRIBUTING.md)（英語）をご覧ください。

```sh
/Applications/SiliconScope.app/Contents/MacOS/sscope-cli --chip-report
```

## コントリビューター

**SiliconScope が正しく読めるチップの多くは、このプロジェクトで一度も動かしたことのないチップです。** 手元にあるのは M1 Max 1 台だけです。M2 Max、M3 Ultra、M4 Max、M5 Max、M5 Ultra、Intel への対応は、推測の余地がなくなるほど丁寧に自分のマシンで測ってくれた人たちのおかげです。名前、AI ワークロード分類器、Windows エージェントのように、アプリの一部をまるごと書いてくれた人も、正しそうに見えて実は間違っていた数値を見つけてくれた人もいます。

**👥 [誰が何をしてくれたか](CONTRIBUTORS.md)**（英語）

## Calida Lab のほかの製品

プライバシーを重視し、デバイス上で完結するソフトウェアを作っています（主に Apple Silicon 向け）。

- **[SpectaLing](https://spectaling.calidalab.ai/)**：オンデバイスの文字起こしと、リアルタイム翻訳・同時通訳（Mac/iPad）。プライバシーを重視した MacWhisper の代替です。
- **[SpectArk](https://spectark.calidalab.ai/)**：大事なフォルダだけを守る、macOS 用のリアルタイム・バージョン管理バックアップ。変更は数秒以内に保存され、Time Machine のような復元ポイントから戻せます。保存先は任意のディスクや NAS です。
- **[SpectaBooks](https://spectabooks.calidalab.ai/ja/)**：手持ちの本を読むためのリーダー。自分のフォルダ・iCloud Drive・Google Drive にあるテキスト・EPUB・PDF・コミックを開け、読んでいた位置は iPhone・iPad・Mac の間で引き継がれます。読み上げと翻訳はデバイス上で処理します。
- **[SnowChat](https://snowchat.calidalab.ai/)**：Signal プロトコルを独自に実装した、エンドツーエンド暗号化のメッセンジャー。
- **[SnowClaw](https://snowclaw.calidalab.ai/)**：プライバシーを守るエージェント型 AI のリファレンスアーキテクチャ（ワーキングペーパー）。
- **[Spectalo](https://spectalo.calidalab.ai/ja/)**：オンデバイス AI の字幕と翻訳を備えた動画プレーヤー。

## ライセンス

MIT © 2026 Kennt Kim — 詳しくは [LICENSE](LICENSE) をご覧ください。

**SiliconScope** の名称とアプリアイコンは MIT ライセンスの対象外です。改変版を配布する場合は、別の名称とアイコンをお使いください。

**→ [www.calidalab.ai](https://www.calidalab.ai/ja/)** · [@kennss](https://github.com/kennss)

翻訳の改善案はいつでも歓迎します。PR をお送りください。
