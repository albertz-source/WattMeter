import SwiftUI
import WattMeterCore
import WattMeterUI

/// 面板宿主状态：
///   - 把 DashboardView 的实测内容高度回报给 AppDelegate，弹窗高度按内容自适应
///     （外接 USB 盘 / 网络卷有无、展开 / 收起详细参数，都会改变高度）
///   - 内容比屏幕可用高度还高时，自动切成可滚动视口，避免被菜单栏 / 屏幕底边裁掉
final class PanelHostModel: ObservableObject {
    @Published var expanded: Bool = PanelUIState.shared.detailsExpanded
    @Published var viewportHeight: CGFloat = 918
    @Published var scrollable: Bool = false
    @Published var contentHeight: CGFloat = 0

    func reportContentHeight(_ height: CGFloat) {
        guard height > 0 else { return }
        guard abs(height - contentHeight) > 0.25 else { return }
        contentHeight = height
    }
}

/// 用 preference 量出 SwiftUI 内容的真实高度（不依赖固定常量）
private struct PanelContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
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
        // 高度取内容的理想高度（不被弹窗当前高度拉伸），这样收起 / 展开、插拔磁盘后都能测到真实高度
        .fixedSize(horizontal: false, vertical: true)
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: PanelContentHeightKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(PanelContentHeightKey.self) { height in
            model.reportContentHeight(height)
        }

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
