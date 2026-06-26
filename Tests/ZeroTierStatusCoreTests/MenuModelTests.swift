import Testing
import ZeroTierStatusCore

@Test("Menu model contains network status, interface, addresses, and ID")
func menuModelContainsNetworkDetails() {
    let network = ZeroTierNetwork(
        id: "0123456789abcdef",
        name: "Office",
        status: "OK",
        type: "PRIVATE",
        interfaceName: "feth1",
        assignedAddresses: ["10.10.0.2/24", "fd00::2/64"]
    )

    let model = MenuModelBuilder.build(
        display: DisplayState(
            kind: .connected,
            title: "ZT ●",
            summary: "已连接 ZeroTier 网络"
        ),
        networks: [network],
        error: nil
    )

    #expect(model.summary == "已连接 ZeroTier 网络")
    #expect(model.networks.first?.id == "0123456789abcdef")
    #expect(model.networks.first?.title == "Office")
    #expect(model.networks.first?.details.contains("状态：OK") == true)
    #expect(model.networks.first?.details.contains("类型：PRIVATE · 接口：feth1") == true)
    #expect(model.networks.first?.details.contains("IP：10.10.0.2/24") == true)
    #expect(model.networks.first?.details.contains("IP：fd00::2/64") == true)
    #expect(model.networks.first?.details.contains("网络 ID：0123456789abcdef") == true)
}

@Test("Unnamed networks use their network ID as the menu title")
func unnamedNetworkUsesIDAsTitle() {
    let network = ZeroTierNetwork(
        id: "0123456789abcdef",
        name: "",
        status: "REQUESTING_CONFIGURATION",
        type: "PRIVATE",
        interfaceName: "",
        assignedAddresses: []
    )

    let model = MenuModelBuilder.build(
        display: DisplayState(kind: .idle, title: "ZT ○", summary: "在线"),
        networks: [network],
        error: "最近刷新失败"
    )

    #expect(model.networks.first?.title == "0123456789abcdef")
    #expect(model.networks.first?.details.contains("类型：PRIVATE") == true)
    #expect(model.networks.first?.details.contains(where: { $0.contains("接口：") }) == false)
    #expect(model.error == "最近刷新失败")
}
