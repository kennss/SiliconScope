# Changelog

## v5.0.0 — 2027-01-02

**A machine in Fleet that stops answering says so.** It kept its green dot and its last readings for as
long as the app ran. After 15 seconds without an answer the readings are now removed, and it shows
"No response" with the time it was last seen.

**One machine that is off no longer holds up the others.** Every refresh waited for the slowest
machine, so one that was off slowed all of them down to its 6-second timeout, and one that was off
but still advertised on the network could keep the others off the list. Each machine is now looked
up and asked on its own. One whose address on the network has changed is found again.

**Another Mac's page is complete.** Its charts had always been empty. They now fill from the moment
you watch it, with a gap where it didn't answer. Its bandwidth per engine and its Media Engine read
"—" although it had sent them.

**🌡️ Linux machines report CPU and memory temperatures.** They come from the kernel's own sensor
drivers, so they need neither root nor lm-sensors, and show on the server's CPU / RAM card. Memory
needs modules that have a sensor. A machine without sensors, such as most cloud servers, shows
none. Run the installer again on the machine to update its agent.

**Pair by QR code.** The coming SiliconScope app for iPhone and iPad, now in testing, scans a
machine's pairing from the Mac's screen: **Show QR Code** is in Settings under Share this Mac to
Fleet, and in the right-click menu of a paired machine.

