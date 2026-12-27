import SwiftUI
import WattMeterCore
import WattMeterUI

/// 面板宿主状态：内容比屏幕高时自动切成可滚动视口，避免弹窗被菜单栏 / 屏幕底边裁掉。
final class PanelHostModel: ObservableObject {
    @Published var expanded: Bool = PanelUIState.shared.detailsExpanded
    @Published var viewportHeight: CGFloat = 900
    @Published var scrollable: Bool = false
}

/// 把 DashboardView 包一层：正常情况下直接显示；屏幕装不下时套 ScrollView。
struct PanelHostView: View {
    @ObservedObject var model: PanelHostModel
    let store: PowerStore
    let loginItem: LoginItemController
    let onOpenWindow: () -> Void
    let onShowAbout: () -> Void
    let onQuit: () -> Void

    var body: some View {
        let dashboard = DashboardView(
            store: store,
            loginItem: loginItem,
            onOpenWindow: onOpenWindow,
            onShowAbout: onShowAbout,
            onQuit: onQuit
        )

        if model.scrollable {
            ScrollView(.vertical, showsIndicators: false) {
                dashboard
            }
            .frame(width: 400, height: model.viewportHeight)
            .background(PanelBackground())
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(.dark)
        } else {
            dashboard
        }
    }
}
