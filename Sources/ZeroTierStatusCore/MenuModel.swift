public struct NetworkMenuModel: Equatable, Sendable {
    public let id: String
    public let title: String
    public let details: [String]

    public init(id: String, title: String, details: [String]) {
        self.id = id
        self.title = title
        self.details = details
    }
}

public struct MenuModel: Equatable, Sendable {
    public let summary: String
    public let networks: [NetworkMenuModel]
    public let error: String?

    public init(
        summary: String,
        networks: [NetworkMenuModel],
        error: String?
    ) {
        self.summary = summary
        self.networks = networks
        self.error = error
    }
}

public enum MenuModelBuilder {
    public static func build(
        display: DisplayState,
        networks: [ZeroTierNetwork],
        error: String?
    ) -> MenuModel {
        MenuModel(
            summary: display.summary,
            networks: networks.map(networkModel),
            error: error
        )
    }

    private static func networkModel(_ network: ZeroTierNetwork) -> NetworkMenuModel {
        var details = ["状态：\(network.status)"]
        if network.interfaceName.isEmpty {
            details.append("类型：\(network.type)")
        } else {
            details.append("类型：\(network.type) · 接口：\(network.interfaceName)")
        }
        details.append(contentsOf: network.assignedAddresses.map { "IP：\($0)" })
        details.append("网络 ID：\(network.id)")

        return NetworkMenuModel(
            id: network.id,
            title: network.name.isEmpty ? network.id : network.name,
            details: details
        )
    }
}
