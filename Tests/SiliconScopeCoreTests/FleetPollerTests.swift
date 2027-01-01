//
//  File:      FleetPollerTests.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The shared poller, driven with agents that answer, hang or fail on command: a silent
//             machine must not slow the others, a cancelled poll must not be taken for an answer, and
//             a machine that goes quiet must lose its readings, leave a gap and remember when it was
//             last seen.
//  Notes:     FakeAgent / FakeSource / MachineMetrics.fixture are shared with FleetEntryTests.
//
import XCTest
@testable import SiliconScopeFleet

/// An agent whose behaviour the test sets. Locked: fetches run off the main actor.
final class FakeAgent: @unchecked Sendable {
    enum Behaviour { case answer(String), answerOnTailnet(String), fail(FleetFetchError), hang }
    private let lock = NSLock()
    private var _behaviour: Behaviour
    private var _asked = 0

    init(_ behaviour: Behaviour = .answer("box")) { _behaviour = behaviour }

    var behaviour: Behaviour {
        get { lock.withLock { _behaviour } }
        set { lock.withLock { _behaviour = newValue } }
    }
    var asked: Int { lock.withLock { _asked } }

    func ask() async throws -> MachineMetrics {
        lock.withLock { _asked += 1 }
        switch behaviour {
        case .answer(let host): return .fixture(host)
        case .answerOnTailnet(let address): return .fixture("box", tailnetAddress: address)
        case .fail(let e): throw e
        case .hang:
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            throw FleetFetchError.certMismatch   // what a cancelled URLSession request looks like
        }
    }
}

struct FakeSource: FleetSource {
    let id: String
    let agent: FakeAgent
    var label: String { id }
    init(_ id: String, _ agent: FakeAgent) { self.id = id; self.agent = agent }
    func fetch() async throws -> MachineMetrics { try await agent.ask() }
}

extension MachineMetrics {
    static func fixture(_ hostname: String, tailnetAddress: String? = nil) -> MachineMetrics {
        MachineMetrics(machineId: hostname, hostname: hostname, os: "Linux", kind: "linux",
                       agentVersion: "1.5.0", ts: 0,
                       cpu: FleetCPU(cores: 8, usagePercent: 10, loadAvg1: 0.5),
                       memory: FleetMemory(totalBytes: 100, usedBytes: 40, availableBytes: 60), gpus: [],
                       tailnetAddress: tailnetAddress)
    }
}

@MainActor
final class FleetPollerTests: XCTestCase {
    private var defaults: UserDefaults!
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private let suite = "FleetPollerTests"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func makePoller(interval: TimeInterval = 0.02) -> FleetPoller {
        FleetPoller(interval: interval, lastSeenStore: FleetLastSeenStore(defaults: defaults),
                    orderStore: FleetOrderStore(defaults: defaults), now: { [unowned self] in self.clock })
    }

