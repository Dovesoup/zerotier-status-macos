import Foundation

public enum StatusEvaluator {
    public static func evaluate(
        status: ZeroTierStatus?,
        networks: [ZeroTierNetwork]
    ) -> DisplayState {
        guard let status, status.online else {
            return DisplayState(
                kind: .unavailable,
                title: "ZT ×",
                summary: "ZeroTier 不可用"
            )
        }

        if status.tcpFallbackActive {
            return DisplayState(
                kind: .fallback,
                title: "ZT ◐",
                summary: "TCP 回退连接中"
            )
        }

        if networks.contains(where: { isASCIIStatusOK($0.status) }) {
            return DisplayState(
                kind: .connected,
                title: "ZT ●",
                summary: "已连接 ZeroTier 网络"
            )
        }

        return DisplayState(
            kind: .idle,
            title: "ZT ○",
            summary: "在线，暂无网络连接"
        )
    }

    private static func isASCIIStatusOK(_ status: String) -> Bool {
        let bytes = Array(status.utf8)
        return bytes.count == 2
            && (bytes[0] == 79 || bytes[0] == 111)
            && (bytes[1] == 75 || bytes[1] == 107)
    }
}
