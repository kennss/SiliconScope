//
//  File:      AIRuntimeKind.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The AI runtimes SiliconScope knows by name, and how each is called on screen. Shared, so both apps
//             read the same wire value the same way.
//  Notes:     Recognising one from a process is `match`, in SiliconScopeCore (AIRuntime.swift): it needs paths and
//             argv that only the measuring machine has.
//
import Foundation

public enum AIRuntimeKind: String, Sendable, CaseIterable, Codable {
    case ollama, llamaCpp, lmStudio, mlx, rapidMLX, mlxDSpark, jan, gpt4all, vllm, exo, omlx
    /// MTPLX (youssofal/MTPLX): MLX-native, runs a model's own MTP heads as its speculative drafter.
    /// `mtplx serve` / `mtplx start`, or the MTPLX.app — OpenAI-compatible on 127.0.0.1:8000.
    case mtplx
    /// DS4 / DwarfStar (antirez/ds4): a C engine specialised for DeepSeek V4 Flash and kin.
    /// `ds4-server` is OpenAI-compatible on 127.0.0.1:8000 (`--port N`, ds4_server.c); the other
    /// binaries (`ds4`, `ds4-agent`, `ds4-bench`, `ds4-eval`) load a model but serve nothing.
    case ds4
    /// On-device AI **apps** rather than model servers: they run Core ML / WhisperKit inference on
    /// the ANE and never open a port. Detected because the question this card answers is "what is
    /// driving the silicon", and an ASR app driving the Neural Engine is exactly that — indeed the
    /// workload SiliconScope was built to watch in the first place.
    case spectalo, spectaling
    /// An AI process a NEWER build recognised and this one does not. Decode-only: `match` never
    /// returns it. Without it, one unknown raw value fails the whole `SystemSnapshot` and takes a
    /// recording down with it — the same trap `GlyphMode` hit.
    case other

    public var displayName: String {
        switch self {
        case .ollama:   return "Ollama"
        case .llamaCpp: return "llama.cpp"
        case .lmStudio: return "LM Studio"
        case .mlx:      return "MLX"
        case .rapidMLX: return "Rapid-MLX"
        case .mlxDSpark: return "mlx-dspark"
        case .jan:      return "Jan"
        case .gpt4all:  return "GPT4All"
        case .vllm:     return "vLLM"
        case .exo:      return "exo"
        case .omlx:     return "oMLX"
        case .mtplx:    return "MTPLX"
        case .ds4:      return "DS4"
        case .spectalo:   return "Spectalo"
        case .spectaling: return "SpectaLing"
        case .other:      return "AI runtime"
        }
    }

    /// Whether this runtime can expose a local HTTP API at all.
    ///
    /// The on-device apps cannot: they run Core ML in-process and never open a port, so telling
    /// their user to "start its local server" is advice for a thing that does not exist. A monitor
    /// that instructs is already past describing (instrument, not nanny) — instructing something
    /// impossible is worse.
    public var servesAPI: Bool {
        switch self {
        case .spectalo, .spectaling, .other: return false
        default:                             return true
        }
    }

    /// Tolerant decoding — an unrecognised runtime becomes `.other` instead of failing its
    /// container. Recordings carry this enum inside every frame's snapshot, so a value written by a
    /// newer build must not make the whole file unreadable.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = AIRuntimeKind(rawValue: raw) ?? .other
    }
}