    private func wait(_ what: String, until done: () -> Bool) async throws {
        for _ in 0..<500 {
            if done() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("timed out waiting for \(what)")
    }

    func testASilentMachineDoesNotHoldUpTheOthers() async throws {
        let quick = FakeAgent(.answer("quick")), silent = FakeAgent(.hang)
        let poller = makePoller()
        poller.setSources([FakeSource("quick", quick), FakeSource("silent", silent)])
        poller.watching = true
        try await wait("five answers") { quick.asked >= 5 }
        XCTAssertEqual(silent.asked, 1, "a poll still waiting for its answer is not repeated")
        XCTAssertEqual(poller.entries.first { $0.id == "quick" }?.status, .live)
        XCTAssertEqual(poller.entries.first { $0.id == "silent" }?.status, .connecting)
        poller.watching = false
    }

    /// Going from a long wait to a short one must not sit out the long one first.
    func testANewIntervalAppliesAtOnce() async throws {
        let agent = FakeAgent()
        let poller = makePoller(interval: 60)
        poller.setSources([FakeSource("box", agent)])
        poller.interval = 30
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(agent.asked, 0, "nobody is watching, so it is only noted")
        poller.watching = true
        try await wait("the first poll") { agent.asked == 1 }
        poller.interval = 0.02
        try await wait("more polls") { agent.asked >= 5 }
        poller.watching = false
    }

    func testNothingIsAskedUntilSomeoneWatches() async throws {
        let agent = FakeAgent()
        let poller = makePoller()
        poller.setSources([FakeSource("box", agent)])
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(agent.asked, 0)
    }

    /// Closing the window cancels polls in flight, which URLSession reports like a refused
    /// certificate. It says nothing about the machine.
    func testAPollCancelledByPausingIsNotAnAnswer() async throws {
        let agent = FakeAgent(.hang)
        let poller = makePoller()
        poller.setSources([FakeSource("box", agent)])
        poller.watching = true
        try await wait("the poll") { agent.asked == 1 }
        poller.watching = false
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(poller.entries[0].status, .connecting)
        XCTAssertNil(poller.entries[0].error)
    }

    func testGoingQuietDropsReadingsLeavesAGapAndRemembersWhen() async throws {
        let agent = FakeAgent(.answer("box-1"))
        let poller = makePoller()
        poller.setSources([FakeSource("box", agent)])
        poller.watching = true
        try await wait("an answer") { poller.entries[0].status == .live }
        let seen = clock

        agent.behaviour = .fail(.httpFailed("refused"))
        let askedBefore = agent.asked
        try await wait("two failures") { agent.asked >= askedBefore + 3 }
        XCTAssertEqual(poller.entries[0].status, .live, "still within the grace")

        clock += FleetEntry.grace(interval: 3) + 1
        try await wait("no response") { poller.entries[0].status == .noResponse }
        XCTAssertNil(poller.entries[0].metrics)
        XCTAssertEqual(poller.history["box"]?.last?.isGap, true)
        XCTAssertEqual(poller.history["box"]?.filter(\.isGap).count, 1)
        poller.watching = false

        // A later launch: the machine is down from the start, and its last answer is still known.
        let relaunched = makePoller()
        relaunched.setSources([FakeSource("box", agent)])
        XCTAssertEqual(relaunched.entries[0].lastSeen, seen)
        XCTAssertEqual(relaunched.entries[0].displayName, "box-1", "named as it was, not by its pairing key")
    }

    func testRefreshingTheSourcesKeepsWhatIsKnown() async throws {
        let agent = FakeAgent(.answer("box-1"))
        let poller = makePoller()
        poller.setSources([FakeSource("box", agent)])
        poller.watching = true
        try await wait("an answer") { poller.entries[0].status == .live }
        poller.watching = false
        poller.setSources([FakeSource("box", agent), FakeSource("new", FakeAgent())])
        XCTAssertEqual(poller.entries.first { $0.id == "box" }?.status, .live)
        XCTAssertEqual(poller.entries.first { $0.id == "new" }?.status, .connecting)
        poller.setSources([FakeSource("new", FakeAgent())])
        XCTAssertEqual(poller.entries.map(\.id), ["new"])
    }

    func testAMachinesTailnetAddressIsLearnedOnlyByAPollerThatRemembers() async throws {
        let name = "FleetPollerTests-tailnet"
        defer { FleetRememberedStore.forget(name: name) }
        func learned() -> [ManualEndpoint] { FleetRememberedStore.tailnet.all().filter { $0.name == name } }
        let agent = FakeAgent(.answerOnTailnet("100.101.102.103:7799"))

        let mac = makePoller()
        mac.setSources([FakeSource(name, agent)])
        mac.watching = true
        try await wait("an answer") { mac.entries[0].status == .live }
        mac.watching = false
        XCTAssertEqual(learned(), [])

        let phone = FleetPoller(interval: 0.02, lastSeenStore: FleetLastSeenStore(defaults: defaults), remembersMachines: true)
        phone.setSources([FakeSource(name, agent)])
        phone.watching = true
        try await wait("the address") { !learned().isEmpty }
        XCTAssertEqual(learned(), [ManualEndpoint(name: name, host: "100.101.102.103", port: 7799)])

        // Tailscale stopped over there, or an older agent: what was learned stays.
        agent.behaviour = .answer("box")
        let asked = agent.asked
        try await wait("two more answers") { agent.asked >= asked + 3 }
        XCTAssertEqual(learned().count, 1)
        phone.unpair(name: name)
        XCTAssertEqual(learned(), [])
        phone.watching = false
    }

    func testAChangedTokenIsWorthAskingAgainButALearnedPinIsNot() {
        func source(token: String?, pin: String?) -> HTTPFleetSource {
            HTTPFleetSource(id: "a", label: "a", endpoint: URL(string: "https://10.0.0.1:7799/metrics")!,
                            token: token, pinnedFingerprint: pin)
        }
        XCTAssertTrue(FleetPoller.asksDifferently(source(token: nil, pin: nil), source(token: "t", pin: nil)))
        XCTAssertFalse(FleetPoller.asksDifferently(source(token: "t", pin: nil), source(token: "t", pin: "AA")))
    }

    /// The real transport: cancelling must not come back as a certificate mismatch.
    func testCancellingAnHTTPFetchThrowsCancellation() async throws {
        // A listening socket nobody accepts from: the connection opens and no answer ever comes.
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let port: UInt16 = withUnsafeMutablePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { p in
                guard Darwin.bind(fd, p, len) == 0, listen(fd, 1) == 0, getsockname(fd, p, &len) == 0 else { return 0 }
                return 1
            }
        } == 1 ? UInt16(bigEndian: addr.sin_port) : 0
        XCTAssertNotEqual(port, 0)

        let source = HTTPFleetSource(id: "a", label: "a", endpoint: URL(string: "http://127.0.0.1:\(port)/metrics")!)
        let fetch = Task { try await source.fetch() }
        try await Task.sleep(nanoseconds: 200_000_000)
        fetch.cancel()
        do {
            _ = try await fetch.value
            XCTFail("nothing answered, so nothing may be returned")
        } catch {
            XCTAssertTrue(error is CancellationError, "got \(error)")
        }
    }

