//
//  File:      FleetDiscovery.swift
//  Created:   2026-07-21
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  mDNS/Bonjour auto-discovery of fleet agents on the LAN. Browses "_sscope-agent._tcp",
//             resolves each service to host:port, and hands FleetPoller an https HTTPFleetSource
//             per machine — no hardcoded IP/port. It ALSO folds in manually-added off-LAN endpoints
//             (FleetManualStore: Tailscale / VPN / cloud, which mDNS can't reach), so the source list
//             is the union of discovered + manual. Security is layered on top identically for both:
//             the stored bearer token and TOFU cert pin (keyed by display name) are injected on every
//             (re)build, and the first-seen cert is remembered via onObservedFingerprint.
//  Notes:     iOS, and macOS 15+, gate local-network access behind a privacy prompt; each app declares
//             NSLocalNetworkUsageDescription + NSBonjourServices (the Mac's are in package.sh). Resolution forces
//             IPv4 (see resolve()) because Bonjour otherwise yields a zone-less IPv6 link-local that
//             URLSession can't route. NWBrowser doesn't reliably deliver TXT, so we don't rely on it
//             — the cert pin is learned on first connect (TOFU) rather than read from a TXT record.
//
import Foundation
import Network

@MainActor
final class FleetDiscovery {
    /// Raw discovery info for one agent, cached so sources can be rebuilt (after pairing / TOFU)
    /// without re-resolving. `name` is the mDNS instance name — display label AND security key.
    private struct DiscoveredAgent {
        let name: String
        let host: String
        let port: Int
    }

    private var browser: NWBrowser?
    private let onChange: ([any FleetSource]) -> Void
    private var cache: [String: DiscoveredAgent] = [:]   // instance name → agent
    /// This Mac's own Bonjour name — skipped in discovery since it's already listed as "This Mac"
    /// (when share mode is on, the local agent would otherwise self-discover as a duplicate).
    /// Empty on iOS: a phone runs no agent, so there is nothing of its own to skip.
    #if os(macOS)
    private static let localComputerName = Host.current().localizedName ?? ""
    #else
    private static let localComputerName = ""
    #endif

    /// Set while a `tokenLoaded` rebuild is already scheduled, so a burst of token reads coalesces
    /// into one emit rather than one per machine.
    private var rebuildScheduled = false

