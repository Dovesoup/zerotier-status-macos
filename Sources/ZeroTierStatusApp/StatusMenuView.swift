import ServiceManagement
import SwiftUI

struct StatusMenuView: View {
    @ObservedObject var store: StatusStore

    var body: some View {
        Text(store.menuModel.summary)

        if let error = store.menuModel.error {
            Text("错误：\(error)")
        }

        Divider()

        if store.menuModel.networks.isEmpty {
            Text("未加入任何网络")
        } else {
            ForEach(store.menuModel.networks, id: \.id) { network in
                Menu(network.title) {
                    ForEach(network.details, id: \.self) { detail in
                        Text(detail)
                    }
                    Divider()
                    Button("复制网络 ID") {
                        store.copyNetworkID(network.id)
                    }
                }
            }
        }

        Divider()

        Button("加入网络…") {
            store.promptToJoinNetwork()
        }
        Button("立即刷新") {
            store.refresh()
        }

        Divider()

        Button("打开 ZeroTier Central") {
            store.openCentral()
        }
        Button("打开官方 ZeroTier") {
            store.openOfficialZeroTier()
        }

        loginControl

        Divider()

        Button("退出 ZeroTier 状态菜单") {
            store.quit()
        }
    }

    @ViewBuilder
    private var loginControl: some View {
        if store.loginStatus == .requiresApproval {
            Button("开机自动启动（待批准）") {
                store.openLoginApprovalSettings()
            }
        } else {
            Toggle(
                "开机自动启动",
                isOn: Binding(
                    get: { store.loginStatus == .enabled },
                    set: { store.setLoginEnabled($0) }
                )
            )
        }
    }
}
