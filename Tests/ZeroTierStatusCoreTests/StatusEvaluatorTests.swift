import Testing
import ZeroTierStatusCore

@Test("Missing status is unavailable")
func missingStatusIsUnavailable() {
    let state = StatusEvaluator.evaluate(status: nil, networks: [])

    #expect(state.kind == .unavailable)
    #expect(state.title == "ZT ×")
    #expect(state.summary == "ZeroTier 不可用")
}

@Test("Offline status is unavailable")
func offlineStatusIsUnavailable() {
    let status = ZeroTierStatus(
        online: false,
        tcpFallbackActive: true,
        version: "1.0"
    )

    let state = StatusEvaluator.evaluate(status: status, networks: [network(status: "OK")])

    #expect(state.kind == .unavailable)
    #expect(state.title == "ZT ×")
}

@Test("Online with no networks and no fallback is idle")
func onlineWithoutNetworksIsIdle() {
    let state = StatusEvaluator.evaluate(status: onlineStatus(), networks: [])

    #expect(state.kind == .idle)
    #expect(state.title == "ZT ○")
    #expect(state.summary == "在线，暂无网络连接")
}

@Test("Any network whose status is ASCII OK is connected")
func okNetworkIsConnected() {
    let state = StatusEvaluator.evaluate(
        status: onlineStatus(),
        networks: [network(status: "ACCESS_DENIED"), network(status: "oK")]
    )

    #expect(state.kind == .connected)
    #expect(state.title == "ZT ●")
    #expect(state.summary == "已连接 ZeroTier 网络")
}

@Test("Online with non-OK networks is idle")
func onlineWithOnlyNonOKNetworksIsIdle() {
    let state = StatusEvaluator.evaluate(
        status: onlineStatus(),
        networks: [network(status: "ACCESS_DENIED"), network(status: "NOT_FOUND")]
    )

    #expect(state.kind == .idle)
    #expect(state.title == "ZT ○")
}

@Test("Unicode lookalikes do not count as ASCII OK")
func unicodeLookalikeIsNotConnected() {
    let state = StatusEvaluator.evaluate(
        status: onlineStatus(),
        networks: [network(status: "OK")]
    )

    #expect(state.kind == .idle)
    #expect(state.title == "ZT ○")
}

@Test("TCP fallback takes visible precedence over connected networks")
func fallbackTakesPrecedence() {
    let status = ZeroTierStatus(
        online: true,
        tcpFallbackActive: true,
        version: "1.0"
    )

    let state = StatusEvaluator.evaluate(status: status, networks: [network(status: "OK")])

    #expect(state.kind == .fallback)
    #expect(state.title == "ZT ◐")
    #expect(state.summary == "TCP 回退连接中")
}

@Test("Display state has a public memberwise initializer")
func displayStateInitializerIsPublic() {
    let state = DisplayState(kind: .idle, title: "Title", summary: "Summary")

    #expect(state == DisplayState(kind: .idle, title: "Title", summary: "Summary"))
}

@Test(
    "Network ID normalization accepts exactly 16 hexadecimal characters",
    arguments: [
        ("0123456789abcdef", "0123456789abcdef"),
        (" ABCDEF0123456789 ", "abcdef0123456789"),
        ("\nABCDEF0123456789\t", "abcdef0123456789")
    ]
)
func validNetworkIDIsNormalized(input: String, expected: String) {
    #expect(NetworkIDValidator.normalize(input) == expected)
}

@Test(
    "Network ID normalization rejects invalid IDs",
    arguments: [
        "0123",
        "0123456789abcdeg",
        "0123456789abcdeé"
    ]
)
func invalidNetworkIDIsRejected(input: String) {
    #expect(NetworkIDValidator.normalize(input) == nil)
}

private func onlineStatus() -> ZeroTierStatus {
    ZeroTierStatus(
        online: true,
        tcpFallbackActive: false,
        version: "1.0"
    )
}

private func network(status: String) -> ZeroTierNetwork {
    ZeroTierNetwork(
        id: "0123456789abcdef",
        name: "Test",
        status: status,
        type: "PRIVATE",
        interfaceName: "zt0",
        assignedAddresses: ["10.0.0.1/24"]
    )
}