**An app for Android phones.** A first test version, `SiliconScope-Android-0.1.0.apk`, is among
this release's files, for Android 7 or later. It shows the machines in your Fleet, and pairs by
scanning the same QR code.
[How to install it](https://github.com/kennss/SiliconScope#on-an-android-phone).

Also: a machine reached at more than one address is one row; percentages in Fleet are rounded
instead of cut off; free memory in the Memory card's bar is no longer drawn nearly white.

Agents: Mac **1.5.0**, Linux **1.7.0**. Both now also tell paired viewers the machine's Tailscale
address, if it has one.

## v4.9.7 — 2026-12-29

**Full screen gives the whole display to the dashboard.** The title bar now slides away along with
the menu bar, and comes back when the pointer reaches the top edge. It used to stay, which cost
the most on a small display such as an iPad used as a second screen. This needs macOS 15 or
later; on macOS 14 the title bar stays (#96).

**Cards fill a tall window.** Height that used to be left blank under the cards now goes to them:
the charts get taller and the process list shows more rows. No card gets shorter than it was, and
when they do not all fit, the window still scrolls. The Network and Disk charts now start level,
whatever is listed above them.

Agents unchanged: Mac **1.4.5**, Linux **1.5.3**.

## v4.9.6 — 2026-12-15

**SiliconScope no longer grows heavier the longer it runs.** On a Retina display, each chart
wider than about 250 points left one of the system's render timers behind every time it redrew,
once a second. After four and a half days the dashboard held 287,000 of them and 1.2 GB of
memory, and idle CPU had crept from about 8 % after a restart to about 15 %, because every timer
the app set paid for the pile. It comes from SwiftUI's `Canvas`; the charts are now drawn as
shapes, which leave nothing behind, and look the same. A window on a non-Retina display was not
affected.

**Updates install themselves.** SiliconScope downloads an update in the background and installs
it the next time you quit it. It does not relaunch on its own: a monitor that restarts loses its
charts. "Automatically install updates" in Settings turns it off.

Agents unchanged: Mac **1.4.5**, Linux **1.5.3**.

## v4.9.5 — 2026-12-11

**The Mac agent no longer stops answering after a while.** Its sample loop never let go of the
pipes it opened to run `ps` and `system_profiler`: about 85 stayed open after four and a half
minutes, and an agent that had run for 13 days held 2,545 and reset every TLS handshake, so its
Mac dropped out of Fleet until the agent was restarted. The process stayed up, so launchd
did not restart it. Each pass now releases what it opened. @mimen found the cause in their fork.

**GPU memory is called VRAM everywhere.** The same reading was "Mem" on the dashboard's GPU
card, "GPU memory" in the GPU dropdown and in Settings, and "VRAM" on Fleet tiles. On the
dashboard "Mem" also named the memory-pressure state and the Memory card's trend. It is now
VRAM in all of them: the bytes the GPU holds now, out of unified memory.

**Memory in use is bars, like every other chart.** Under the Memory & Bandwidth card's BW
bars, memory in use was still a line, and so was the MEM row among the SS cockpit's bar rows.
Both are bars now, one per sample.

Mac agent **1.4.5**; Linux agent unchanged at **1.5.3**.

## v4.9.4 — 2026-12-05

**🌡️ The Sensors card draws its temperatures as bars.** Each sensor group's temperature was a thin
line under its row, and the card stood half empty beside the Processes table. Each group now has
a bar chart, one bar per sample like every other chart on the dashboard, and the four charts share
the card's height. Opening a group to see its sensors still works; if the list no longer fits,
the card scrolls.

**A busy Apple GPU no longer reads 0 W in Fleet.** A Fleet tile printed GPU watts as whole
watts, cut off rather than rounded. An M1 Max's GPU at 65–78 % on its lowest clock draws
0.5 W, so its tile read "GPU 46 % · 0W". Below 10 W the figure now has one decimal ("0.5W"),
and above it is rounded. A Linux server's page writes its GPU watts the same way.

**A loaded Ollama model's name stays on one line.** On a Linux server's page, the AI Runtime
card put a "loaded" tag beside a loaded model, and in a card a third of the row wide the name
broke in two ("gemma4:1" / "2b"). A loaded model is now its name and dot in green, as on its
Fleet tile, and the name keeps one line.

Agents unchanged: Mac **1.4.4**, Linux **1.5.3**.

## v4.9.3 — 2026-11-30

**📊 Fleet and the Linux server view are all bars.** v4.9.0 moved the dashboard, the
dropdowns and the popover to bars, one per sample; Fleet and a Linux server's page still
overlaid two lines. Each Fleet tile is now rows of two bar charts side by side, GPU | VRAM,
CPU | RAM and on a Mac Neural Engine | memory bandwidth. On a Linux server's page the GPU /
VRAM and CPU / RAM cards stack two bar charts of equal height, and the two cards are the
same height. Memory in use is bars there too, so a sample's two readings sit in the same
column. In the Inspector, CPU, IPC and power are bars with their peak printed; memory stays
a line.

**A menu-bar graph draws two series at most.** At menu-bar height, a GPU graph of GPU,
Media, Neural Engine and VRAM came out a few pixels per band. A graph now takes one or two
series. A GPU graph saved with more keeps GPU and VRAM, and switching the GPU item to a
graph picks those two.

**Unmeasured is no longer drawn as 0.** This Mac's Fleet tile started its RAM chart at 0 on
every launch, from the first tick, before memory was read. The Inspector drew its first
sample, and IPC with no cycles counted, as 0. Both are gaps now.

Agents unchanged: Mac **1.4.4**, Linux **1.5.3**.

## v4.9.2 — 2026-11-23

**M5 Ultra: memory bandwidth read about 1 % of the real traffic.** On the M5 Ultra the
per-requestor bandwidth channels don't carry the traffic: with the GPU streaming 1091 GB/s,
its channel stayed at 1 GB/s, and SiliconScope showed about 13 GB/s in total. The total now
comes from the memory controllers, one per die, which read 1066 GB/s in the same run. Their
split by CPU, GPU and media isn't readable on this chip, so those rows show "—", as on the M3
Ultra. The bandwidth ceiling for the M5 Ultra is now Apple's 1.2 TB/s. Measured by
@KoheiKanagu with `--chip-report` ([#95](https://github.com/kennss/SiliconScope/issues/95)).
The `--chip-report` zip also no longer carries a "._" metadata file for each report file.
@KoheiKanagu reran it on the fix: 1067.5 GB/s against 1096.8 timed by the kernel.

**An idle Ultra no longer flickers to "128 GB/s".** At rest each die's memory controller sits
in its lowest band, which only says traffic was under 64 GB/s, so SiliconScope shows
"< 128 GB/s". A couple of brief bursts in a second of samples used to turn that into a
reading of 128 GB/s, nearly all of it the floor's label. A total now stays a bound while
more than half of it comes from that floor. This applies to the M3 Max, M3 Ultra and M5 Ultra.

**M3 Ultra: both dies' CPU temperatures.** The sensor table read only the first die's CPU
keys, so a load macOS ran on the second die left SiliconScope's CPU temperature nearly flat.
On an M3 Ultra the Sensors card now lists both dies' CPU sensors, named by die ("Die 1
CPU 1–8", "Die 2 CPU 1–8") because which sensor sits on which core isn't known, and the CPU
temperature includes both. Two keys that read the same sensor as two others (`Tf0E`/`Tf4E`)
no longer show the same value twice. @SpencerCurtis measured which die each key follows,
recording where macOS ran the load, and checked the result on his Mac Studio
([#94](https://github.com/kennss/SiliconScope/issues/94)). Other M3 chips are unchanged.

Mac agent **1.4.4** (both changes reach Fleet: the M5 Ultra bandwidth and the M3 Ultra's
second-die temperatures). Linux agent unchanged at **1.5.3**.

## v4.9.1 — 2026-11-20

**No zeros where nothing was measured.** M3 Max and M3 Ultra (and A18) report only total
memory traffic, not how it divides between CPU, GPU, media and the rest. Those rows used
to read 0 GB/s, so a GPU at 100 % looked like it moved no memory. They now read "—", and
the Media Engine shows "— total only" instead of "idle", because its activity can't be
measured on these chips either. The total is still shown and charted.

**For contributors: `sscope-cli --chip-report`.** One command measures your Mac the way a
sensor, power or bandwidth contribution needs it, and saves one zip on your Desktop. It
measures at rest, then E-cores only, every core, the GPU only, and a GPU kernel streaming
memory, each for a minute after a cool-down. It takes about 12 minutes and asks first.
The summary inside shows how much each temperature key rose under each load, and the
memory bandwidth SiliconScope read beside what the GPU timed itself moving. Nothing is
uploaded. The zip has no host name, IP address, serial number or process list. The
procedure is the one @SpencerCurtis worked out by hand for the M3 Ultra
([#93](https://github.com/kennss/SiliconScope/issues/93)).

Agents unchanged: Mac **1.4.3**, Linux **1.5.3**.

## v4.9.0 — 2026-11-20

**📊 Bar charts.** Every chart that moves second to second (CPU, GPU, Neural Engine,
Media, memory bandwidth, network, disk) is now dense bars, one per sample, each in its
own panel with its reading beside its name. A line drew a slope between two samples
through values that were never measured; a bar is one reading. Upload and download,
and disk write and read, share one panel: out above, in below. Temperatures and memory
in use stay lines. The dashboard, the dropdowns, the popover and the menu-bar graph
items all draw the same way.

**🙈 Hide dashboard cards.** Use **Settings → Dashboard**, or right-click a card's
title. A hidden card is also not measured, unless another card, the menu bar or an
alert still needs the same reading.

**Clearer readings**
- PIDs and ports have no thousands separator (88954, not 88,954).
- Process names that macOS cuts at 32 characters are shown in full.
- **BY APP** folds the process table by app. The dropdowns' top lists always do.
- The model budget reads "~16B in 11 GB usable" in both the popover and the dashboard.
  Its tooltip shows the arithmetic.
- The memory banner appears only on critical pressure or sustained swapping, the same
  conditions as the notification. macOS's "warning" level shows as colour only: the
  Memory card's border, and "Elevated" in AI Workload, which now agrees with it.
- The popover shows the whole Mac's power when the SoC counters are stale, instead of
  "SoC power —".
- SSD details fold into one "SSD health" line. Critical SMART warnings stay visible.
- Smaller fixes: "Thermal" labels thermal pressure in Sensors; AI Workload says "GPU ·
  ANE idle" instead of "Idle"; the header battery has an icon; IP addresses are no
  longer cut in the middle.

**M3 Ultra on macOS 27**
- CPU clocks, CPU power and the Neural Engine now read. The two dies prefix every
  channel name with `DIE_0_` or `DIE_1_`
  ([#92](https://github.com/kennss/SiliconScope/pull/92), @SpencerCurtis).
- Memory bandwidth now reads both dies; it read about half. An idle reading below the
  histogram's resolution shows as "< 128 GB/s" instead of a number. Confirmed on a
  Mac Studio M3 Ultra: idle reads "< 128 GB/s", and a memory-streaming GPU kernel
  reads about 730 GB/s ([#93](https://github.com/kennss/SiliconScope/issues/93), @SpencerCurtis).

Agents: Mac **1.4.3** (the M3 Ultra readings). Linux unchanged at **1.5.3**.

## v4.8.2 — 2026-11-11

**New setting: keep measuring while the window is hidden.** To save energy,
SiliconScope measures only what the menu bar and alerts show while its window is
covered, minimized or closed, so the window's charts have a gap for that time. Turn
on **Settings → Keep measuring while the window is hidden** to keep every chart
continuous. It is off by default; on, a hidden window uses about one percent more of a
CPU core. ([#90](https://github.com/kennss/SiliconScope/issues/90), @Borda)

Agents unchanged: Linux **1.5.3**, Mac **1.4.2**.

## v4.8.1 — 2026-11-02

**Fixes**
- The "Memory swapping" warning — the banner, the red menu-bar icon and the
  notification — no longer fires when a single page is swapped out on a machine with
  plenty of free memory. It now needs swap-out above 64 pages/s (about 1 MB/s) for
  more than half of the last 3 seconds, at any refresh interval. A replayed recording
  shows the same verdict the live dashboard showed, and the menu bar's Swap-outs row
  turns red only above the same rate.
  ([#88](https://github.com/kennss/SiliconScope/issues/88),
  [#89](https://github.com/kennss/SiliconScope/pull/89), @iSaddam)

Agents unchanged: Linux **1.5.3**, Mac **1.4.2**.

## v4.8.0 — 2026-10-29

**🧑‍💻 AI runtimes run by another account.** When Ollama, oMLX or another runtime runs
under a separate user — an `ai` account serving models for you — SiliconScope now
detects it and asks its API, as it does for your own. Python runtimes started from a
venv on Homebrew's or python.org's Python (mlx_lm, vLLM, MTPLX …) and oMLX installed
with pip are detected too, under any account. Other users' processes are used for
detection only; the Processes card still lists yours.
([#85](https://github.com/kennss/SiliconScope/issues/85), @martin-kufner)

**🎮 GPU processes in Fleet.** On a Linux GPU box, each process now shows its share of
the card (SM %), and graphics processes — a display server, a desktop shell — are
listed with a label. Needs Linux agent 1.5.3.

**Fixes**
- The dashboard and menu bar could stop updating until the app was restarted, when a
  Bluetooth query for AirPods battery hung. That query now runs in the background with
  a time limit, and any part of sampling that stalls is logged by name.
  ([#86](https://github.com/kennss/SiliconScope/issues/86), @Borda)
- On chips with no ANE state channel (M4 Pro, M2 Pro), the ANE row shows the engine's
  memory traffic instead of watts alone.
  ([#87](https://github.com/kennss/SiliconScope/issues/87), @ebekebe)
- `sscope-cli --power-debug` converts each channel by its own unit: an M6's 0.014 W
  GPU no longer prints as 13,733 W.
  ([#84](https://github.com/kennss/SiliconScope/issues/84))
- Linux agent: LM Studio's log stream no longer keeps running after the agent is killed.

Agents: Linux **1.5.3**, Mac **1.4.2** (other accounts' runtimes, and the time-limited
tools above).

## v4.7.0 — 2026-10-19

**🎛️ Every card in a multi-GPU box.** A Linux machine with more than one NVIDIA card
now shows each of them in Fleet: a chip per card with its load, memory and temperature,
and the page below — charts, details, processes — describes the card you pick. Each
card keeps its own history, so switching cards doesn't mix their charts. The overview
tile charts up to two cards and lists the rest; the sidebar shows every card's load.

**Processes on the card they actually use.** The Linux agent matches each GPU process
to its card by the card's UUID, so a job on GPU 1 is listed under GPU 1, and a process
that uses two cards appears under both, with the memory it holds on each. Every
process also shows the account it runs as — on a shared box, that is who holds the
card. An older agent lists every process under the first card, as before.

**🌐 Your local addresses.** The Network section shows each interface's IPv4 and IPv6
addresses in its row; expand it for the full, copyable addresses. VPN and tunnel
interfaces are listed under More addresses. Nothing is looked up online.
([#79](https://github.com/kennss/SiliconScope/pull/79), @evn88)

**Fixes** — all four from @nova28:
- Fleet could crash the app while polling, when a connection was closed just as a
  request was about to use it. ([#83](https://github.com/kennss/SiliconScope/pull/83))
- With notifications on and the window closed, the GPU throttle alert was judged on
  the last temperature and power measured while the window was open. It now measures
  them. ([#81](https://github.com/kennss/SiliconScope/pull/81))
- A menu-bar dropdown now gives back its memory when it closes. Before, it held on to
  about 110 MB of graphics memory for the life of the app on a 5K display.
  ([#80](https://github.com/kennss/SiliconScope/pull/80))
- A remote Mac whose GPU power is still pending, or that has no GPU sensor, no longer
  reads "0W · 0°C" in Fleet; the value is left out.
  ([#82](https://github.com/kennss/SiliconScope/pull/82))

The Linux agent is now **1.5.0** for the per-card processes and accounts above; the Mac
agent is unchanged at 1.4.1.

## v4.6.0 — 2026-10-16

**🔌 Which network carries the traffic.** The Network section lists each interface
under the totals — Ethernet, Wi-Fi — with its own download and upload, the one
carrying the default route first. An interface needs a routable address to be
listed, so internal link-local-only interfaces stay out. The totals no longer count
VPN tunnels: a `utun` interface (Tailscale, WireGuard) carries the same bytes your
Wi-Fi or Ethernet already counts, so they were counted twice.
([#74](https://github.com/kennss/SiliconScope/pull/74), @ticlazau)

**💾 What your SSD has done.** The internal SSD's reads and writes since boot — from
the storage driver's own counters, so they include everything before SiliconScope
started — and over its lifetime. Its NVMe SMART readings, read-only: remaining
rated endurance, temperature, spare capacity, media errors, and each critical
warning by name rather than folded into a health score. On the dashboard's Disk
card and the SSD menu. ([#77](https://github.com/kennss/SiliconScope/pull/77),
@evn88)

Disk sampling also got cheaper on the way: one driver enumeration and one read per
tick serve both the activity rates and the new totals.

The Mac agent is now **1.4.1** for the network totals above; the Linux agent is
unchanged at 1.4.0.

## v4.5.2 — 2026-10-06

**Fleet stops polling when the sidebar is collapsed on This Mac.** 4.5.1 polled
whenever the window was on screen, but with the Devices sidebar collapsed and This
Mac selected, no fleet data is shown anywhere — and the machines were still polled
every 3 s. Now they are polled only while something shows them: the sidebar (each
row is a machine's live summary), the Fleet overview, or a machine's page. Collapse
the sidebar on This Mac and every agent connection closes; open it, or switch to
Fleet, and polling resumes at once, with a break in the charts for the time in
between. ([#71](https://github.com/kennss/SiliconScope/issues/71))

## v4.5.1 — 2026-10-05

**Fleet uses the network only while its window is on screen.** It used to poll
every machine every 3 s for as long as the app ran, and each poll opened a new
TLS connection: about 11 KB a poll between two Macs, around 9 GB a month per
machine, most of it handshake rather than data. Now:

- **Window closed or minimised: nothing.** No machine is polled and every
  connection is closed. Finding machines on your LAN keeps running.
- **Window open: one connection per machine**, kept open between polls, and the
  reply is **gzipped** — 7.7 KB → 2.4 KB from a Mac, 1.5 KB → 0.6 KB from a Linux
  box.
- **Window back:** polling resumes at once, and the charts show a break where
  nothing was measured instead of joining two readings hours apart.

Measured against a cloud agent, one minute each: 106 KB with the window open in
4.5.0, 29 KB now before the agent was updated, nothing with the window closed.
**Update your agents to 1.4.0** for the compression, and for a Mac agent to keep
the connection open. ([#71](https://github.com/kennss/SiliconScope/issues/71),
diagnosed and measured by @fatcutegg)

- A Mac's Fleet tile said "ANE 0% · BW 271 GB/s", which read as the Neural
  Engine's own traffic. It is the whole chip's memory bandwidth, and now says
  "Mem BW".

## v4.5.0 — 2026-09-30

**Machines added by a Tailscale or VPN address now connect.** macOS's App
Transport Security exempts only local addresses. For anything else — Tailscale's
100.x included — it demanded system trust before SiliconScope's own check of the
agent's certificate could run, and the agent's self-signed certificate can't pass
it. Every such machine failed with "An SSL error has occurred" (-1200 / -9802).
LAN machines were never affected. The connection still pins the agent's
certificate on first use, as before.

### Fleet

- **An NVIDIA box answers the questions asked of Apple Silicon.** Besides
  utilisation, VRAM, temperature and power, a Linux GPU box now reports
  memory-controller utilisation (bandwidth-bound?), SM and memory clocks against
  their maxima, the P-state, fan speed, NVENC / NVDEC, and **why the clocks are
  held down**: power cap, thermal slowdown, power brake.
- **What runs on it.** Docker containers with their restart counts — a container
  that reads "running" but has restarted 400 times shows in amber. A ComfyUI
  server's queue. Which process holds the VRAM, named by its script and
  container rather than "python3".
- **A cloud server without a GPU** shows its containers too (they were dropped
  on a machine with no card), and a Fleet tile counts a box's containers.
- **Docker without root.** The Linux agent reads `DOCKER_HOST`, so it can use a
  read-only socket proxy instead of the Docker socket, whose group is root in
  all but name. The installer takes `SSCOPE_USER` (runs the agent as its own
  no-login user) and `SSCOPE_DOCKER_HOST`, and on a tailnet it prints a second
  pairing link with the Tailscale address.
- **An Intel Mac's fans and temperatures** show, and "fanless" appears only when
  the Mac really has no fan. Intel sensors are named where their meaning is
  documented the same on every model, so the CPU die's three readings no longer
  look like duplicates. The Mac agent also builds with Swift 6.1 now.
  ([#69](https://github.com/kennss/SiliconScope/issues/69), tested by @dewylouis)
- **Synology and other older systemd** (DSM 7 runs 219): the installer creates
  the agent's state directory itself, so the pairing token it prints is the one
  the agent uses.
- A loop-mounted file image is no longer listed as a disk.
- **The empty Fleet page** shows the install command with a copy button, and
  links to the new [Fleet manual](docs/fleet.md): headless Macs, GPU boxes, a
  cloud server over Tailscale, changing a token, and troubleshooting by symptom.
- Both agents are now **1.3.0**. Update them to get the new fields; an older agent
  keeps working and simply sends less.

### Local AI runtimes

- **LM Studio reports only what it has loaded.** Its OpenAI-compatible model
  list can include every downloaded model, and was being read as the loaded set.
  (pointed out by @TianjinAI in [#66](https://github.com/kennss/SiliconScope/issues/66))

### Docs

- [Using SiliconScopeCore as a library](docs/library.md) — for linking the
  measurement layer into your own tool.
- Lockdown Mode and a block-all firewall keep a Mac out of Fleet, and how to let
  it in. ([#63](https://github.com/kennss/SiliconScope/issues/63), worked out by
  @progenitor-amborella)

## v4.4.0 — 2026-09-24

**macOS 27 changed how Apple Silicon reports energy, and SiliconScope read it as
0 W.** The per-domain energy counters no longer move on every read. How often they
do depends on the chip: an M5 Max publishes them in batches about 2 s apart; an M1
Max only at power-management events — roughly every 30 minutes, and whenever the
display turns on or off. A fixed one-second delta turned the first into 0 W
alternating with double values and the second into 0 W almost always.

SiliconScope now works out which of these it is looking at from the counters
themselves, and says what it knows: live watts where they are live, an average
over the span it covers — marked "~" — where they are not, and "—" until it has a
span, never a zero. GPU power is still live on macOS 27 (`GPU Energy` moves on
every read, and matches the old rails to within 3 %), so it stays live.
([#65](https://github.com/kennss/SiliconScope/issues/65), reported by @Borda)

**🧠 The Neural Engine gauge is live again.** With ANE watts reduced to a
half-hour average on some Macs, the gauge sat at nothing while Whisper ran on the
ANE. Its activity is measured somewhere else too — IOReport's per-cluster
ACT/INACT residency, which is independent of the energy counters — and that is
what the ANE gauge, the menu-bar ANE item and Fleet show now. The ANE also has its
own memory-traffic lane (it was folded into "other"), so the line reads
"100% · 7.3 GB/s": what it is doing and how much data it moves, both live.

**The header shows the whole Mac's power** when the SoC figure is not live — the
SMC's system reading, labelled "system", never passed off as SoC power.

**A closed window stops measuring.** Closing or minimising the dashboard used to
stop the drawing but not the sampling. Now only what is on screen — the menu-bar
items you have, alerts, a recording — is sampled: with the window hidden and no
menu-bar items, CPU use dropped from 5.2 % to 1.0 % here.
([#13](https://github.com/kennss/SiliconScope/issues/13), reported by @shirok1)

### Fleet

- **Remote Macs report much more**: thermal state, disk capacity and throughput,
  network throughput, battery, the running AI runtimes with their loaded model,
  and the top processes. ([#56](https://github.com/kennss/SiliconScope/issues/56),
  requested by @parkamonster)
- **Windows agent** — CPU, memory and NVIDIA GPUs through the same `nvidia-smi`
  path as Linux. There is no prebuilt binary or installer yet; see the README to
  build it. ([#61](https://github.com/kennss/SiliconScope/pull/61), @mimen)
- **Linux disk capacity**, with the container bind-mount and NAS edge cases
  handled. ([#62](https://github.com/kennss/SiliconScope/pull/62), @mimen)
- Both agents are now **1.2.0**. Update them to get the new fields; an older agent
  keeps working and simply sends less.

### Local AI runtimes

- **MTPLX and DS4 are detected**, and their loaded model is read. Only a process
  seen to be their server is asked — both default to port 8000, shared with oMLX
  and Rapid-MLX, and both have CLIs that serve nothing, so assuming the port would
  report another server's model under their name. (asked by @kruzif-x in #57)
- **LM Studio's loaded model shows again** — the process that actually holds the
  model was not being seen, so the runtime looked empty.
  ([#64](https://github.com/kennss/SiliconScope/issues/64), reported by @havard-vold)
- **oMLX shows the model that is loaded**, not the first one it has installed.
  ([#67](https://github.com/kennss/SiliconScope/pull/67), @TianjinAI)
- Quitting SiliconScope no longer leaves an `lms` process behind.

### Sensors ([#57](https://github.com/kennss/SiliconScope/issues/57), verified by @kruzif-x)

- `tcal` is a fixed calibration point (51.9 °C on every machine we have data for),
  not a reading; it no longer becomes the CPU maximum.
- When the SMC's core keys fail, the substitute comes from the HID die sensors
  nearest the cores rather than every rail.
- The battery temperature is read on MacBooks that use the per-chip sensor tables
  (it read 0 °C there), and the SMC's `ioft` type is decoded.
- `sscope-cli --sensors` prints a rejected value as rejected, and the key dump
  shows raw bytes for any type it cannot decode.

## v4.3.1 — 2026-09-14

**An Intel Mac still read "Apple Silicon" — from our side this time.** 4.3.0
stopped the Intel agent sending a fabricated Apple block, and the label survived
anyway: the viewer resolved a remote machine's name from that block, then from a
GPU, and an Intel Mac now sends neither. The fabrication moved rather than went
away.

The name had no home of its own on the wire. It is a property of every machine,
not an Apple-Silicon one, so it travels on the common CPU block now — filled from
sysctl on both architectures, and from `/proc/cpuinfo` by the Linux agent. And a
machine that did not tell us what it is is no longer assumed to be an Apple
Silicon one: the name resolves to nothing and the header shows nothing, rather
than a claim. A Linux GPU box keeps the heading it has always had.

**Update the agent on any Intel Mac in your fleet** for it to report its real
name — the app alone is not enough, since the name has to be sent.
([#56](https://github.com/kennss/SiliconScope/issues/56), caught by @parkamonster
within the hour)

**🌡 Single digits are not a die temperature.** On an M2 Max under macOS 26.6.2
the SMC intermittently serves a fixed six-value cycle — 5.3 / 6.0 / 6.7 / 7.4 /
8.4 and blanks — on the CPU core keys, flipping per bank every second or two.
SiliconScope published them, so a running die read 6.7 °C and the CPU header
alternated between 42 °C and 7 °C.

It is not our decode: a second, unrelated SMC reader sees the identical values on
the identical keys, so they are served to anything that reads them. We cannot fix
what the SMC returns, but we can decline to call it a temperature. A powered die
is warmer than the room it sits in — every verified idle reading across M1, M2,
M4 and M5 is 37 °C or above — so a die sensor reporting single digits is dropped
rather than shown, and when every core key is affected the reading comes from the
HID sensors instead, which are a different interface and were unaffected. Things
that genuinely run cool keep their own floor: a battery at 31 °C and NAND at
26 °C are real. Machines reading correctly are untouched.
([#57](https://github.com/kennss/SiliconScope/issues/57), diagnosed by @kruzif-x
with ten runs, a cross-reader comparison and a two-minute watch)

## v4.3.0 — 2026-09-14

**SiliconScope was starting LM Studio, and restarting it.** `lms log stream` — the
only way LM Studio reports a decode rate — starts LM Studio in service mode when
it is not already running. The token-rate watcher ran it at startup and, whenever
the stream ended, again 15 seconds later, forever. So SiliconScope launched LM
Studio at login and brought it back within 15 seconds of you quitting it. The app
and the headless agent each did this independently, so killing it could not win.
It also happened with **Connect to local AI runtimes** switched off, which is the
setting that should have governed it.

The watcher no longer has an entry point that spawns anything on its own. It
attaches only while an LM Studio process is actually observed, from the process
scan the app already performs — the same rule the llama.cpp port has followed
since 4.2.0: read what is there, never ask a runtime's CLI and thereby summon it.
In the app the toggle now governs this too, as its own description always
promised. A monitor may not start what it monitors.
([#60](https://github.com/kennss/SiliconScope/issues/60), reported by @vgorlovi)

**💻 An Intel Mac in your fleet now reports what it actually has.** It used to
announce itself as "Apple Silicon" with 0 cores, 0 % CPU, a 0 °C GPU with
fabricated VRAM, and a Neural Engine row — a 2019 i9 has none of those. The one
missing IOReport group took the core count and the chip name down with it, and
the rest was built from zeroed samples. Core count and CPU usage come from sysctl
and mach, which are correct on both architectures, so they are read directly now;
the GPU and Apple blocks are omitted rather than sent as zeros.

The chip-level metrics stay absent on Intel, because the hardware is: no Neural
Engine, no Media Engine, and no unified-memory bandwidth or per-domain power,
which come from an interface only Apple Silicon publishes. That is now written in
the README in all six translations, where the platform line used to describe the
app and leave the agent unsaid. The app itself remains Apple Silicon only.
([#59](https://github.com/kennss/SiliconScope/pull/59) by @mimen, for
[#56](https://github.com/kennss/SiliconScope/issues/56) raised by @parkamonster)

**🌡 M5 Max reports a memory temperature.** The `m5` sensor table curated no
memory keys at all, so the Memory group was simply empty on those machines.
`Tm0p` reads back around 55 °C on an M5 Max and is now included; `Tm1p`/`Tm2p`,
which the M4 table carries, were probed on that die and are absent, so they are
left out rather than listed unverified.
([#58](https://github.com/kennss/SiliconScope/pull/58) by @mimen, verified on
hardware)

## v4.2.0 — 2026-09-05

**A menu-bar app whose menu bar needed a window.** Set SiliconScope to launch at
login and it came up as a Dock icon with an empty menu bar — no CPU, no GPU, no
anything — until you clicked the icon and a window appeared. The sampling loop
that draws the menu-bar items was started from the dashboard window, so with no
window there was nothing to draw from. Startup now belongs to the app, not to a
window: the monitor, the Dock-icon setting and Fleet all come up at launch, and
a login launch no longer pulls the window in front of what you were doing.
([#51](https://github.com/kennss/SiliconScope/issues/51), reported by @csthenry)

Two things had been quietly riding on that same window. "Show Dock icon" off
still showed one at login, because the setting was applied from the window that
never opened — the exact mode Settings recommends was the one that did not hold.
And a Mac with **Share this Mac** enabled stayed invisible to its own fleet until
somebody opened its dashboard.

**🔌 SiliconScope was knocking on ports nobody asked it to.** It sent
`GET 127.0.0.1:8080/metrics` and `:8081/metrics` every three seconds on every
Mac — no runtime detection in front of it, whether or not any AI runtime was
installed, roughly 57,000 requests a day — and whoever else owned 8080 received
all of them. Three separate places guessed at a port instead of looking; they now
take the one a llama.cpp process was actually observed on, and the watcher no
longer carries a list of ports to try, so it cannot reach anything nobody pointed
it at. Measured on a machine with no llama.cpp: 16 requests to each port in 45
seconds before, zero after.
([#53](https://github.com/kennss/SiliconScope/issues/53), reported by @csthenry,
who also traced it to the right line)

**🖥 The dropdown opened on the wrong desktop.** With a full-screen app in front,
a menu-bar icon still responded to the click but its panel opened back on Space 1
where you could not see it. A status item's popover does not inherit the status
bar's own Spaces behaviour, so it was never allowed onto the Space you were
looking at.
([#49](https://github.com/kennss/SiliconScope/issues/49), reported by @blackbox-zz)

**🌓 A light-mode button in a dark window.** SiliconScope's window is
unconditionally dark, but it had never said so, so on a light-mode Mac macOS drew
the chrome for a light app over it: a pale sidebar-toggle chip and a title in
dark-on-dark. The menu-bar dropdowns had the same seam. The menu-bar icons still
read the real menu bar, so they keep matching your wallpaper rather than the app.
([#50](https://github.com/kennss/SiliconScope/issues/50), reported by @chapter09)

**🏷 Fleet machines can be renamed — and the list is finally in an order you can
read.** "It seems random." It was not: the list has always been alphabetical, but
it sorted on the mDNS instance name while showing the machine's hostname, and
those are different strings — a Mac advertising "Mark's Mac mini" reports
"mark-mini". An order keyed on something you cannot see is indistinguishable from
no order. One name now does both jobs, and you can set it yourself: right-click a
machine → **Rename…**. The name is yours and stays on this Mac; empty the field
to go back to the one the machine reports. Renaming never touches the machine's
pairing — its token and pinned certificate are keyed separately and survive it.
([#55](https://github.com/kennss/SiliconScope/issues/55), asked for by @parkamonster)

**🧹 `--uninstall` reinstalled the agent.** The one-line installer hands macOS off
to the Mac installer, and the handoff dropped the flag you typed — so asking to
remove the agent installed it again. The uninstall itself had been there since
#34; it was never reached. The README had the mirror image of the same problem:
install was a copy-button block while uninstall was prose with the URL trimmed to
`…/`, so the command you need while trying to get rid of something was the one
you had to reassemble by hand. It is a block of its own now, in all six
languages.
([#54](https://github.com/kennss/SiliconScope/issues/54), reported by @parkamonster)

**🤖 mlx-dspark is recognised.** `mlx-dspark serve` drives the GPU while the AI
card said "No local AI runtime detected" — its console entry point is a shebang
Python file, so macOS reports the interpreter and the real name lives in argv.
SiliconScope now reads it there and follows the `--port` it was actually started
with. A Homebrew-installed **Ollama** was invisible for a related reason: its
server carries neither `/Ollama.app/` nor `/.ollama/` in its path, and only its
model-loading child was ever detected.

**Also fixed.** Memory bandwidth stayed at 0 on an M3 Max under macOS 27, where
`PMP0` exposes only the aggregate histogram
([#46](https://github.com/kennss/SiliconScope/issues/46), reported by
@Collinw24). An unpopulated IOReport energy rail reports `INT64_MIN`, which was
being summed as a real reading
([#42](https://github.com/kennss/SiliconScope/pull/42), fixed by @YuriNachos). A
battery whose capacities cannot be read reported "0 % — Normal"; unknown health
now says so instead of claiming a healthy cell.

## v4.1.3 — 2026-08-10

**Fleet can tell you which machine is generating, and how fast.** It already
knew which models were resident on a remote box; it could not tell you whether
anything was being done with them. GPU utilisation answers that badly — a 0.6B
model held **260 tok/s** on an RTX 3090 while the counter read **0 %**.

**⚡ Every machine reports the decode rate its runtime measured.** The number
appears in three places — the sidebar row, the Fleet tile, and the machine's own
page — for Linux and Mac agents alike, and every card that was there before is
unchanged. Two sources, because the runtimes disagree about how to expose it:
**llama.cpp**'s `/metrics` (start it with `--metrics`), and **LM Studio** via
`lms log stream --json --stats`. Ollama publishes no server-side rate at all, so
it stays absent rather than reporting a zero — a missing measurement and a
measured 0 tok/s are different facts.
([#37](https://github.com/kennss/SiliconScope/issues/37), asked for by @vade)

Every rate is shown with **when it was measured**, and dims once it stops
describing the present. These are counts of work a runtime already finished, not
a live gauge, and a rate presented bare reads as "right now".

**🔤 Card titles are proportional.** In SF Mono, `G` is a `C` with a short bar at
mid-right, and at 9.5 pt that was enough to make the **CPU** and **GPU** cards
hard to tell apart at a glance. Monospace is there to hold columns still and a
title sits in no column, so it was costing letter shapes for nothing. Every
reading, column and row label stays monospaced.
([#36](https://github.com/kennss/SiliconScope/issues/36), reported by @Borda)

### Also — three ways the machine list could strand you

- **Unpairing a machine left no way back.** The detail view checked its cached
  readings before the pairing state, so a machine that had stopped
  authenticating kept rendering the snapshot it happened to hold while the Pair
  button sat in an unreachable branch. This also covers the case that is not a
  user action: an agent reinstalled with a fresh token starts answering 401.
- **A discovered machine can now be removed.** mDNS finds it again a second
  later, so removal records the choice rather than deleting an address — and the
  sidebar offers it back, because a live machine that vanishes with no way to
  restore it is worse than one row too many.
- **The window could freeze while reading a pairing token.** Discovery runs on
  the main actor and read the Keychain once per machine on every discovery
  change; a slow securityd, or an access prompt, stopped the whole app until it
  answered. Tokens are now read once per launch.


## v4.1.2 — 2026-08-10

**Readings that were quietly wrong, and a diagnostic nobody could actually run.** Four of the five
fixes here came from outside — @YuriNachos read the samplers and found values that were off without
ever looking obviously broken.

**⚡ Power no longer goes to 0.0 W because one channel group moved.** A macOS 27 beta reported every
wattage as exactly 0.0 while temperature, bandwidth and GPU usage kept working. The cause was
structural rather than beta-specific: the power sampler opened with a hard requirement on IOReport's
`Energy Model` group, so if that group was absent or renamed, the sampler failed to construct and
there was nothing to read. The base-M1 fallback that exists for precisely this case sat *after* that
check, and was therefore unreachable. Each source is now consulted independently, and group and
channel names tolerate the die/chip-id prefix Apple has already used elsewhere (`DIE0 GPU0`).
([#35](https://github.com/kennss/SiliconScope/issues/35))

**🧰 `sscope-cli` now ships inside the app bundle.** The diagnostics — `--power-debug`,
`--cpu-debug`, `--bandwidth` — previously required checking out the repo and building it, so anyone
reporting a problem from a machine we do not own was asked for output they had no way to produce.
It is now at `/Applications/SiliconScope.app/Contents/MacOS/sscope-cli`, signed and notarized with
the app. `--power-debug` also leads with a short summary naming which power groups exist and under
what spelling — 51 lines instead of nine thousand, because a dump nobody can paste into an issue is
a diagnostic that does not exist.

**📊 Memory bandwidth no longer swings hugely negative on an idle lane.** IOReport fills a channel
it has no reading for with `INT64_MIN`; summed as a real value, one dead lane took the whole bus
total to roughly -9.2×10¹⁸ bytes.
([#42](https://github.com/kennss/SiliconScope/pull/42) by @YuriNachos)

### Also

- **Fan speeds and SMC power rails keep their fractional part.** The `fpe2` decoder shifted the low
  two bits away, flooring every value it read — invisible on a 3400 rpm fan, material on a rail
  reading single-digit watts. ([#41](https://github.com/kennss/SiliconScope/pull/41) by @YuriNachos)
- **A user named `jan`, or a folder named `vllm`, is no longer an AI runtime.** Path matching used
  bare substrings, so `/Users/jan/...` classified every process under that home directory as the Jan
  runtime. ([#38](https://github.com/kennss/SiliconScope/pull/38) by @YuriNachos)
- **Sparse and network volumes no longer show a negative used fraction** when they report more free
  space than total. ([#39](https://github.com/kennss/SiliconScope/pull/39) by @YuriNachos)
- The channel-name rule that both the power and bandwidth samplers need now lives in one place, so
  the two cannot disagree about what a channel is called.

## v4.1.1 — 2026-07-29

**Two verdicts the app was stating without the evidence behind them.** Both fixes come from the
same correction: a monitor may not assert a state it cannot show you the measurement for.

**🖥 Apple M5 Max is described correctly.** That chip has **no Efficiency cores** — its perf levels
are **Super** (6) and **Performance** (12) — and SiliconScope got it wrong four ways at once: a
"6E+12P" header, "E-cores @ 0 MHz", a usage split taken from the wrong cores, and no CPU power at
all. The topology no longer guesses which level is which from its *name*; the header now reads
**"6 Super + 12 Performance"**, both clusters report their real DVFS ceilings (4608 / 4380 MHz),
and the watts land on the right rows. Every other Mac is unchanged.

The usage split in particular is now **read rather than assumed**: macOS publishes core counts per
perf level but no ordering, so which CPU belongs to which cluster comes from the device tree. On
M5 Max the top tier turns out to be the *last* six cores — the old "first N are the small ones"
assumption was wrong in direction, not merely in label.
([#30](https://github.com/kennss/SiliconScope/issues/30) — measured on real hardware by @ben0112,
each experiment run three times)

**🌡 A machine cooling down is no longer reported as throttled.** After a heavy run ended, both the
CPU and GPU cards outlined red while nothing was running: macOS still reported thermal pressure
because the fans were still spinning, and every clock had dropped — for the opposite reason, that
nothing was asking for performance. Throttling now requires the die to be **hot right now**, and
the GPU to be drawing power: 0.4 W on the minimum clock is an idle GPU, not a held-back one.

### Also

- `sscope-cli --cpu-debug` dumps the perf levels, the device-tree cluster map and every DVFS table
  present — one command to diagnose a chip nobody here owns, instead of a round trip.
- The 80 °C / 95 °C thresholds now live in one place, shared by the throttle detector and the
  temperature colours, so the app cannot disagree with itself about what "hot" means.

## v4.1.0 — 2026-07-27

**Everything you can read is now something you can arrange.** 4.0 grew SiliconScope past one Mac;
4.1 turns the parts you look at every day — the menu bar and the dashboard — from fixed output into
a panel you configure, and rebuilds the visual language underneath so density stops competing with
legibility. ([#19](https://github.com/kennss/SiliconScope/issues/19),
[#27](https://github.com/kennss/SiliconScope/issues/27))

**🔧 Menu-bar items are configurable — and a metric can appear more than once.** Settings → **Menu
bar items** is now a list you add to, duplicate and remove from. Each item chooses its **style**
(bars · history graph · two lines · single value · icon) and **which readings** it draws, so CPU can
sit in the bar twice: once as bars, once as a graph. Add offers only metrics you don't have yet;
a second copy comes from **Duplicate**, which starts from that item's configuration. Reorder by
⌘-dragging in the menu bar, the way macOS already does it.

**📈 Menu-bar graphs, and they compose.** The history graph draws as a **line + area** — the same
chart form the dashboard uses — and takes several readings at once, so **↓ and ↑ share one item**
instead of needing two. Rate metrics (network, disk) and temperature can be graphed at all now: a
series with no ceiling is scaled against the window's own maximum, the same way the dashboard
scales it.

**🔍 App zoom and layout density.** ⌘+ / ⌘− / ⌘0, or **Settings → Display**, scale text and layout
together across every surface — dashboard, dropdowns, Settings. **Density** adjusts spacing only,
for when you want tighter rows at the same text size. SiliconScope deliberately does not follow
macOS "Larger Text": this layout needs a range the app can guarantee.

**🎨 A dashboard you can read at a glance.** Card titles no longer share a grey with their own
footnotes; a row's *reading* now leads and its label recedes; each card with a single primary
number promotes it. Colour became a system: **one hue per subsystem** (CPU blue, GPU green, ANE
violet, Media orange, memory mauve), **compositions drawn as one hue in steps** rather than four
unrelated colours, and — the change you feel most — **"everything is fine" is neutral instead of
green.** A monitor is mostly fine, so painting that green filled the screen with colour that said
nothing; amber and red are now the only colours that ask for attention.

**🌡 The Sensors card graphs every group.** One line per sensor group (CPU / GPU / Memory / …), each
with a matching swatch on its row, sharing one axis — so "the GPU runs hotter than the CPU" is
visible as the gap between lines. It fills space the card used to leave empty.

**🧠 Spectalo and SpectaLing are recognised as AI runtimes.** On-device apps that run Core ML on the
Neural Engine are exactly the workload SiliconScope was built to watch, so they now appear in the
**AI Runtime** card with the ANE's own colour.

### Fixed

- **Menu-bar glyphs were clipped above 100 % zoom.** Every glyph reserved a hardcoded width for its
  stacked label while drawing it at the real one — and that label scales. "MEM" measures 7.0 pt at
  100 % (exactly the reserve), 8 pt at 125 % and 10 pt at 150 %, so the value column was cut off at
  every zoom step above 100 %. Widths are now measured.
- **The AI Workload card said "Idle" while the CPU worked.** It needed over 50 % on the performance
  cores to say otherwise, so E-cores at 64 % — with the top process burning 199 % printed on the
  same row — still read as idle.
- **The GPU row flipped between active and idle every second.** A single threshold on a live sample
  oscillates whenever the value sits near it. Engine states now need a sustained change to flip, and
  a wider gap to fall back than to trigger.
- **Every engine row shows its reading, idle included.** "GPU idle" beside a GPU card reading 12 %
  looked like a contradiction; with `12 % · 0.1 W` on the row it is obviously a GPU on its minimum
  clock. A state is never asserted without the measurement behind it.
- **Temperatures turned amber at 55 °C** — a completely normal figure for an Apple-Silicon die,
  which idles in the 40s and works into the 70s. The colour now changes at 80 °C and 95 °C.
- **The memory bar disagreed with itself.** The same composition was blue/teal/violet on the
  dashboard and blue/**red**/violet in the menu-bar dropdown, where red means "critical" everywhere
  else in the app. Both now draw the same ramp.
- **Long labels wrapped or truncated in narrow columns** — "Compressed" onto a second line, the
  disk total to an ellipsis. Row text now shrinks slightly instead, and the number keeps its size.

### Agents

- Mac and Linux agents are now **1.0.1**. Removing one is supported and documented:
  `install-agent.sh --uninstall` (or `install-agent-mac.sh --uninstall`) stops the service and
  removes its binary, token, certificate and keychain.
  ([#34](https://github.com/kennss/SiliconScope/issues/34))

## v4.0.4 — 2026-07-24

- **The Mac agent no longer prompts for a keychain password.** The agent imports its TLS certificate
  into a private file keychain that kept macOS's default lock-on-sleep / 5-minute-idle policy, so once
  the Mac slept the keychain locked and every TLS handshake then popped a "keychain password" dialog,
  over and over. Auto-lock is now turned off for that keychain, so it never locks and never prompts.
  ([#34](https://github.com/kennss/SiliconScope/issues/34) — thanks to @iphoneio)
- **Removing the agent is now supported:** `install-agent-mac.sh --uninstall` stops the LaunchAgent
  and removes its binary, token, certificate and keychain. Also, the app's "Share this Mac" mode and
  the headless CLI agent no longer share a config directory, so running both on one Mac can't collide.

## v4.0.3 — 2026-07-24

- **A machine with no GPU now actually appears.** 4.0.2 fixed the decode, but the UI still required
  a GPU: the overview tile was gated on one, so a Raspberry Pi (or CPU-only server, or VM) connected
  and reported yet sat on "Connecting…" indefinitely. Tiles now draw CPU/RAM — which every machine
  has — and add the GPU/VRAM row only when there is a GPU; the Linux detail view drops the GPU chart
  and identity columns instead of showing an empty card.
  ([#33](https://github.com/kennss/SiliconScope/issues/33))

## v4.0.2 — 2026-07-24

- **A remote machine with no GPU now works.** The Linux agent returned a nil GPU list when
  `nvidia-smi` wasn't present, which Go marshals as `null` — so any GPU-less box (Raspberry Pi,
  CPU-only server, VM) was rejected by the viewer with
  `DecodingError.valueNotFound … Path: gpus` and never appeared. The agent now always sends an
  array, and the viewer treats a null or absent array as empty for every field in the schema, so
  machines still running the older agent recover without reinstalling it.
  ([#33](https://github.com/kennss/SiliconScope/issues/33) — thanks to @readingsnail for the
  Raspberry Pi report)

## v4.0.1 — 2026-07-23

- **The Fleet menu-bar icon is gone.** 4.0.0 added it as an always-on item with no way to turn it
  off, while every other menu-bar item (CPU, GPU, Memory, Network, SSD, Sensors, Battery) is opt-in
  and off by default. Menu-bar space is scarce and one app shouldn't take a second slot uninvited.
  The fleet is still one click away in the window's **Devices** sidebar — which is where the icon's
  menu led anyway. ([#31](https://github.com/kennss/SiliconScope/issues/31))

## v4.0.0 — 2026-07-23

**SiliconScope stops being a monitor for *this* Mac.** The 4.x line watches a whole fleet — a
headless Mac mini, a Linux GPU box under the desk, a rented cloud instance — from one window, with
the same depth it always had locally. Nothing about single-Mac use changes; the sidebar simply
starts empty.

**🛰 Fleet monitoring — your other machines, in the same dashboard.** Install a small agent on a
remote box and it appears in a new **Devices** sidebar next to **This Mac**. A remote **Mac** renders
in the *exact* dashboard the local one uses — E/P cores, GPU, **Neural Engine**, Media, memory
bandwidth, power, fans. As far as we know this is the only tool that shows a **remote Mac's ANE**.
A **Linux/NVIDIA** box gets a GPU-centric view instead — utilization, VRAM, power against the card's
limit, temperature, the processes holding VRAM, and any Ollama models loaded — because pretending a
3090 has E-cores would be a lie.

**🗂 Fleet overview — which box is busy, in one screen.** A grid of tiles, This Mac always first,
each with paired trend graphs: **GPU + VRAM** and **CPU + RAM** on every machine, plus **ANE +
memory bandwidth** on Apple Silicon. The metric word in each caption is tinted to match its line, so
the graphs need no legend. Click a tile to drill in.

**🔒 Encrypted, paired, sudoless.** Agents serve over **TLS** with a **bearer token**, and the viewer
pins the agent's certificate on first connect (TOFU), so a re-keyed or spoofed agent is refused
rather than silently trusted. Machines on your LAN are found automatically over mDNS — no IP
configuration. The metrics themselves are read the same sudoless way as always.

**📋 One line to install, one paste to pair.**

```sh
curl -fsSL https://raw.githubusercontent.com/kennss/SiliconScope/main/scripts/install-agent.sh | sh
```

That URL is the same on every platform — it installs a systemd service on Linux and hands off to the
Mac installer on macOS. The Mac agent needs **no sudo** (a LaunchAgent runs in your own session), so
it finishes unattended over `ssh`. Each installer ends by printing a single `sscope://pair…` link
carrying the machine's name, address and token: paste it into **Add machine…** and the box is added
*and* paired in one step. On a Mac you actually sit at, **Settings → Share this Mac** is the whole
setup.

**🌍 Off-LAN machines — Tailscale, VPN, cloud.** mDNS only reaches the local subnet, so a lab GPU
server or cloud instance can be added by address; everything above it — TLS, token, cert pin — is
identical. Prefer reaching those over Tailscale or an SSH tunnel rather than exposing the port
publicly.

**Honest about the edges.** A remote Linux box reports GPU data only where `nvidia-smi` exists.
Per-sensor temperature lists aren't sent, so a remote Mac's Sensors card says so instead of inventing
values. Pairing is keyed by the machine's name, so renaming a machine means pairing it again. And a
headless Mac needs **Remote Login** enabled before you can install anything on it — that part is
Apple's.

## v3.2.1 — 2026-07-21

- **Memory bandwidth & Media Engine now report on M4 Max and M5 Max.** On recent Apple Silicon +
  macOS 26 the classic "AMC Stats" IOReport group became unsubscribable, so bandwidth and the Media
  Engine read 0 on these chips. SiliconScope now falls back to the PMP residency-histogram source and
  resolves its group name across chip generations ("PMP" → "PMP0" on M5 Max), restoring the Bandwidth
  / Media rows and the AI Workload bandwidth-bound verdict.
  ([#14](https://github.com/kennss/SiliconScope/issues/14),
  [#29](https://github.com/kennss/SiliconScope/pull/29),
  [#30](https://github.com/kennss/SiliconScope/issues/30) — thanks to the reporters for
  hardware-verified diagnoses on M4 Max and M5 Max)
  - The `AMCC` memory-controller aggregate is excluded from the per-requestor sum, so it no longer
    inflates "other" / total on the histogram path.
  - New `sscope-cli --bandwidth` diagnostic dumps the raw bandwidth-channel inventory, so a new
    chip/OS layout can be reported quickly.
- **Older recordings keep loading.** Fixed a regression where `.ssrec` files recorded before these
  bandwidth changes failed to decode and opened empty.
- **Honest AI Workload copy.** The docs and site described a numeric "% of ceiling" gauge that isn't
  rendered — the bandwidth-vs-ceiling read surfaces as the qualitative "Bandwidth-bound" verdict; the
  copy now matches.

## v3.2.0 — 2026-07-15

- **Much lighter — dramatically lower CPU and energy use.** SiliconScope had been using far more
  energy than a monitor should (Activity Monitor "Energy Impact" ~836 — comparable to a web
  browser). A deep profiling pass traced nearly all of it to a handful of samplers doing redundant
  work every second, the largest by far being the peripheral-battery reader walking the *entire*
  IORegistry on each scan. Rebuilt across the data layer: **~85% lower Energy Impact** and
  window-open CPU cut from ~24% to ~10%, with no loss of data or features.
  ([#28](https://github.com/kennss/SiliconScope/issues/28))
  - The dashboard now **fully stops rendering when its window is closed** — it had been redrawing at
    full rate to a hidden window.
  - Peripheral-battery, disk-capacity, GPU-memory and battery-health reads now refresh on their
    natural cadence and are reused between ticks; the process table and AI-runtime detection cache too.
  - Menu-bar glyphs are re-rasterized only when their pixels actually change.
  - Charts render through a lightweight Canvas instead of Swift Charts.
- **Tighter AI Workload card** — trimmed the per-engine row spacing.

## v3.1.5 — 2026-07-06

- **Fixed: the Processes list was missing most of your processes.** `ProcessSampler` divided the PID
  count returned by `proc_listallpids` by four, so the process table — and the "top process" the AI
  Workload card names — was built from only a fraction of what's actually running (verified: 277 of
  719 samplable processes). It now enumerates the full table, so the process list and top-CPU
  attribution are complete. Thanks **@Collinw24** ([#26](https://github.com/kennss/SiliconScope/pull/26)).
- **New runtime: oMLX.** SiliconScope now detects the native Apple Silicon **oMLX** inference server
  (with optional API-key auth) alongside Ollama, LM Studio, MLX, vLLM, exo, and the rest — so the AI
  Workload verdict and one-click benchmark cover it too. Also **@Collinw24** ([#26](https://github.com/kennss/SiliconScope/pull/26)).

## v3.1.4 — 2026-07-05

- **Fixed: the Memory & Bandwidth card could overlap the CPU card above it.** The chart work in 3.1.2
  put a fixed height back on that row, which re-introduced the overflow 3.1.1 had fixed — so on some
  macOS versions (reported on macOS 15.7) the dense memory column spilled over the card above it. That
  row now grows to fit its content again, so it can't overflow — on any macOS version. Thanks
  **@kyrarae** ([#25](https://github.com/kennss/SiliconScope/issues/25)).

## v3.1.3 — 2026-07-04

- **The chart gridlines are now actually visible.** The dotted grid added in 3.1.2 was too faint to
  make out; bumped its contrast so it does its job. ([#24](https://github.com/kennss/SiliconScope/issues/24))

## v3.1.2 — 2026-07-04

**Clearer charts + a per-engine accelerator breakdown.**

- **Timeline charts fill the card and get a dotted grid.** The CPU and GPU trend charts now use the
  card's full height (no more short chart floating above a gap) and sit on a faint dotted grid, so
  the level reads clearly even at 100%. Thanks **@Borda** ([#24](https://github.com/kennss/SiliconScope/issues/24)).
- **GPU / ANE / Media are now separate engine rows.** The AI Workload card's accelerator line used to
  collapse to a single state — so a Neural-Engine workload showed "ANE active" under a "GPU" label.
  Each engine now has its own honest row, so you see exactly where a workload lands: CoreML ASR →
  **ANE active** while the GPU stays idle, a local LLM → **GPU active**, video → **Media**.

## v3.1.1 — 2026-07-03

- **Fixed: the header could be overlapped by the cards below it.** On some macOS versions (reported
  on macOS 15.7) the title / chip / power-battery row was partly covered by the top cards. Dashboard
  rows now grow to fit their content instead of using a fixed height, so nothing overflows into the
  header — on any macOS version. Thanks **@blueinkgz** ([#23](https://github.com/kennss/SiliconScope/issues/23)).

## v3.1.0 — 2026-07-03

**A workload-state cockpit, CPU throttling, and one-click process kill.**

- **The AI Workload card is now a live state summary.** Instead of repeating the bandwidth /
  GPU numbers already shown in their own cards, the top-left card reads out *what the workload
  is and where it lands*: a headline verdict (**LLM (GPU/Metal)** / **ANE (CoreML)** / GPU active
  / Idle) over three colour-coded engine states — **CPU** (with its top process), **GPU / Media /
  ANE**, and **Memory** — plus the signature **Mem BW % of ceiling** gauge (how close token
  generation is to the memory-bandwidth wall). It describes the silicon; it never advises.
- **CPU thermal throttling.** The throttle story used to be GPU-only. Now the **CPU card turns its
  border red and shows a "P ceiling" line** (e.g. *1765 / 3228 MHz · −45% thermal*) when the
  performance cores are held below the chip's top clock by heat — symmetric to the GPU card.
- **Kill a process where you already see it.** A hover **Kill** on any Processes row, right-click
  **Kill / Force Kill** on the AI Workload card's top process (tap it to open the Inspector), and
  **Kill / Force Kill** buttons in the Inspector itself. Systems vocabulary (SIGTERM / SIGKILL),
  always user-initiated behind a confirm — never a suggestion. Idea sparked by **@zhangchen456**
  ([#22](https://github.com/kennss/SiliconScope/pull/22)).

## v3.0.4 — 2026-07-02

**Dashboard graphs + a new runtime.**

- **Memory usage over time.** The Memory & Bandwidth card now plots memory-used as a labelled
  sparkline stacked alongside the bandwidth trend (in the bandwidth column, like the Network & Disk
  card's two graphs) — so you can see how memory has evolved across the session, not just the
  current split. Thanks **@Thoralf-M** ([#20](https://github.com/kennss/SiliconScope/issues/20)).
- **exo is now a recognized AI runtime.** SiliconScope detects
  [exo](https://github.com/exo-explore/exo) and reads its loaded model over the OpenAI-compatible
  API on `127.0.0.1:52415` (opt-in, localhost only). Thanks **@nickalexej**
  ([#21](https://github.com/kennss/SiliconScope/issues/21)).
- **Quieter, clearer warnings.** Memory-pressure / GPU-throttle warnings no longer flicker on and
  off every second — they linger briefly then clear once, the affected card's border tints
  amber/red so you can see *which* metric tripped, and the whole banner is now toggleable in
  Settings. Thanks **@muescha** ([#18](https://github.com/kennss/SiliconScope/issues/18)).

## v3.0.3 — 2026-07-02

Full support for the **base M1** (MacBook Air M1 / Mac mini / iMac) — two fixes that only
affected the non-Pro/Max M1:

- **Sensor names now map correctly.** The Sensors panel showed raw HID labels
  (`eACC/pACC/SOC MTR Temp Sensor`) on base M1; they now read **E-Core / P-Core / GPU / ANE /
  SoC** like every other chip.
- **Per-component power now reads.** CPU (E/P), GPU, ANE, and DRAM power showed **0 W** on base
  M1 — those rails live in a different IOReport group there (`PMP`), which SiliconScope now reads.
  On-device **Whisper / Core ML** ANE draw now shows up on a MacBook Air.

## v3.0.2 — 2026-06-30

- **Run as a pure menu-bar utility (optional).** A new **Show Dock icon** setting (default on):
  turn it off and the Dock icon disappears — SiliconScope lives entirely in the menu bar, and the
  dashboard still opens from any menu-bar item's dropdown. Idea from **@zhangchen456**
  ([#17](https://github.com/kennss/SiliconScope/pull/17)).

## v3.0.1 — 2026-06-30

**Stability & UI polish.**

- **Closing the window no longer quits the app.** SiliconScope is a menu-bar-resident monitor, so
  closing the dashboard now just hides it — the app stays live in the menu bar, and "Open
  Dashboard" (or a Dock-icon click) brings it right back.
- **Warning hints no longer shove the layout around.** Memory-pressure and GPU-throttle alerts used
  to be inserted inline at the top, pushing every card down (and back up) as the condition came and
  went. They now float as a dismissible overlay (✕ to close) while the condition holds, so the
  cards stay put. Thanks **@muescha** ([#16](https://github.com/kennss/SiliconScope/issues/16)).
- **Lighter when it's not on screen.** The live charts now pause rendering while the window is
  minimized or fully covered (the data sampling itself was already negligible).
- **AI Workload reads better under throttling.** When the GPU is thermal-throttled the card now
  shows the clock value — e.g. *580 MHz (−55% vs peak)* — in red next to the verdict, instead of a
  prose blurb that got truncated in the half-width card.

## v3.0.0 — 2026-06-26

**A new way to observe your Mac: rewind time, and zoom into one process.** The 3.x line adds
two big capabilities on top of the live dashboard.

**🔴 Record & Replay — a DVR for your Mac.** Hit **Record** in the bottom bar to capture *every*
metric (1 Hz, all engines/temps/power/bandwidth/processes) to a `.ssrec` file; press **Stop** and
the dashboard drops straight into **replay** — play / pause / step / scrub / 0.5–4× speed, with the
*entire dashboard* (sparklines, AI-workload verdict, peaks, temps) re-rendered exactly as it looked
at each moment. **Save** writes both the lossless `.ssrec` (re-openable) and a flattened `.csv` (for
Excel/Python), timestamped, to `~/SiliconScope`. As far as we know, the first Mac monitor with a
true record/replay. (Reopen any `.ssrec` later via the Replay menu or by dropping it on the window.)

**🔬 Process Inspector — per-process detail no other Mac GUI shows.** Click a process to open a live
Inspector: **CPU** (with P-core/E-core split), **Compute** (IPC, instructions/s, cycles/s),
**Energy** (actual watts + wakeups), **Memory** footprint, **Disk** I/O — and, uniquely,
**Neural-Engine memory** (whether and how much a process is using the ANE). All sudoless, via
`proc_pid_rusage`. Honest about limits: GPU / ANE-power / Media / bandwidth can't be attributed to a
single process on macOS, so they're shown clearly labeled "system-wide."

**⚡ Snappier + finer.** The four IOReport/CPU samplers now run in parallel (≈0.8 s → ~0.2 s per
tick), and the recording cadence follows your refresh-interval setting.

## v2.4.1 — 2026-06-24

**MacBook Neo (A18 Pro) now reports power and memory bandwidth.** On the A18, the usual IOReport
power/bandwidth channels read zero (the Energy Model only populates GPU, and there's no
per-requestor bandwidth), so SiliconScope now reads the A18's real sources instead:

- **System power** from SMC `PSTR`, and **CPU package power** from SMC `PZC0` (verified jumping
  from ~0.8 W idle to ~6.2 W under load).
- **Total memory bandwidth** by summing the IOReport `PMP` → `DRAM BW` lanes.

That makes SiliconScope the first Mac monitor to surface power and bandwidth on the MacBook Neo —
which, together with GPU usage, drives the AI-workload (bandwidth- vs compute-bound) read on the
Neo too. Per-component ANE/Media and the CPU E/P split aren't exposed by the A18 and remain
unavailable. Huge thanks to **@Dreaminko** ([#12](https://github.com/kennss/SiliconScope/issues/12)),
who ran the diagnostic dumps that mapped all of this.

## v2.4.0 — 2026-06-24

**Hide the combined menu-bar icon + reach Settings from anywhere.** On notch-limited menu bars,
you can now turn off the combined "SS" icon (Settings → Menu bar items → **Combined (SS)**) to free
a slot and keep just the per-metric items you want. Since the SS dropdown used to hold the only
Settings link, **every per-metric dropdown now has a Settings + Dashboard footer**, so nothing is
stranded when SS is hidden. (Thanks to community feedback.)

**Recognizes the A18 Pro (MacBook Neo).** SiliconScope now identifies the A18 Pro instead of
showing an unknown chip; CPU topology, frequencies, temperatures (HID), and memory work, and it
degrades gracefully where the A18's IOReport power/bandwidth channels differ from the M-series.
Full power/bandwidth mapping is in progress (#12).

## v2.3.0 — 2026-06-22

**Connected-peripheral battery in the Battery dropdown.** Open the Battery menu-bar item and a new
**Peripherals** section (right under the main battery) shows the battery of connected accessories —
Apple Magic Mouse / Trackpad / Keyboard (via IORegistry) and AirPods with a Left / Right / Case
breakdown (via system_profiler). Only devices that report a real value are listed (no blank rows),
low (≤20%) shown in red, all sudoless and sampled on a light cadence. (Bluetooth Logitech devices
like the MX Master expose battery only over a proprietary GATT path macOS doesn't surface, so
they're omitted rather than shown empty.)

Sensors: **M4 Pro/Max GPU 1/2** — adds the `Tg1U` / `Tg1k` keys those dies use, confirmed from an
M4 Max sensor dump (#6). Also a new contributor diagnostic, `sscope-cli --sensors-all`, which lists
every present SMC temperature key (flagging ones not yet in the curated table) to help map sensors
on chips SiliconScope doesn't fully cover yet.

## v2.2.3 — 2026-06-22

Sensors: **a fuller temperature panel on partially-mapped chips (e.g. M4 Max).** When a die
exposes only a subset of its generation's curated SMC keys — M4 Max, for instance, reads back no
Memory key — SiliconScope now fills the intended-but-absent category from the HID sensor set
instead of leaving it blank. Per-core readings the chip genuinely doesn't expose are never
fabricated, and fully-mapped chips (M1–M3) are untouched, with no extra cost. Follows up the M4
Max report (#6).

Also adds a contributor diagnostic, `sscope-cli --power-debug`, which dumps every IOReport power
channel across all groups so non-M1 users can report where a rail lives on their chip (e.g.
whether ANE power sits in `Energy Model` or `PMP` on M2). Follows up #11.

## v2.2.2 — 2026-06-21

Fix: **CPU core frequencies read as ~1–5 MHz on M4** (both E and P clusters). M4 changed the
`voltage-states` DVFS tables from Hz (M1–M3) to KHz, so the old Hz→MHz conversion collapsed them
to near-zero. Frequencies now rescale automatically when the Hz reading is implausibly low —
chip-agnostic, so it also covers any future unit change. M1–M3 are unaffected, and the GPU clock
(still reported in Hz on M4) was already correct. Thanks to [@Borda](https://github.com/Borda)
for the detailed M4 Max report (#6).

## v2.2.1 — 2026-06-21

Menu-bar polish — thanks to first-time contributor [@davidarny](https://github.com/davidarny)
for three of these fixes.

- **Unified popover buttons** — the combined and per-metric popovers now share one button style
  (rounded panel, hairline border, monospaced label, uniform height), with Open Dashboard as the
  single accent action. (#7)
- **Settings opens focused** — opening Settings from the popover now brings the app forward
  instead of leaving the window behind and greyed-out until a Cmd+Tab. (#8)
- **App icon sized to Apple's grid** — the Dock icon was full-bleed and read oversized next to
  stock apps; it's now inset (~100px margin) to match its neighbors. (#9)
- **Menu-bar dropdowns are mutually exclusive** — opening one SiliconScope dropdown now dismisses
  the others (the per-metric popovers and the combined SS popover) instead of stacking up, like
  every other menu-bar item.
- Dev: `scripts/build-app.sh` now embeds Sparkle.framework so the locally-built bundle launches.

## v2.2.0 — 2026-06-21

**GPU memory + an AI-cockpit cleanup.**

- **GPU unified-memory footprint** — the GPU / Media / Neural card and dropdown now show how
  much memory the GPU is actively using ("X.X GB in use"), read sudolessly from IOAccelerator.
  Apple Silicon shares one memory pool with no hard CPU/GPU split, but this surfaces the GPU's
  own footprint — something Activity Monitor and the TUI monitors don't show. It renders as a
  meter bar in its own sky-cyan color alongside GPU / ANE / Media, and as a fourth line in the
  overlaid 60-second history graph.
- **AI cockpit, side by side** — the AI Workload and AI Runtime cards now share one row
  (matching the rest of the 2-column grid) instead of being stacked, tightening the dashboard.
- **Denser, calmer layout** — every menu-bar dropdown and the dashboard cards were tightened
  to iStat-level row spacing.
- **Card graphs realigned** — each card's history graph is now pinned to the card's bottom
  edge, so graphs line up across a row regardless of how many bars sit above them and never
  spill past the card (fixes a graph-overflow bug). The dense Memory column dropped its cramped
  sparkline; Bandwidth keeps its graph.

## v2.1.3 — 2026-06-21

Discoverability: a **Menu bar items** section in Settings lets you toggle CPU / GPU / Memory /
Network / SSD / Sensors / Battery as individual menu-bar items — the same controls as the ⬚
pin on each dashboard card, now easy to find (the per-card pin stayed too subtle to discover).

## v2.1.2 — 2026-06-21

Added the **M5 generation** to the memory-bandwidth ceiling table — M5 153 / M5 Pro 307 /
M5 Max 614 GB/s — so M5 Macs show an accurate "% of ceiling" gauge instead of falling back to
the observed peak. (M5 Max's binned 32-core-GPU variant shares the same CPU config, so it uses
the full 614 with the observed-peak fallback covering the gap.) M1–M4 values verified unchanged.

## v2.1.1 — 2026-06-21

Fix: per-metric menu-bar glyphs picked their ink from the app's light/dark **mode** instead
of the menu bar's actual background — so the text was invisible on a dark menu bar while the
app was in Light Mode (a dark wallpaper, or a fullscreen app). Ink now follows each status
item's own appearance, so it matches the system clock/battery in every case. Thanks to the
community bug report. 🙏

## v2.1.0 — 2026-06-20

Memory deep-dive (iStat/Activity-Monitor parity) + project hardening. First release delivered
over the air via the v2.0 auto-updater.

- **Memory PRESSURE** — the MEM card and dropdown now show memory pressure as a percentage
  (`(wired + compressed) / total`, the figure Activity Monitor / iStat display) with a colored
  bar driven by the *kernel* pressure level (green/yellow/red — stays honest when the % is low
  but the kernel reports critical), plus the **App Memory** / **Cached Files** breakdown.
- **Memory PAGES** — the MEM dropdown adds live VM page rates (Page-ins, Page-outs, Swap-ins,
  Swap-outs per second); Swap-outs turn red when nonzero (eviction under real pressure).
- **Tested sampling math** — extracted the pure logic from hardware-coupled samplers and added
  deterministic tests (13 → 47): the bottleneck classifier + per-chip bandwidth table, memory
  fractions/budget, sensor classification, the bandwidth requestor map, and battery health.
- **Contributing** — `sscope-cli --sensors` dumps the curated SMC keys (read/absent) + raw HID
  set for verifying per-chip temperature tables, with a CONTRIBUTING.md guide. **M2–M5 owners
  welcome.**
- **Security** — added SECURITY.md (read-only / sudoless / no-egress posture) + private
  vulnerability reporting.

## v2.0.0 — 2026-06-20

SiliconScope grows from an AI/SoC dashboard into a **full menu-bar system monitor** — a
daily driver that can stand in for iStat Menus, still 100% sudoless.

### Menu bar — every metric, its own item
- **Per-metric menu-bar items**: pin **CPU / GPU / Memory / Network / SSD / Sensors / Battery**
  each to its own menu-bar glyph + rich dropdown (alongside the combined "SS" cockpit glyph).
  Toggled from each dashboard card; implemented with AppKit `NSStatusItem` + `NSPopover`.
- **iStat-style glyphs**: fixed-width readouts that don't jiggle the menu bar; CPU shows E/P
  bars, GPU shows GPU/Media/ANE bars; decimal (Finder) units so disk matches iStat.
- **iStat-style dropdowns**: per-volume Disks (+ network disks), interfaces with IPv4, a
  Memory stacked bar with swap + top-by-memory, and per-engine 60s trends.

### Per-unit temperatures (curated)
- Reads **real per-unit sensors** — **E-Core / P-Core / GPU / Memory** — via curated
  per-generation SMC FourCC key tables (**M1–M5**, adapted from Stats, MIT), read directly.
  Falls back to the HID sensor set (`IOHIDEventSystem`) on chips without a table, then an SMC
  scan on Intel. (Curated tables validated on M1 Max; other generations are best-effort + HID.)

### Battery
- **Health %, cycle count, condition** read from AppleSmartBattery (IORegistry), plus a
  dropdown with the SoC power breakdown and the energy-hungry apps.
- **Stateful upright battery glyph**: a bolt while charging, a plug while on AC but not
  charging, red fill at/under 20% on battery.

### Dashboard
- CPU and GPU cards now show **overlaid multi-series trends** (E+P, and GPU/Media/ANE) with
  colors shared across glyph, dropdown, and dashboard. The redundant DRAM-power line is gone.

### Auto-update
- Built-in **Sparkle** updater (EdDSA-signed, GitHub-Releases appcast). "Check for Updates…"
  in the app menu, the menu-bar dropdown, and Settings (with an automatic-check toggle).
  This is the last DMG you download by hand.

## v1.8.0 — 2026-06-19

iStat-style per-metric menu-bar items — promote any card to its own menu-bar readout.

- **Per-metric menu-bar items** — each dashboard card (CPU / GPU / MEM / NET / SSD) has a
  small pin toggle that promotes that metric to its own item in the menu bar, with a live
  glyph and a rich dropdown. The combined "SS" glyph stays on by default; the rest are opt-in.
  (Implemented with AppKit `NSStatusItem` + `NSPopover`: SwiftUI's `MenuBarExtra` can't toggle
  scenes dynamically, and `isInserted:` triggers a main-menu update loop.)
- **Glyphs** — CPU shows thick E/P bars (amber/blue); GPU shows GPU/Media/ANE bars
  (green/orange/purple); MEM/NET/SSD show a stacked label + two-line readout. Each is drawn to
  a bitmap and adapts to the menu-bar appearance (light/dark).
- **Fixed width** — the two-line glyphs reserve a worst-case value column and right-align the
  number, so the menu bar no longer jiggles as values change width.
- **iStat-style dropdowns** — CPU (E/P cores, temp, load avg, uptime, top processes); GPU/Media/ANE
  meters + 60s history; MEM (Wired/Active/Compressed/Free stacked bar, swap, top by memory);
  SSD (per-volume usage, network disks, R/W activity); NET (interfaces with IPv4, ↓/↑ + peak).
- **Honest, local-only** — readouts use the decimal (Finder) convention so disk values match
  iStat (576 GB, not 536 GiB). No public-IP lookup and no per-process network (both would need
  an outbound call / privilege — against the "nothing leaves your Mac" stance).
- **Fix — per-process CPU%.** `proc_taskinfo` CPU times are mach ticks, not nanoseconds; they
  were used raw, so every process read ~42× too low on Apple Silicon. Now converted via
  `mach_timebase_info`, matching Activity Monitor / iStat.

## v1.7.0 — 2026-06-19

Daily-driver basics.

- **Launch at login** — opt-in in Settings (SMAppService; no helper bundle, no login-item plist).
- **Alert notifications** — opt-in macOS notifications when the GPU thermal-throttles, memory
  pressure goes critical, or the machine starts swapping. Edge-triggered (once per event) with
  a 5-minute per-condition cooldown so a flapping signal can't spam.

## v1.6.0 — 2026-06-19

Rapid-MLX support + a runtime-detection fix.

- **Rapid-MLX runtime** — detected like any other engine (🐇), with its loaded model read
  from the OpenAI-compatible API (`:8000`) and the **"Measure tok/s"** benchmark working out
  of the box. Validated: Qwen3.5-4B (MLX) ≈ 80 tok/s on an M1 Max.
- **Fix — versioned Python interpreters.** The argv gate only matched `python` / `python3`,
  so conda / Homebrew `python3.12` had its argv skipped — meaning MLX (`mlx_lm`) *and*
  Rapid-MLX servers running under a versioned interpreter went undetected. Now prefix-matched.
- Efficiency is shown in **tok/Wh** (tokens per watt-hour — the familiar battery unit),
  the first release to carry the unit change made after v1.5.0.

## v1.5.0 — 2026-06-18

On-demand benchmarking — measure how fast a model actually runs on *your* Mac.

- **Measure tok/s** — a button in the AI Runtime card runs one short fixed generation and
  reports the exact decode rate (Ollama `eval_count`/`eval_duration`; an OpenAI-compatible
  wall-clock for LM Studio / llama.cpp). Also available as `sscope-cli --bench`.
- **tokens-per-watt** — mean SoC package power over the run (GPU-active samples only) →
  tok/J, Apple Silicon's signature efficiency metric, shown beside tok/s.
- **Per-model record** — each result is stored per model + runtime and shown for the loaded
  model, persisted across launches.
- **Light menu-bar fix** — the menu-bar glyph's "SS" label and bar tracks now adapt to the
  menu-bar appearance (they were invisible on a light menu bar).

Why on-demand: current Ollama ships its embedded llama-server without `--metrics` (so
`/metrics` returns 501) and `/slots` carries no decoded-token count — there is no passive
live tok/s to read, so it is measured directly instead.

## v1.4.0 — 2026-06-16

Menu-bar cockpit + chip-agnostic accuracy.

- **Live 6-bar menu-bar glyph** — CPU / GPU / ANE / Media / memory-usage / memory-bandwidth
  as colored mini bars with a stacked "SS" label, drawn as a bitmap for reliable rendering.
  The whole glyph blinks red on an alert (swap, memory-pressure critical, or GPU throttle).
- **Revamped dropdown** — six color-matched trend graphs mirroring the glyph, each on a
  fixed Y axis matched to its bar (no auto-scale exaggeration); memory usage is now a line
  graph; top processes; and an **Open Dashboard** button that brings the main window
  forward from the background. Tighter, denser layout.
- **Honest AI attribution** — the runtime line distinguishes a loaded runtime from an idle
  daemon (`Ollama (idle)`) and an unmanaged in-app / MLX-Swift workload
  (`in-app / unmanaged`); the dashboard no longer credits an idle daemon for GPU work done
  by another app.
- **Chip-agnostic bottleneck verdict** — *bandwidth-bound* is now judged against the
  machine's **own** observed achievable bandwidth peak (self-calibrating across M1…M5+),
  not a fixed fraction of the theoretical spec. Observed peaks (bandwidth / media / ANE)
  decay slowly toward a floor so a one-off spike no longer pins the normalization. The
  theoretical "% of ceiling" gauge stays for display.
- **Compact dashboard** — smaller card padding / heights / spacing and a narrower default
  window.

## v1.3.0 — 2026-06-15

Local-AI monitoring — a dedicated cockpit for people running LLMs on Apple Silicon.

- **AI runtime detection** — recognizes Ollama, llama.cpp, LM Studio, MLX, Jan, GPT4All,
  and vLLM by process (bundle-first matching, sudoless) and surfaces the active runtime
  with its RAM / CPU.
- **Model memory budget** — "largest model that fits now" + "if you unload <model>" (per
  quant), with a rate-based swap/compression risk signal that warns *before* tokens/sec
  collapse (not the static used%).
- **Runtime API (opt-in, off by default)** — reads the loaded model, the authoritative
  GPU/CPU offload split (Ollama `size_vram/size`), and tokens/sec (llama.cpp `/metrics`)
  from `127.0.0.1`. Nothing leaves your Mac. Settings → "Connect to local AI runtimes".
- **AI Workload classifier** retuned against real M1 Max LLM runs (bandwidth-bound at the
  ~50%-of-theoretical regime real decode actually hits) and stabilized with a rolling
  average so the verdict no longer flickers.
- Menu bar gains AI runtime + model-budget lines; `sscope-cli --ai` one-shot probe.

Design + validation: [`docs/ai-local-features-design.md`](docs/ai-local-features-design.md).
The classifier was calibrated against MoE, dense, and memory-pressured runs on an M1 Max.

## v1.2.0 — 2026-06-14

AI-workload monitoring — the next-version hero feature.

- **AI Workload view** — a bottleneck classifier with a single verdict:
  bandwidth-bound / compute-bound / thermal-throttled / memory-pressured (plus idle /
  GPU-active). Front-and-center hero card on the dashboard; mirrored as a `Workload:`
  line in the menu bar.
- **Per-chip memory-bandwidth ceiling table** + a "% of ceiling" gauge (M1–M4; Max bins
  split by P-core count; self-corrects to the observed peak for chips outside the table).
- **GPU throttle detector** — flags the GPU clock held below its slowly-decaying rolling
  peak while thermal pressure has risen (warning banner + menu-bar flame).
- **Compact GPU menu-bar mode** — single line: GPU% / GPU W / GPU GB/s / die °C.

Thanks to @durul for contributing this feature (#2).

## v1.1.0 — 2026-06-14

Renamed **WhisPlayInfo → SiliconScope**.

The project outgrew its origin as a companion utility; the name now reflects what
it is — a general Apple Silicon / SoC inspector. No functional changes to the
metrics in this release.

- App / product name: **SiliconScope** (was WhisPlayInfo)
- Bundle identifier: `ai.calidalab.SiliconScope` (was `ai.calidalab.WhisPlayInfo`)
- SwiftPM targets: `SiliconScope` (app), `SiliconScopeCore` (data library),
  `sscope-cli` (verification CLI)
- Repository: `github.com/kennss/SiliconScope` (the old URL redirects)

> Because the bundle identifier changed, this installs alongside any existing
> WhisPlayInfo rather than upgrading it in place — delete the old app if you have it.

## v1.0.2 — 2026-06-09

Crash fix: launch failure on macOS 27.

- Fixed an immediate crash on launch under macOS 26/27 (`EXC_BREAKPOINT` in
  `Bundle.module`). The SwiftPM resource bundle is a flat folder with no
  `Info.plist`; macOS 27's stricter bundle validation rejects it, so SwiftPM's
  generated `Bundle.module` accessor hit its `fatalError`.
- The app icon is now resolved via the main bundle (with a dev-run fallback),
  removing all dependence on `Bundle.module`. Thanks to @colaH16 (#1).

## v1.0.1 — 2026-06-09

Bug fix: memory-bandwidth Media Engine reporting.

- Fixed Media Engine bandwidth reading 0 while a media-engine app (e.g. video
  transcoding) was active — now classifies the real channels (VENC / VDEC /
  ISP / JPEG / STRM CODEC / ProRes), matching NeoAsitop.
- `MSR` is no longer miscounted as Media; it now falls into Other.
- Total bandwidth now uses the chip-wide `DCS` aggregate, with Other derived as
  total − CPU − GPU − Media, so the parts sum to the real total (previously
  double-counted, ~104 vs ~50 GB/s).

## v1.0.0 — 2026-06-09

First public release. A sudoless Apple Silicon system monitor with a native SwiftUI GUI.

- CPU E-core / P-core usage (tick-based, Activity-Monitor-accurate) + per-cluster frequency
- GPU utilization / power / frequency; ANE power; Media Engine bandwidth
- Memory: Wired / Active / Compressed / Free stacked bar + macOS memory-pressure alerts
- Memory bandwidth: CPU / GPU / Media / total
- Network ↑/↓ and Disk read/write + free capacity, with live graphs
- Temperatures grouped CPU / GPU / Memory / Battery (SMC, per-core folded), fans, thermal pressure
- Per-domain power (CPU/GPU/ANE/DRAM/SoC), battery %
- Processes: sort / filter / kill, in-card scroll
- Menu-bar mode + full dashboard; settings (refresh interval, °C/°F)
- App icon + bar-motif menu-bar glyph