    init(onChange: @escaping ([any FleetSource]) -> Void) {
        self.onChange = onChange
        // A token now arrives asynchronously (FleetPairingStore reads the Keychain off the main
        // thread so it can never stall the UI or the launch). Rebuild when one lands, the same way
        // the TOFU fingerprint already triggers a rebuild on first connect.
        // Not removed: this object is owned by the app-lifetime FleetPoller, and the block holds
        // `self` weakly, so there is neither a cycle nor a dangling observer to clean up.
        NotificationCenter.default.addObserver(
            forName: FleetPairingStore.tokenLoaded, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.rebuildScheduled else { return }
                self.rebuildScheduled = true
                Task { @MainActor [weak self] in
                    self?.rebuildScheduled = false
                    self?.rebuild()
                }
            }
        }
    }



    func start() {
        guard browser == nil else { return }
        let params = NWParameters()
        params.includePeerToPeer = false
        let b = NWBrowser(for: .bonjour(type: "_sscope-agent._tcp", domain: "local."), using: params)
        b.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in await self?.handle(results) }
        }
        // Surfaces local-network-permission denial: a build without the entitlement gets .waiting
        // with a policy error here instead of ever producing results.
        b.stateUpdateHandler = { state in
            switch state {
            case .failed(let e):  NSLog("[Fleet] browser failed: \(e)")
            case .waiting(let e): NSLog("[Fleet] browser waiting: \(e)")
            default: break
            }
        }
        b.start(queue: .main)
        browser = b
        emit()   // surface manual endpoints immediately, before any mDNS result arrives
    }

    func stop() {
        browser?.cancel()
        browser = nil
    }

    /// Re-emit sources from the current cache, re-reading token + pin. Call after pairing/TOFU changes.
    func rebuild() { emit() }

    private func handle(_ results: Set<NWBrowser.Result>) async {
        var seen = Set<String>()
        for r in results {
            guard case let .service(name, _, _, _) = r.endpoint else { continue }
            if name == Self.localComputerName { continue }   // skip ourselves; This Mac is already listed
            seen.insert(name)
            if cache[name] != nil { continue }   // already resolved this instance
            if let (host, port) = await Self.resolve(r.endpoint) {
                cache[name] = DiscoveredAgent(name: name, host: host, port: port)
            }
        }
        // Drop instances that are no longer advertised.
        for key in cache.keys where !seen.contains(key) { cache.removeValue(forKey: key) }
        emit()
    }

    /// Build https FleetSources — mDNS-discovered agents PLUS manually-added off-LAN endpoints —
    /// injecting the stored token + TOFU pin each time and wiring the first-connect cert callback.
    private func emit() {
        // A discovered machine the user removed stays removed. mDNS keeps offering it for as long
        // as it is switched on, so "remove" for these can only mean "do not list this one" — see
        // FleetHiddenStore. Manual endpoints are not filtered: deleting one deletes the address.
        let hidden = Set(FleetHiddenStore.all())
        var sources: [any FleetSource] = cache.values
            .filter { !hidden.contains($0.name) }
            .compactMap {
                httpSource(id: "mdns:\($0.name)", label: $0.name, host: $0.host, port: $0.port, key: $0.name)
            }
        // Manual off-LAN endpoints (Tailscale / VPN / cloud) — same transport + security, no discovery.
        for e in FleetManualStore.all() {
            if let s = httpSource(id: "manual:\(e.id)", label: e.name, host: e.host, port: e.port, key: e.name) {
                sources.append(s)
            }
        }
        onChange(sources)
    }

    /// One https source for a host:port, with token + TOFU pin keyed by `key` (the display name).
    /// `key` also anchors the first-connect callback that remembers the served cert.
    private func httpSource(id: String, label: String, host: String, port: Int, key: String) -> (any FleetSource)? {
        let hostForURL = (host.contains(":") && !host.hasPrefix("[")) ? "[\(host)]" : host   // bracket bare IPv6
        guard let url = URL(string: "https://\(hostForURL):\(port)/metrics") else { return nil }
        return HTTPFleetSource(
            id: id, label: label, endpoint: url,
            token: FleetPairingStore.token(for: key),
            pinnedFingerprint: FleetPairingStore.fingerprint(for: key),
            onObservedFingerprint: { [weak self] fp in
                Task { @MainActor in
                    FleetPairingStore.setFingerprint(fp, for: key)
                    self?.rebuild()   // re-emit so the pin is enforced from now on
                }
            }
        )
    }

    /// Resolve a Bonjour service endpoint to a concrete host:port by briefly connecting to it
    /// (connecting forces resolution) and reading the resolved remote endpoint.
    private static func resolve(_ endpoint: NWEndpoint) async -> (String, Int)? {
        // Force IPv4. Bonjour resolution otherwise tends to yield an IPv6 link-local address
        // (fe80::…) whose zone id (%enN) is absent from the resolved endpoint, so URLSession can't
        // route to it and fails immediately with ENETDOWN/-1009. Fleet machines on a LAN are always
        // reachable over IPv4, so pinning the address family gives a stable, connectable host.
        let params = NWParameters.tcp
        if let ip = params.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let conn = NWConnection(to: endpoint, using: params)
        let result: (String, Int)? = await withCheckedContinuation { cont in
            let once = ResumeOnce(cont)
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if case let .hostPort(host, port) = conn.currentPath?.remoteEndpoint {
                        var h = "\(host)"
                        if let pct = h.firstIndex(of: "%") { h = String(h[..<pct]) }  // strip %interface zone
                        once.resume((h, Int(port.rawValue)))
                    } else {
                        once.resume(nil)
                    }
                case .failed, .cancelled:
                    once.resume(nil)
                default:
                    break
                }
            }
            conn.start(queue: .global())
        }
        conn.cancel()
        return result
    }

    /// Resumes a checked continuation at most once, safely across the connection's callback queue.
    private final class ResumeOnce: @unchecked Sendable {
        private var cont: CheckedContinuation<(String, Int)?, Never>?
        private let lock = NSLock()
        init(_ cont: CheckedContinuation<(String, Int)?, Never>) { self.cont = cont }
        func resume(_ value: (String, Int)?) {
            lock.lock(); defer { lock.unlock() }
            cont?.resume(returning: value)
            cont = nil
        }
    }
}
