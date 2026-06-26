import AppKit
import Combine
import ServiceManagement
import ZeroTierStatusCore

@MainActor
final class StatusStore: NSObject, ObservableObject {
    private enum RefreshOutcome: Sendable {
        case success(ZeroTierSnapshot)
        case failure(String)
    }

    private enum JoinOutcome: Sendable {
        case success
        case failure(String)
    }

    @Published private(set) var display = DisplayState(
        kind: .unavailable,
        title: "ZT …",
        summary: "正在读取 ZeroTier 状态"
    )
    @Published private(set) var menuModel = MenuModel(
        summary: "正在读取 ZeroTier 状态",
        networks: [],
        error: nil
    )
    @Published private(set) var loginStatus = SMAppService.mainApp.status

    private let service = ZeroTierService()
    private var timer: Timer?
    private var refreshInProgress = false
    private var lastStatus: ZeroTierStatus?
    private var lastNetworks: [ZeroTierNetwork] = []
    private var lastError: String?

    override init() {
        super.init()
        refresh()
        timer = Timer.scheduledTimer(
            timeInterval: 5,
            target: self,
            selector: #selector(timerFired),
            userInfo: nil,
            repeats: true
        )
    }

    @objc
    private func timerFired() {
        refresh()
    }

    func refresh() {
        guard !refreshInProgress else {
            return
        }

        refreshInProgress = true
        let service = service

        Task {
            let outcome = await Task.detached(priority: .utility) {
                do {
                    return RefreshOutcome.success(try service.fetchSnapshot())
                } catch {
                    return RefreshOutcome.failure(error.localizedDescription)
                }
            }.value

            refreshInProgress = false
            switch outcome {
            case .success(let snapshot):
                lastStatus = snapshot.status
                lastNetworks = snapshot.networks
                lastError = nil
            case .failure(let message):
                lastStatus = nil
                lastError = message
            }
            rebuildPublishedState()
        }
    }

    func copyNetworkID(_ networkID: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(networkID, forType: .string)
    }

    func promptToJoinNetwork() {
        NSApp.activate(ignoringOtherApps: true)

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        input.placeholderString = "16 位 Network ID"

        let alert = NSAlert()
        alert.messageText = "加入 ZeroTier 网络"
        alert.informativeText = "请输入 16 位十六进制 Network ID。"
        alert.accessoryView = input
        alert.addButton(withTitle: "加入")
        alert.addButton(withTitle: "取消")

        guard alert.runModal() == .alertFirstButtonReturn else {
            return
        }
        guard let normalized = NetworkIDValidator.normalize(input.stringValue) else {
            showAlert(
                title: "Network ID 无效",
                message: CommandError.invalidNetworkID.localizedDescription
            )
            return
        }

        let service = service
        Task {
            let outcome = await Task.detached(priority: .utility) {
                do {
                    try service.join(networkID: normalized)
                    return JoinOutcome.success
                } catch {
                    return JoinOutcome.failure(error.localizedDescription)
                }
            }.value

            switch outcome {
            case .success:
                showAlert(title: "已提交加入请求", message: normalized)
            case .failure(let message):
                showAlert(title: "加入网络失败", message: message)
            }
            refresh()
        }
    }

    func openCentral() {
        guard let url = URL(string: "https://my.zerotier.com/") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func openOfficialZeroTier() {
        let url = URL(fileURLWithPath: "/Applications/ZeroTier.app")
        guard FileManager.default.fileExists(atPath: url.path) else {
            showAlert(title: "找不到官方 ZeroTier", message: url.path)
            return
        }
        NSWorkspace.shared.open(url)
    }

    func setLoginEnabled(_ enabled: Bool) {
        let service = SMAppService.mainApp

        do {
            if enabled {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    try service.register()
                }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            showAlert(title: "无法更改开机启动", message: error.localizedDescription)
        }

        loginStatus = service.status
    }

    func openLoginApprovalSettings() {
        SMAppService.openSystemSettingsLoginItems()
        loginStatus = SMAppService.mainApp.status
    }

    func quit() {
        NSApp.terminate(nil)
    }

    private func rebuildPublishedState() {
        display = StatusEvaluator.evaluate(
            status: lastStatus,
            networks: lastNetworks
        )
        menuModel = MenuModelBuilder.build(
            display: display,
            networks: lastNetworks,
            error: lastError
        )
        loginStatus = SMAppService.mainApp.status
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}
