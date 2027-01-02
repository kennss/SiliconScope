# The Fleet protocol

How a viewer reads a machine. SiliconScope for the Mac, iPhone, iPad and Android all do exactly what is
written here, so your own dashboard or script can too. It describes agent 1.7.1 for Linux and Windows and
1.5.1 for the Mac. Older ones send less.

In one sentence: each machine answers `GET /metrics` over HTTPS with one JSON object, if you have its
token. It only reports. Nothing on the machine can be changed this way.

To set up an agent, see the [Fleet manual](fleet.md).

## What you can rely on

1. **Fields get added, in any release.** Ignore the ones you don't know. The same goes for text values:
   a new `kind` of runtime is not an error.
2. **A missing field means "not reported".** Don't show it as 0 or as "none". An empty list, `[]`, does
   mean none.
3. **A field keeps its name, type, unit and meaning.** If one ever has to change, the new form gets a
   new path next to `/metrics`, and the [changelog](../CHANGELOG.md) says so.

That is all that is promised. There is no SDK, and software built on this is its author's to support.
If an agent does something else than what is written here, please
[open an issue](https://github.com/kennss/SiliconScope/issues).

## Try it

Take the token out of the machine's [pairing link](#pairing), the part after `token=`:

```sh
curl -sk https://192.168.0.10:7799/metrics -H "Authorization: Bearer $TOKEN"
```

`-k` is there because the certificate is the agent's own. Real software should
[pin it](#the-certificate) instead.

Without a server, an agent prints the same object once: `sscope-agent` on Linux, `sscope-agent-mac --once`
on a Mac. A few fields are missing then, such as
`tailnetAddress` and the token rate.

## Requests

| Request | Answer |
|---|---|
| `GET /metrics` with the token | `200` and the JSON object below |
| `GET /metrics` without it, or with a wrong one | `401` |
| `GET /healthz` | `200` and `ok`, without a token. Only tells you an agent is there. |
| anything else | `404` |

- The port is **7799** unless the owner changed it.
- The token goes into the header `Authorization: Bearer <token>`.
- The answer is compressed when you send `Accept-Encoding: gzip`.
- Keep the connection open between requests. An agent closes it after 30 seconds without one.
- SiliconScope asks every 3 seconds. A Linux or Windows agent measures on each request, which takes a
  moment, so wait for one answer before you ask again.

## Finding machines

Agents announce themselves on the local network with mDNS (Bonjour) as `_sscope-agent._tcp`. Use the
instance name, the address and the port. The announcement may carry TXT records as well. Treat them as a
hint at most: a Mac sends none, and what they hold can change.

mDNS stays inside one subnet. Everything else needs an address, usually from a pairing link.

## Pairing

A machine is paired when you have its **token**: 32 random bytes, as 43 characters of URL-safe base64. It
doesn't expire. Whoever has it can read the machine's metrics, so store it like a password.

**When a phone is lost**, or a token got out some other way, give the machine a new one:
[Change a machine's token](fleet.md#managing-machines). Each machine has one token for all its viewers, so
the old one stops working everywhere at once (`401`), and every viewer you still use has to pair with that
machine again. Do it on each machine the lost phone was paired with.

Agents hand it over as a link, printed as text or shown as a QR code:

```
sscope://pair?name=gpu-box&host=192.168.0.10&port=7799&token=…&tailnet=100.101.102.103:7799
```

| Part | Meaning |
|---|---|
| `name` | The mDNS instance name. Use it to see that a machine you found and a link you were given are the same one. Absent: take `host`. |
| `host` | Address or host name. Always there. |
| `port` | Absent: 7799. |
| `token` | Always there. |
| `tailnet` | Its address on Tailscale, as `host:port`. Absent when it isn't on Tailscale. |

Values are percent-encoded: a Mac's name often has spaces in it. Ignore parts you don't know.

## The certificate

Every agent makes its own certificate on first start, so no authority can vouch for it. Do what SSH does:

1. On the first connection, take the SHA-256 of the certificate (its DER form) and store it.
2. From then on, accept only that certificate. If another one turns up, **stop before sending the token**
   and tell the user. Either the agent was installed again or something is in between.

Don't check the host name or the issuer. To see a machine's fingerprint yourself:

```sh
openssl s_client -connect 192.168.0.10:7799 </dev/null 2>/dev/null | openssl x509 -outform der | openssl dgst -sha256
```

## Away from home

A machine on Tailscale says so in `tailnetAddress`, and in `tailnet` in its pairing link. Remember it, and
use it when the local address doesn't answer.

Accept it only if it really is a Tailscale address: `100.64.0.0/10`, `fd7a:115c:a1e0::/48` or a name ending
in `.ts.net`. That way a machine can't send your token anywhere else.

## Reading the numbers

- Units are in the names: `Bytes`, `Percent` (0 to 100), `Celsius` or `C`, `Watts` or `W`, `MHz`, `GBs`
  (GB/s, where 1 GB is 1,000,000,000 bytes). `Fraction` is 0 to 1.
- **0 is a real reading**, with a few exceptions: the four values at the top of [gpu](#gpu), a Windows load
  average, and [power](#power) and [bandwidth](#bandwidth) in the cases described there.
- Compare `ts` only with an earlier `ts` of the same machine. Its clock may be wrong.

An answer from a Linux machine with a GPU, shortened:

```json
{
  "machineId": "b7e2…",
  "hostname": "gpu-box",
  "os": "Ubuntu 24.04.5 LTS",
  "kind": "linux",
  "agentVersion": "1.7.0",
  "ts": 1798903088168,
  "cpu": {
    "cores": 16,
    "usagePercent": 6.6,
    "loadAvg1": 0.12,
    "model": "Intel(R) Core(TM) i9-9900K CPU @ 3.60GHz"
  },
  "memory": {
    "totalBytes": 67327258624,
    "usedBytes": 5432504320,
    "availableBytes": 61894754304
  },
  "gpus": [
    {
      "index": 0,
      "uuid": "GPU-00000000-0000-0000-0000-000000000000",
      "name": "NVIDIA GeForce RTX 3090",
      "driver": "595.99.02",
      "vramTotalBytes": 25769803776,
      "vramUsedBytes": 6279921664,
      "utilizationPercent": 97,
      "temperatureC": 73,
      "powerDrawW": 387.2,
      "powerLimitW": 390,
      "processes": [
        {
          "pid": 2042,
          "name": "/home/me/ComfyUI/venv/bin/python",
          "vramBytes": 6012954214,
          "kind": "compute",
          "utilizationPercent": 96,
          "memUtilPercent": 41,
          "script": "main.py",
          "user": "me"
        }
      ],
      "throttleReasons": [
        "power cap"
      ]
    }
  ],
  "disks": [
    {
      "mount": "/",
      "totalBytes": 243885932544,
      "freeBytes": 124744261632,
      "fsType": "ext4"
    }
  ],
  "thermal": {
    "cpuCelsius": 36,
    "cpuMaxCelsius": 37,
    "sensors": [
      {
        "category": "CPU",
        "sensors": [
          { "rawName": "coretemp/temp1", "name": "Package id 0", "celsius": 36 }
        ]
      }
    ]
  },
  "containers": [],
  "tailnetAddress": "100.101.102.103:7799"
}
```

## What an answer gives away

More than numbers. Keep this in mind before you log answers or send them on:

- names: the machine's, its users' (GPU processes), its containers' and images', its models'
- paths: where GPU programs are, often inside a home directory, and where disks are mounted
- what is running: the busiest programs on a Mac, by name and never with their arguments
- `machineId`, which stays the same for that machine, and its Tailscale address

`machineId` is a hash made for SiliconScope, so it can't be matched with an id another program uses. Older
agents sent the system's own identifier instead, which is best kept private: Linux and Windows before
1.7.1, the Mac agent before 1.5.1, and the Mac app, when it shares its own Mac, before 1.0.2.

## Fields

The same list for software: [fleet-protocol.schema.json](fleet-protocol.schema.json) (JSON Schema).

A `?` after the type means the field can be absent. `[]` means a list. "Sent by" names the agents that
send it today; "all" is Mac, Linux and Windows.

<!-- fields:begin (written from the schema: UPDATE_DOCS=1 xcrun swift test --filter FleetProtocolTests) -->

### The answer

What `GET /metrics` returns: one machine, one moment.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `machineId` | string | all | Identifies the machine. Opaque: compare it, don't read anything into it. It survives a restart and a rename. |
| `hostname` | string | all | The machine's name for people. On a Mac, the computer name. |
| `os` | string | all | For example `macOS 27.2.1` or `Ubuntu 24.04.5 LTS`. |
| `kind` | string | all | `mac`, `linux` or `windows`. |
| `agentVersion` | string | all | The agent's own version. The Mac agent, the Mac app sharing its own Mac, and the Linux and Windows agent are each numbered separately, so don't compare them with each other. |
| `ts` | integer | all | When the sample was taken, unix time in milliseconds, by the machine's own clock. |
| `cpu` | [cpu](#cpu) | all | The processor. |
| `memory` | [memory](#memory) | all | Physical memory. |
| `gpus` | [gpu](#gpu)[] | all | One per GPU, `[]` when there is none the agent can read. |
| `disks` | [disk](#disk)[]? | all | Local file systems. A Mac sends its boot volume only. Windows sends `[]`: its disks aren't read yet. |
| `thermal` | [thermal](#thermal)? | Mac, Linux | Temperatures, and on a Mac thermal pressure and fans. Absent where the system exposes no sensor, such as a virtual machine. |
| `io` | [io](#io)? | Mac | Disk and network traffic. |
| `battery` | [battery](#battery)? | Mac | Absent on a Mac without a battery. |
| `processes` | [process](#process)[]? | Mac | The 25 busiest processes by CPU and the 25 largest by memory, as one list without duplicates. |
| `aiRuntime` | [aiRuntime](#airuntime)? | Mac | The AI runtimes running, and the models they have loaded. |
| `llm` | [llm](#llm)? | all | What a local model server reports. On a Mac only the rate; its models are in `aiRuntime`. |
| `containers` | [container](#container)[]? | Linux | Running Docker containers. Absent when the agent can't read Docker. |
| `comfyui` | [comfyui](#comfyui)? | Linux | A ComfyUI server's queue, while one is running. |
| `apple` | [apple](#apple)? | Apple Silicon | What only Apple Silicon has: the Neural Engine, the Media Engine, power by part and memory bandwidth. |
| `tailnetAddress` | string? | all | Where the machine is reached over Tailscale, as `host:port`. See [Away from home](#away-from-home). |

### cpu

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `cores` | integer | all | Logical cores. |
| `usagePercent` | number | all | The whole processor, 0 to 100. |
| `loadAvg1` | number | all | One-minute load average. Always 0 on Windows, which has none. |
| `model` | string? | all | For example `Apple M1 Max`. |
| `eUsagePercent` | number? | Mac | The efficiency cores, 0 to 100. |
| `pUsagePercent` | number? | Mac | The performance cores, 0 to 100. |
| `eFreqMHz` | number? | Mac | The efficiency cores' clock now. |
| `pFreqMHz` | number? | Mac | The performance cores' clock now. |
| `eCores` | integer? | Mac | How many efficiency cores. |
| `pCores` | integer? | Mac | How many performance cores. |
| `eFreqsMHz` | number[]? | Apple Silicon | The clock steps the efficiency cores can run at, lowest first. |
| `pFreqsMHz` | number[]? | Apple Silicon | The clock steps the performance cores can run at, lowest first. |
| `eLevelName` | string? | Mac | What the chip calls its efficiency cores. |
| `pLevelName` | string? | Mac | What the chip calls its performance cores. Not always "Performance": an M5 Max says "Super". |

### memory

On a Mac, `usedBytes` is wired + active + compressed. On Linux and Windows it is total minus available.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `totalBytes` | integer | all | Installed memory. |
| `usedBytes` | integer | all | In use. |
| `availableBytes` | integer | all | Not in use. |
| `wiredBytes` | integer? | Mac | Memory that can't be moved or compressed. |
| `activeBytes` | integer? | Mac | Recently used memory. |
| `compressedBytes` | integer? | Mac | Held by the compressor. |
| `appMemoryBytes` | integer? | Mac | App Memory, as Activity Monitor counts it. |
| `cachedFilesBytes` | integer? | Mac | Cached Files, as Activity Monitor counts it. |
| `swapUsedBytes` | integer? | Mac | Swap in use. |
| `swapTotalBytes` | integer? | Mac | Swap allocated. |
| `pressure` | string? | Mac | `normal`, `warning` or `critical`. |

### gpu

On Linux and Windows, an NVIDIA card as its driver reports it. On Apple Silicon, the built-in GPU, which shares the machine's memory. Intel Macs send none.

`utilizationPercent`, `temperatureC`, `powerDrawW` and `powerLimitW` are always sent, so here **0 can mean "not reported"**. The other places are `apple.power` and `apple.bandwidth`; each says so below.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `index` | integer | all | The card's position. It can shift when a card is added or removed. |
| `uuid` | string? | Linux, Windows | The driver's identifier for the card. It stays with the card. |
| `name` | string | all | For example `NVIDIA GeForce RTX 3090`. |
| `driver` | string | all | Driver version. `Apple` on a Mac. |
| `vramTotalBytes` | integer | all | The card's memory. On a Mac, all of the machine's memory. |
| `vramUsedBytes` | integer | all | In use on the card. On a Mac, what the GPU is using. |
| `utilizationPercent` | number | all | 0 to 100. |
| `temperatureC` | number | all | In °C. |
| `powerDrawW` | number | all | In watts. |
| `powerLimitW` | number | all | The power cap in watts. Always 0 on a Mac, which has none. |
| `processes` | [gpuProcess](#gpuprocess)[] | all | What is using the card. Always `[]` on a Mac. |
| `freqMHz` | number? | Apple Silicon | The GPU's clock now. |
| `memUtilPercent` | number? | Linux, Windows | How busy the memory controller is, 0 to 100. |
| `smClockMHz` | number? | Linux, Windows | The card's core clock now. |
| `smClockMaxMHz` | number? | Linux, Windows | The highest core clock. |
| `memClockMHz` | number? | Linux, Windows | The memory clock now. |
| `memClockMaxMHz` | number? | Linux, Windows | The highest memory clock. |
| `pstate` | string? | Linux, Windows | Performance state, `P0` (fastest) to `P15`. |
| `fanPercent` | number? | Linux, Windows | Fan speed, 0 to 100. |
| `encoderPercent` | number? | Linux, Windows | How busy the video encoder (NVENC) is. |
| `decoderPercent` | number? | Linux, Windows | How busy the video decoder (NVDEC) is. |
| `throttleReasons` | string[]? | Linux, Windows | What holds the clock down now: `power cap`, `thermal (driver)`, `thermal (hardware)`, `power brake`, `hardware slowdown`. `[]` when nothing does. |
| `shutdownTempC` | number? | Linux, Windows | The card turns itself off at this temperature. |
| `slowdownTempC` | number? | Linux, Windows | The card slows itself down at this temperature. |
| `maxOperatingTempC` | number? | Linux, Windows | The highest temperature the card is specified for. |
| `targetTempC` | number? | Linux, Windows | The temperature its fan control aims for. |

### gpuProcess

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `pid` | integer | Linux, Windows | Process id. |
| `name` | string | Linux, Windows | The program, usually with its path: `/home/me/ComfyUI/venv/bin/python`. |
| `vramBytes` | integer | Linux, Windows | The card's memory it holds. |
| `kind` | string? | Linux, Windows | `compute`, `graphics` or `compute+graphics`. |
| `utilizationPercent` | number? | Linux | Its share of the card in the driver's last sampling window. 0 = idle in that window. |
| `memUtilPercent` | number? | Linux | The same for the memory controller. |
| `container` | string? | Linux | The Docker container it runs in. Absent for a process on the host. |
| `script` | string? | Linux | The Python script it runs, for example `train.py`. |
| `user` | string? | Linux | The account it runs as: a name, or the number when the name isn't known. |

### container

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `name` | string | Linux | The container's name. |
| `image` | string | Linux | The image it runs. |
| `state` | string | Linux | Docker's word for it, for example `running`. |
| `status` | string | Linux | Docker's sentence, for example `Up 4 minutes (healthy)`. |
| `restartCount` | integer? | Linux | How often Docker restarted it by itself. A container that keeps crashing still reads `running`. |

### disk

Used space is `totalBytes` minus `freeBytes`.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `mount` | string | Mac, Linux | Where it is mounted, for example `/home`. |
| `totalBytes` | integer | Mac, Linux | Capacity. |
| `freeBytes` | integer | Mac, Linux | Free space. |
| `fsType` | string? | Linux | For example `ext4`. |
| `network` | boolean? | not sent yet | True for a file system on another machine. |
| `unresponsive` | boolean? | not sent yet | True when that other machine isn't answering. The sizes are then 0 and mean unknown. |

### io

Averages since the previous sample.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `diskReadBytesPerSec` | number? | Mac | Read from disk. |
| `diskWriteBytesPerSec` | number? | Mac | Written to disk. |
| `netDownBytesPerSec` | number? | Mac | Received. |
| `netUpBytesPerSec` | number? | Mac | Sent. |

### thermal

Use `cpuCelsius` as sent rather than working it out from `sensors`: the agent leaves out sensors it knows to be wrong.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `pressure` | string? | Mac | macOS's own judgement: `nominal`, `fair`, `serious` or `critical`. `unknown` when it couldn't be read. |
| `cpuCelsius` | number? | Mac, Linux | The processor. On a Mac the average of its sensors, on Linux the package. |
| `cpuMaxCelsius` | number? | Mac, Linux | The hottest of the processor's sensors. |
| `gpuCelsius` | number? | Mac | The GPU. NVIDIA cards have theirs in `gpus`. |
| `batteryCelsius` | number? | Mac | The battery. |
| `sensors` | [sensorGroup](#sensorgroup)[] | Mac, Linux | Every sensor, by what it measures. |
| `fanRPMs` | number[]? | Mac | One per fan. `[]` on a Mac without fans. |

### sensorGroup

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `category` | string | Mac, Linux | `CPU`, `GPU`, `Memory`, `Battery` or `Other`. |
| `sensors` | [sensor](#sensor)[] | Mac, Linux | The sensors in the group. |

### sensor

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `rawName` | string | Mac, Linux | The system's own name, for example `Tp01` or `coretemp/temp1`. Two sensors can have the same one. |
| `name` | string | Mac, Linux | A name for people, for example `P-Core 1`. |
| `celsius` | number | Mac, Linux | The reading. |

### battery

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `percent` | number | Mac | Charge, 0 to 100. |
| `isCharging` | boolean | Mac |  |
| `isPluggedIn` | boolean | Mac |  |

### process

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `pid` | integer | Mac | Process id. |
| `name` | string | Mac | The name only, never its path or arguments. |
| `cpuPercent` | number | Mac | 100 is one core fully used, so it can go above 100. |
| `memoryBytes` | integer | Mac | Memory in use. |

### aiRuntime

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `processes` | [runtimeProcess](#runtimeprocess)[] | Mac | The runtimes found running. |
| `api` | [runtimeAPI](#runtimeapi)? | Mac | What the main one answered. Absent when it wasn't asked. |

### runtimeProcess

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `pid` | integer | Mac | Process id. |
| `kind` | string | Mac | Which runtime, for example `ollama`, `llamaCpp`, `lmStudio` or `mlx`. New ones are added often. |
| `cpuPercent` | number | Mac | 100 is one core fully used. |
| `memoryBytes` | integer | Mac | Memory in use. |

### runtimeAPI

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `status` | string | Mac | `ok`, `runningNoServer` (it runs but doesn't answer), `apiNotApplicable` (it has no server) or `unreachable`. |
| `source` | string? | Mac | Which runtime answered, named as in `kind`. |
| `models` | [runtimeModel](#runtimemodel)[] | Mac | The models it has loaded. |
| `tokensPerSec` | number? | Mac | Its own count, where it publishes one. |

### runtimeModel

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `name` | string | Mac | For example `gemma4:26b`. |
| `sizeBytes` | integer | Mac | Its size. 0 when the runtime doesn't say. |
| `sizeVRAMBytes` | integer | Mac | The part the GPU holds. 0 when the runtime doesn't say. |
| `parameterSize` | string? | Mac | For example `25.8B`. |
| `quantization` | string? | Mac | For example `Q4_K_M`. |
| `contextLength` | integer? | Mac | In tokens. |

### llm

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `ollama` | [ollama](#ollama)? | Linux, Windows | The Ollama server, when there is one. |
| `rate` | [tokenRate](#tokenrate)? | all | The last measured speed of a model server that publishes it. Ollama doesn't. |

### ollama

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `running` | boolean | Linux, Windows | Whether the server answers. |
| `models` | [ollamaModel](#ollamamodel)[] | Linux, Windows | The models it has. |
| `loaded` | [ollamaModel](#ollamamodel)[] | Linux, Windows | The ones in memory now. |

### ollamaModel

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `name` | string | Linux, Windows | For example `gemma4:12b`. |
| `sizeBytes` | integer | Linux, Windows | Its size. |

### tokenRate

A runtime reports a speed once a generation is done, so this is always about the past. Show `measuredAt` with it.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `tokensPerSec` | number | all | Tokens per second. |
| `source` | string | all | `llama.cpp` or `lmstudio`. |
| `model` | string? | all | The model, when known. |
| `measuredAt` | integer | all | Unix time in milliseconds. |
| `ttftSec` | number? | all | Seconds to the first token, when the runtime says. |

### comfyui

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `running` | integer | Linux | Jobs being worked on. |
| `version` | string? | Linux | ComfyUI's version. |
| `port` | integer | Linux | The port it listens on. |
| `pending` | integer | Linux | Jobs waiting. |

### apple

The peaks are the highest values the agent has seen, and they fall slowly again. They are there to scale a bar.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `fanRPMs` | number[] | Apple Silicon | For older viewers. Use `thermal.fanRPMs`, which can tell "no fans" from "not read". |
| `chip` | string | Apple Silicon | The same as `cpu.model`. |
| `aneWatts` | number | Apple Silicon | The Neural Engine's power. |
| `anePeakWatts` | number | Apple Silicon | Its peak. |
| `aneActiveFraction` | number? | Apple Silicon | How much of the time the Neural Engine was active, **0 to 1**. |
| `mediaGBs` | number | Apple Silicon | The Media Engine's memory traffic in GB/s. |
| `mediaPeakGBs` | number | Apple Silicon | Its peak. |
| `socWatts` | number | Apple Silicon | The whole chip's power. |
| `power` | [power](#power) | Apple Silicon | Power by part. |
| `bandwidth` | [bandwidth](#bandwidth) | Apple Silicon | Memory traffic by part. |
| `gpuFreqsMHz` | number[]? | Apple Silicon | The clock steps the GPU can run at, lowest first. |
| `gpuClockPeakMHz` | number? | Apple Silicon | The GPU clock's peak. |

### power

In watts. On macOS 27 the counters behind these refresh slowly, so look at `windowSeconds` before showing them: absent means the values are live, a number above 0 means an average over that many seconds, and **0 means not known yet, and the watts are 0 with it**.

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `cpuWatts` | number | Apple Silicon | All CPU cores. |
| `eCpuWatts` | number | Apple Silicon | The efficiency cores. |
| `pCpuWatts` | number | Apple Silicon | The performance cores. |
| `gpuWatts` | number | Apple Silicon | The GPU. |
| `aneWatts` | number | Apple Silicon | The Neural Engine. |
| `dramWatts` | number | Apple Silicon | The memory. |
| `windowSeconds` | number? | Apple Silicon | How the values were measured, see above. |
| `gpuWindowSeconds` | number? | Apple Silicon | The same for `gpuWatts`, when it is read on its own clock. Absent: `windowSeconds` counts for it too. |
| `systemWatts` | number? | Apple Silicon | The whole Mac, measured separately. Sent when the values above aren't live. |

### bandwidth

In GB/s. Some chips only tell the total: the parts are then all 0 while `totalGBs` isn't, and mean "not known".

| Field | Type | Sent by | Meaning |
|---|---|---|---|
| `cpuGBs` | number | Apple Silicon | The CPU. |
| `gpuGBs` | number | Apple Silicon | The GPU. |
| `mediaGBs` | number | Apple Silicon | The Media Engine. |
| `aneGBs` | number? | Apple Silicon | The Neural Engine. Absent: it is inside `otherGBs`. |
| `otherGBs` | number | Apple Silicon | Everything else: display, storage and so on. |
| `totalGBs` | number | Apple Silicon | All of it. |
| `isEstimated` | boolean | Apple Silicon | True when the chip reports ranges instead of exact counts. |
| `totalPeakGBs` | number? | Apple Silicon | The total's peak. |
| `belowGBs` | number? | Apple Silicon | The total is only known to be below this. `totalGBs` is 0 then. |

<!-- fields:end -->

## Changing the protocol

For work on SiliconScope itself. A new field goes into the Swift types (`MachineMetrics.swift`), the Go
types (`agent/collect/types.go`) if a Linux agent sends it, the Android app's `MachineMetrics.kt`, and the
schema with its description. Make it optional, always: older agents don't send it. Then run the command in
the comment above the tables. The tests fail until types, schema and tables agree.
