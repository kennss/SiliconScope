//
//  File:      KindStyle.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What an AI runtime, a sensor group, a pressure level, a battery and a flagged reading look like,
//             in both apps.
//  Notes:     On iOS 15 a symbol newer than it ("fish.fill") draws as nothing; the name beside it still says which.
//
import SwiftUI
import SiliconScopeFleet

public extension AIRuntimeKind {
    /// SF Symbol shown beside the runtime name.
    var symbol: String {
        switch self {
        case .ollama:   return "shippingbox.fill"
        case .llamaCpp: return "terminal.fill"
        case .lmStudio: return "macwindow"
        case .mlx:      return "cpu.fill"
        case .rapidMLX: return "hare.fill"
        case .mlxDSpark: return "sparkles"   // speculative decoding — the drafter's "spark"
        case .mtplx:    return "forward.fill"   // several tokens drafted ahead by the model's own MTP heads
        case .ds4:      return "fish.fill"      // DeepSeek's whale — DS4 is built around its models
        case .exo:      return "point.3.connected.trianglepath.dotted"   // distributed cluster
        // On-device apps, not servers: a waveform reads as "audio in, text out", which is what
        // both of these do on the Neural Engine.
        case .spectalo:   return "captions.bubble.fill"
        case .spectaling: return "waveform"
        case .jan, .gpt4all, .vllm, .omlx, .other: return "brain"
        }
    }

    /// Servers take the accent; the on-device apps take the ANE's own colour, because that is the
    /// engine they light up and the card sits beside the one that shows it.
    var color: Color {
        switch self {
        case .spectalo, .spectaling: return Palette.ane.color
        default:                     return Palette.Surface.accent
        }
    }
}

/// Identity colour per sensor group, so a chart and its rows agree: each row carries a swatch in
/// the colour of its own line.
public extension SensorCategory {
    var color: Color {
        switch self {
        case .cpu:     return Palette.pCPU.color
        case .gpu:     return Palette.gpu.color
        case .memory:  return Palette.memory.color
        case .battery: return Palette.eCPU.color
        case .other:   return Palette.Surface.dim
        }
    }
}

public extension FleetReading.Level {
    var color: Color {
        switch self {
        case .normal:   return Palette.Surface.text
        case .warn:     return Palette.State.warn.color
        case .critical: return Palette.State.critical.color
        }
    }
}

/// How tight memory is, by the kernel's own level.
public extension MemorySample.Pressure {
    var color: Color {
        switch self {
        case .normal:   return Palette.State.calm.color
        case .warning:  return Palette.State.warn.color
        case .critical: return Palette.State.critical.color
        }
    }
    /// The card's outline: none while there is nothing to see.
    var alert: Color? { self == .normal ? nil : color }
}

public extension ThermalSample.Pressure {
    var color: Color {
        switch self {
        case .nominal:            return Theme.heat(0.2)
        case .fair:               return Theme.heat(0.65)
        case .serious, .critical: return Theme.heat(1)
        default:                  return Theme.dim
        }
    }
}

/// A battery's charge: SF Symbols' glyph for the nearest quarter (the bolt variant while charging)
/// and the percentage, red when low.
public struct BatteryLabel: View {
    let percent: Double
    let isCharging: Bool

    public init(percent: Double, isCharging: Bool) { self.percent = percent; self.isCharging = isCharging }

    private var symbol: String {
        // The names gained "percent" in macOS 14 and iOS 17.
        let suffix: String
        if #available(macOS 14, iOS 17, *) { suffix = "percent" } else { suffix = "" }
        if isCharging { return "battery.100\(suffix).bolt" }
        switch percent {
        case 88...:   return "battery.100\(suffix)"
        case 63..<88: return "battery.75\(suffix)"
        case 38..<63: return "battery.50\(suffix)"
        case 13..<38: return "battery.25\(suffix)"
        default:      return "battery.0\(suffix)"
        }
    }

    public var body: some View {
        HStack(spacing: Space.tight) {
            Image(systemName: symbol)
                .font(.system(size: Icon.large))
                .foregroundStyle(isCharging ? Theme.heat(0.2) : Theme.dim)
            Text(verbatim: "\(Int(percent.rounded()))%")
                .font(Theme.font(.emphasis))
                .foregroundStyle(percent < 20 ? Theme.heat(1) : Theme.text)
        }
    }
}

public extension Bottleneck {
    /// UI accent for each verdict: neutral when fine, amber/green for the workload
    /// profiles, red for the two problem states. Kept out of SiliconScopeFleet (no SwiftUI there).
    var color: Color {
        switch self {
        case .idle:             return Theme.faint
        case .gpuActive:        return Theme.accent
        case .computeBound:     return Theme.heat(0.4)   // GPU well-utilized — healthy
        case .bandwidthBound:   return Theme.heat(0.7)   // a known limiter, expected
        case .thermalThrottled: return Theme.heat(1)
        case .memoryPressured:  return Theme.heat(1)
        }
    }
}

public extension MemoryBudget.Risk {
    /// UI accent: neutral when OK, amber when tight, red while swapping.
    var color: Color {
        switch self {
        case .ok:       return Theme.dim
        case .tight:    return Theme.heat(0.7)
        case .swapping: return Theme.heat(1)
        }
    }
    var label: String {
        switch self {
        case .ok:       return "OK"
        case .tight:    return "tight"
        case .swapping: return "swapping"
        }
    }
}
