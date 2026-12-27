import SwiftUI
import AppKit
import WattMeterCore

/// 关于窗口：版本、链接、致谢与诊断复制。
public struct AboutView: View {
    @ObservedObject private var l10n = Localization.shared
    @ObservedObject private var model = AboutModel()

    private let onClose: () -> Void

    public init(onClose: @escaping () -> Void = {}) {
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 14) {
            header
            infoCard
            linksCard
            creditsCard
            footer
        }
        .padding(20)
        .frame(width: 420)
        .background(PanelBackground())
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .foregroundStyle(.white.opacity(0.9))
    }

    // MARK: - 头部

    private var header: some View {
        VStack(spacing: 8) {
            AppMark(size: 68)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text("WattMeter")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                VersionChip()
            }
            Text(L("实时功率监视器") + " · Apple Silicon")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.48))
        }
        .padding(.top, 4)
    }

    // MARK: - 信息

    private var infoCard: some View {
        DetailCard(icon: "info.circle", tint: Palette.mint, title: L("关于 WattMeter")) {
            DetailGroup(spacing: 6) {
                DetailRow(L("版本"), "v\(AppInfo.version) (\(L("构建")) \(AppInfo.build))", fontSize: 11)
                DetailRow(L("系统要求"), L("macOS 13 及以上，Apple Silicon（M 系列）"), fontSize: 11)
                DetailRow(L("隐私"), L("数据仅在本机读取，不联网、不需要 root"), fontSize: 11)
            }
        }
    }

    // MARK: - 链接

    private var linksCard: some View {
        DetailCard(icon: "link", tint: Palette.blue, title: L("链接")) {
            VStack(spacing: 9) {
                linkRow(icon: "chevron.left.forwardslash.chevron.right",
                        title: L("GitHub 项目主页"),
                        subtitle: "github.com/albertz-source/WattMeter",
                        url: "https://github.com/albertz-source/WattMeter")
                DetailDivider()
                linkRow(icon: "doc.text.magnifyingglass",
                        title: L("问题反馈"),
                        subtitle: "github.com/albertz-source/WattMeter/issues",
                        url: "https://github.com/albertz-source/WattMeter/issues")
            }
        }
    }

    private func linkRow(icon: String, title: String, subtitle: String, url: String) -> some View {
        Button {
            if let u = URL(string: url) { NSWorkspace.shared.open(u) }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.blue)
                    .frame(width: 22, height: 22)
                    .background(Palette.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11, weight: .medium))
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 致谢

    private var creditsCard: some View {
        DetailCard(icon: "heart.fill", tint: Palette.purple, title: L("致谢")) {
            VStack(alignment: .leading, spacing: 6) {
                DetailRow(L("界面设计参考"), "PowerLens", fontSize: 11)
                DetailRow(L("IOReport 读取方案参考"), "mactop", fontSize: 11)
                DetailRow(L("详细参数版式参考"), "ErhaiStatus", fontSize: 11)
                Text(L("数据来自 AppleSMC 与 IOReport，读写均在本地完成。"))
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.35))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    // MARK: - 底部

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                let text = "WattMeter v\(AppInfo.version) (\(AppInfo.build))\n" + Diagnostics.battery()
                    + "\n\n" + Diagnostics.systemResources()
                    + "\n\n" + Diagnostics.disk()
                    + "\n\n" + Diagnostics.ssd()
                    + "\n\n" + Diagnostics.fans()
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(text, forType: .string)
                model.copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { model.copied = false }
            } label: {
                Label(model.copied ? L("已复制") : L("复制诊断信息"),
                      systemImage: model.copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Palette.mint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Palette.mint.opacity(0.12)))
            }
            .buttonStyle(.plain)

            Spacer()

            Button(L("关闭")) {
                onClose()
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white.opacity(0.6))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.white.opacity(0.06)))
        }
    }
}

/// About 窗口的轻量状态（避免依赖 @State，Command Line Tools 环境没有 SwiftUI 宏插件）
final class AboutModel: ObservableObject {
    @Published var copied = false
}
