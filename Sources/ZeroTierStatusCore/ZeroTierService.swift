import Darwin
import Dispatch
import Foundation

public protocol CommandRunning: Sendable {
    func run(arguments: [String], timeout: Duration) throws -> Data
}

public enum CommandError: Error, Equatable, Sendable {
    case missingExecutable(String)
    case timedOut
    case nonzeroExit(Int32, String)
    case invalidNetworkID
    case malformedResponse(String)
}

extension CommandError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .missingExecutable(let path):
            "找不到可执行文件：\(path)"
        case .timedOut:
            "ZeroTier 命令执行超时"
        case .nonzeroExit(_, let message):
            message.isEmpty ? "ZeroTier 命令执行失败" : message
        case .invalidNetworkID:
            "网络 ID 必须是 16 位十六进制字符"
        case .malformedResponse(let context):
            "无法解析 ZeroTier \(context) 响应"
        }
    }
}

public struct ProcessCommandRunner: CommandRunning, Sendable {
    public static let standardExecutablePaths = [
        "/usr/local/bin/zerotier-cli",
        "/Library/Application Support/ZeroTier/One/zerotier-cli",
        "/opt/homebrew/bin/zerotier-cli"
    ]

    public let executablePath: String

    public init(executablePath: String = ProcessCommandRunner.defaultExecutablePath()) {
        self.executablePath = executablePath
    }

    public static func defaultExecutablePath(
        candidates: [String] = standardExecutablePaths,
        fileManager: FileManager = .default
    ) -> String {
        candidates.first(where: fileManager.isExecutableFile(atPath:))
            ?? standardExecutablePaths[0]
    }

    public func run(arguments: [String], timeout: Duration) throws -> Data {
        guard FileManager.default.isExecutableFile(atPath: executablePath) else {
            throw CommandError.missingExecutable(executablePath)
        }

        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        let stdout = LockedData()
        let stderr = LockedData()
        let readers = DispatchGroup()
        let terminated = DispatchSemaphore(value: 0)

        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.terminationHandler = { _ in
            terminated.signal()
        }

        readers.enter()
        DispatchQueue.global(qos: .utility).async {
            stdout.set(stdoutPipe.fileHandleForReading.readDataToEndOfFile())
            readers.leave()
        }
        readers.enter()
        DispatchQueue.global(qos: .utility).async {
            stderr.set(stderrPipe.fileHandleForReading.readDataToEndOfFile())
            readers.leave()
        }

        do {
            try process.run()
        } catch {
            stdoutPipe.fileHandleForWriting.closeFile()
            stderrPipe.fileHandleForWriting.closeFile()
            _ = readers.wait(timeout: .now() + .seconds(1))
            throw CommandError.missingExecutable(executablePath)
        }

        let deadline = DispatchTime.now() + timeout.dispatchNanoseconds
        guard terminated.wait(timeout: deadline) == .success else {
            stop(process, terminated: terminated)
            _ = readers.wait(timeout: .now() + .seconds(1))
            throw CommandError.timedOut
        }

        _ = readers.wait(timeout: .now() + .seconds(1))

        guard process.terminationStatus == 0 else {
            let preferred = stderr.get().isEmpty ? stdout.get() : stderr.get()
            throw CommandError.nonzeroExit(
                process.terminationStatus,
                Self.sanitizedMessage(from: preferred)
            )
        }

        return stdout.get()
    }

    private func stop(_ process: Process, terminated: DispatchSemaphore) {
        guard process.isRunning else {
            return
        }

        process.terminate()
        if terminated.wait(timeout: .now() + .milliseconds(500)) == .timedOut,
           process.isRunning {
            Darwin.kill(process.processIdentifier, SIGKILL)
            _ = terminated.wait(timeout: .now() + .seconds(1))
        }
    }

    private static func sanitizedMessage(from data: Data) -> String {
        let bounded = data.prefix(2_048)
        return String(decoding: bounded, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public struct ZeroTierService: Sendable {
    private let runner: any CommandRunning
    private let timeout: Duration

    public init(
        runner: any CommandRunning = ProcessCommandRunner(),
        timeout: Duration = .seconds(3)
    ) {
        self.runner = runner
        self.timeout = timeout
    }

    public func fetchSnapshot() throws -> ZeroTierSnapshot {
        let statusData = try runner.run(
            arguments: ["-j", "status"],
            timeout: timeout
        )
        let statusDTO: StatusDTO
        do {
            statusDTO = try JSONDecoder().decode(StatusDTO.self, from: statusData)
        } catch {
            throw CommandError.malformedResponse("status")
        }

        let networkData = try runner.run(
            arguments: ["-j", "listnetworks"],
            timeout: timeout
        )
        let networkDTOs: [NetworkDTO]
        do {
            networkDTOs = try JSONDecoder().decode([NetworkDTO].self, from: networkData)
        } catch {
            throw CommandError.malformedResponse("networks")
        }

        return ZeroTierSnapshot(
            status: ZeroTierStatus(
                online: statusDTO.online,
                tcpFallbackActive: statusDTO.tcpFallbackActive,
                version: statusDTO.version
            ),
            networks: networkDTOs.map {
                ZeroTierNetwork(
                    id: $0.id,
                    name: $0.name,
                    status: $0.status,
                    type: $0.type,
                    interfaceName: $0.portDeviceName ?? "",
                    assignedAddresses: $0.assignedAddresses
                )
            }
        )
    }

    public func join(networkID: String) throws {
        guard let normalized = NetworkIDValidator.normalize(networkID) else {
            throw CommandError.invalidNetworkID
        }
        _ = try runner.run(
            arguments: ["join", normalized],
            timeout: timeout
        )
    }
}

private struct StatusDTO: Decodable {
    let online: Bool
    let tcpFallbackActive: Bool
    let version: String
}

private struct NetworkDTO: Decodable {
    let id: String
    let name: String
    let status: String
    let type: String
    let portDeviceName: String?
    let assignedAddresses: [String]
}

private final class LockedData: @unchecked Sendable {
    private let lock = NSLock()
    private var value = Data()

    func set(_ data: Data) {
        lock.withLock {
            value = data
        }
    }

    func get() -> Data {
        lock.withLock { value }
    }
}

private extension Duration {
    var dispatchNanoseconds: DispatchTimeInterval {
        let components = self.components
        let seconds = max(components.seconds, 0)
        let attoseconds = max(components.attoseconds, 0)
        let secondsInNanoseconds = seconds.multipliedReportingOverflow(by: 1_000_000_000)
        let fractionalNanoseconds = attoseconds / 1_000_000_000
        let total: Int64
        if secondsInNanoseconds.overflow {
            total = .max
        } else {
            let addition = secondsInNanoseconds.partialValue
                .addingReportingOverflow(fractionalNanoseconds)
            total = addition.overflow ? .max : addition.partialValue
        }
        return .nanoseconds(Int(clamping: total))
    }
}