    // MARK: - The user's own order

    private func list(_ names: String..., in poller: FleetPoller) {
        poller.setSources(names.map { FakeSource($0, FakeAgent()) })
    }

    private func arrange(_ names: String..., in poller: FleetPoller) {
        poller.arrange(names.compactMap { name in poller.entries.first { $0.id == name } })
    }

    func testMachinesKeepTheOrderTheUserGaveThem() {
        let poller = makePoller()
        list("c", "a", "b", in: poller)
        XCTAssertEqual(poller.entries.map(\.id), ["a", "b", "c"], "by name until there is an order")
        var changes = 0
        poller.onChange = { if $0 == .entries { changes += 1 } }
        arrange("c", "a", "b", in: poller)
        XCTAssertEqual(poller.entries.map(\.id), ["c", "a", "b"])
        XCTAssertEqual(changes, 1)
        list("a", "aa", "b", "c", in: poller)
        XCTAssertEqual(poller.entries.map(\.id), ["c", "a", "b", "aa"], "a new machine comes last")

        let again = makePoller()
        list("a", "b", "c", in: again)
        XCTAssertEqual(again.entries.map(\.id), ["c", "a", "b"], "remembered between launches")
    }

    func testAMachineThatIsAwayKeepsItsPlace() {
        let poller = makePoller()
        list("a", "b", "c", "d", in: poller)
        arrange("d", "c", "b", "a", in: poller)
        list("a", "b", in: poller)
        XCTAssertEqual(poller.entries.map(\.id), ["b", "a"])
        arrange("a", "b", in: poller)
        list("a", "b", "c", "d", in: poller)
        XCTAssertEqual(poller.entries.map(\.id), ["d", "c", "a", "b"], "behind the machine they were behind")
    }

    func testARemovedMachineLosesItsPlace() {
        let store = FleetOrderStore(defaults: defaults)
        store.arrange(["d", "c", "a", "b"])
        store.remove("d")
        XCTAssertEqual(store.names, ["c", "a", "b"])
    }
}
