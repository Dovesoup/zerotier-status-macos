public struct ZeroTierStatus: Equatable, Sendable {
    public let online: Bool
    public let tcpFallbackActive: Bool
    public let version: String

    public init(online: Bool, tcpFallbackActive: Bool, version: String) {
        self.online = online
        self.tcpFallbackActive = tcpFallbackActive
        self.version = version
    }
}

public struct ZeroTierNetwork: Equatable, Sendable {
    public let id: String
    public let name: String
    public let status: String
    public let type: String
    public let interfaceName: String
    public let assignedAddresses: [String]

    public init(
        id: String,
        name: String,
        status: String,
        type: String,
        interfaceName: String,
        assignedAddresses: [String]
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.type = type
        self.interfaceName = interfaceName
        self.assignedAddresses = assignedAddresses
    }
}

public enum DisplayKind: Equatable, Sendable {
    case connected
    case fallback
    case idle
    case unavailable
}

public struct DisplayState: Equatable, Sendable {
    public let kind: DisplayKind
    public let title: String
    public let summary: String

    public init(kind: DisplayKind, title: String, summary: String) {
        self.kind = kind
        self.title = title
        self.summary = summary
    }
}

public struct ZeroTierSnapshot: Equatable, Sendable {
    public let status: ZeroTierStatus
    public let networks: [ZeroTierNetwork]

    public init(status: ZeroTierStatus, networks: [ZeroTierNetwork]) {
        self.status = status
        self.networks = networks
    }
}
