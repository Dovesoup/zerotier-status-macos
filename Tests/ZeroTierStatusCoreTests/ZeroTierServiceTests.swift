import Darwin
import Foundation
import Testing
import ZeroTierStatusCore

@Test("Status and network JSON are decoded into a snapshot")
func decodesSnapshotJSON() throws {
    let runner = ScriptedRunner(results: [
        .success(Data(#"{"online":true,"tcpFallbackActive":true,"version":"1.16.2"}"#.utf8)),
        .success(Data(#"[{"id":"0123456789abcdef","name":"Office","status":"OK","type":"PRIVATE","portDeviceName":"feth1","assignedAddresses":["10.10.0.2/24"]}]"#.utf8))
    ])

    let snapshot = try ZeroTierService(runner: runner).fetchSnapshot()

    #expect(snapshot.status == ZeroTierStatus(
        online: true,
        tcpFallbackActive: true,
        version: "1.16.2"
    ))
    #expect(snapshot.networks == [
        ZeroTierNetwork(
            id: "0123456789abcdef",
            name: "Office",
            status: "OK",
            type: "PRIVATE",
            interfaceName: "feth1",
            assignedAddresses: ["10.10.0.2/24"]
        )
    ])
    #expect(runner.invocations == [
        ["-j", "status"],
        ["-j", "listnetworks"]
    ])
}

@Test("A missing port device name becomes an empty string")
func missingPortDeviceNameIsEmpty() throws {
    let runner = ScriptedRunner(results: [
        .success(Data(#"{"online":true,"tcpFallbackActive":false,"version":"1.16.2"}"#.utf8)),
        .success(Data(#"[{"id":"0123456789abcdef","name":"","status":"REQUESTING_CONFIGURATION","type":"PRIVATE","assignedAddresses":[]}]"#.utf8))
    ])

    let snapshot = try ZeroTierService(runner: runner).fetchSnapshot()

    #expect(snapshot.networks.first?.interfaceName == "")
}

@Test(
    "Malformed CLI JSON produces a typed error without including its payload",
    arguments: [
        (Data("sensitive-status-payload".utf8), true),
        (Data("sensitive-network-payload".utf8), false)
    ]
)
func malformedJSONIsSanitized(payload: Data, failStatus: Bool) {
    let validStatus = Data(#"{"online":true,"tcpFallbackActive":false,"version":"1.16.2"}"#.utf8)
    let runner = ScriptedRunner(results: failStatus
        ? [.success(payload)]
        : [.success(validStatus), .success(payload)]
    )

    do {
        _ = try ZeroTierService(runner: runner).fetchSnapshot()
        Issue.record("Expected malformed response")
    } catch let error as CommandError {
        guard case .malformedResponse(let context) = error else {
            Issue.record("Expected malformedResponse, got \(error)")
            return
        }
        #expect(!context.contains("sensitive"))
        #expect(context == (failStatus ? "status" : "networks"))
    } catch {
        Issue.record("Unexpected error: \(error)")
    }
}

@Test("Command errors from the runner propagate unchanged")
func runnerErrorPropagates() {
    let runner = ScriptedRunner(results: [
        .failure(CommandError.nonzeroExit(1, "service unavailable"))
    ])

    #expect(throws: CommandError.nonzeroExit(1, "service unavailable")) {
        _ = try ZeroTierService(runner: runner).fetchSnapshot()
    }
}

@Test("Joining normalizes the network ID before invoking the CLI")
func joinNormalizesNetworkID() throws {
    let runner = ScriptedRunner(results: [.success(Data())])

    try ZeroTierService(runner: runner).join(networkID: " ABCDEF0123456789 ")

    #expect(runner.invocations == [["join", "abcdef0123456789"]])
}

@Test("An invalid network ID never invokes the CLI")
func invalidJoinDoesNotRunCommand() {
    let runner = ScriptedRunner(results: [])

    #expect(throws: CommandError.invalidNetworkID) {
        try ZeroTierService(runner: runner).join(networkID: "invalid")
    }
    #expect(runner.invocations.isEmpty)
}

@Test("The process runner reports a missing executable")
func missingExecutableIsReported() {
    let path = "/tmp/zerotier-status-definitely-missing-\(UUID().uuidString)"
    let runner = ProcessCommandRunner(executablePath: path)

    #expect(throws: CommandError.missingExecutable(path)) {
        _ = try runner.run(arguments: [], timeout: .seconds(1))
    }
}

@Test("The process runner discovers the first executable candidate")
func defaultExecutablePathPicksFirstExecutableCandidate() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("zerotier-status-path-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let missing = root.appendingPathComponent("missing").path
    let nonExecutable = root.appendingPathComponent("nonexec").path
    let executable = root.appendingPathComponent("zt").path

    FileManager.default.createFile(atPath: nonExecutable, contents: Data())
    FileManager.default.createFile(atPath: executable, contents: Data())
    #expect(chmod(executable, mode_t(S_IRUSR | S_IWUSR | S_IXUSR)) == 0)

    #expect(ProcessCommandRunner.defaultExecutablePath(
        candidates: [missing, nonExecutable, executable]
    ) == executable)
}

@Test("The process runner falls back to the standard CLI path")
func defaultExecutablePathFallsBackToStandardPath() {
    #expect(ProcessCommandRunner.defaultExecutablePath(candidates: []) == "/usr/local/bin/zerotier-cli")
}

@Test("The process runner captures and trims a bounded nonzero error")
func nonzeroProcessOutputIsSanitized() {
    let runner = ProcessCommandRunner(executablePath: "/bin/sh")
    let oversized = String(repeating: "x", count: 3_000)

    do {
        _ = try runner.run(
            arguments: ["-c", "printf '  failure message  \\n' >&2; printf '\(oversized)' >&2; exit 7"],
            timeout: .seconds(2)
        )
        Issue.record("Expected a nonzero exit")
    } catch let error as CommandError {
        guard case .nonzeroExit(let status, let message) = error else {
            Issue.record("Expected nonzeroExit, got \(error)")
            return
        }
        #expect(status == 7)
        #expect(message.hasPrefix("failure message"))
        #expect(message.count <= 2_048)
        #expect(!message.hasPrefix(" "))
        #expect(!message.hasSuffix("\n"))
    } catch {
        Issue.record("Unexpected error: \(error)")
    }
}

@Test("The process runner times out promptly")
func processTimeoutIsPrompt() {
    let runner = ProcessCommandRunner(executablePath: "/bin/sh")
    let clock = ContinuousClock()
    let start = clock.now
    let pidFile = "/tmp/zerotier-status-timeout-\(UUID().uuidString)"
    defer { try? FileManager.default.removeItem(atPath: pidFile) }

    #expect(throws: CommandError.timedOut) {
        _ = try runner.run(
            arguments: ["-c", "echo $$ > '\(pidFile)'; exec /bin/sleep 5"],
            timeout: .milliseconds(100)
        )
    }

    #expect(start.duration(to: clock.now) < .seconds(2))
    let pidText = try? String(contentsOfFile: pidFile, encoding: .utf8)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    let pid = pidText.flatMap(Int32.init)
    #expect(pid != nil)
    if let pid {
        #expect(Darwin.kill(pid, 0) == -1)
        #expect(errno == ESRCH)
    }
}

private final class ScriptedRunner: CommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var results: [Result<Data, Error>]
    private var recordedInvocations: [[String]] = []

    init(results: [Result<Data, Error>]) {
        self.results = results
    }

    var invocations: [[String]] {
        lock.withLock { recordedInvocations }
    }

    func run(arguments: [String], timeout: Duration) throws -> Data {
        try lock.withLock {
            recordedInvocations.append(arguments)
            guard !results.isEmpty else {
                throw CommandError.nonzeroExit(-1, "No scripted result")
            }
            return try results.removeFirst().get()
        }
    }
}
