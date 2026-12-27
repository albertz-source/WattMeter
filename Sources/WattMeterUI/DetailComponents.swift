import SwiftUI
import AppKit
import WattMeterCore

// MARK: - 设计系统（2.0 版 UI）
//
// 参考「详细参数」式布局：
//   卡片 = 图标 + 标题 + 右上角大号读数 / 状态徽章
//        + 视觉元素（迷你趋势图 / 进度条）
//        + 对齐的「标签 — 数值」明细行
// 全部卡片共用同一套间距、圆角与字号，保证信息密度高但不拥挤。

/// 应用信息（版本 / 构建号）：About、面板标题、主窗口共用
public enum AppInfo {
    /// 离屏预览工具（wattmeter-snapshot）没有 Info.plist，用这个兜底。
    /// 发版时与 Resources/Info.plist 同步。
    public static let fallbackVersion = "2.0.0"
    public static let fallbackBuild = "15"

    public static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? fallbackVersion
    }

    public static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            ?? fallbackBuild
    }

    public static var versionText: String { "v\(version)" }
}

/// 面板 UI 状态：是否展开「详细参数」（持久化到 UserDefaults）
public final class PanelUIState: ObservableObject {
    public static let shared = PanelUIState()

    private static let defaultsKey = "wattmeter.panel.detailsExpanded"

    /// 面板在「展开 / 收起详细参数」两种状态下的实测内容高度（wattmeter-snapshot 校准）。
    /// DashboardView 用它补齐较矮状态的底部留白，AppDelegate 用它设置弹窗高度。
    public static let expandedContentHeight: CGFloat = 918
    public static let collapsedContentHeight: CGFloat = 613

    @Published public var detailsExpanded: Bool {
        didSet {
            UserDefaults.standard.set(detailsExpanded, forKey: Self.defaultsKey)
        }
    }

    private init() {
        if UserDefaults.standard.object(forKey: Self.defaultsKey) != nil {
            detailsExpanded = UserDefaults.standard.bool(forKey: Self.defaultsKey)
        } else {
            detailsExpanded = true
        }
    }

    public func toggleDetails() {
        detailsExpanded.toggle()
    }
}

/// 表面色板：比旧版更轻、更柔和的卡片层次
public enum Surface {
    public static let card = Color.white.opacity(0.048)
    public static let cardStroke = Color.white.opacity(0.07)
    public static let inset = Color.white.opacity(0.038)
    public static let insetStroke = Color.white.opacity(0.055)
    public static let hairline = Color.white.opacity(0.07)
    public static let track = Color.white.opacity(0.09)
    public static let label = Color.white.opacity(0.42)
    public static let value = Color.white.opacity(0.86)
    public static let caption = Color.white.opacity(0.38)
}

/// 品牌标记：缩小版应用图标（薄荷绿圆 + 深色闪电），不依赖 App Bundle，离屏预览也能画
public struct AppMark: View {
    let size: CGFloat

    public init(size: CGFloat = 34) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(colors: [Palette.mint, Palette.mint.opacity(0.72)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            Image(systemName: "bolt.fill")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundStyle(Color(red: 0.06, green: 0.13, blue: 0.13))
                .offset(y: -size * 0.02)
        }
        .frame(width: size, height: size)
        .shadow(color: Palette.mint.opacity(0.22), radius: size * 0.22, y: size * 0.08)
        .accessibilityHidden(true)
    }
}

/// 版本徽章（如 v2.0.0）
public struct VersionChip: View {
    public init() {}
    public var body: some View {
        Text(AppInfo.versionText)
            .font(.system(size: 9, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.48))
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(Color.white.opacity(0.07)))
    }
}

// MARK: - 卡片

/// 统一的内容卡片：左侧图标 + 标题，右侧任意「头条」内容（大号读数 / 状态徽章 / 说明）
public struct DetailCard<Trailing: View, Content: View>: View {
    let icon: String?
    let tint: Color
    let title: String
    let subtitle: String?
    let padding: CGFloat
    let spacing: CGFloat
    let trailing: Trailing
    let content: Content

    public init(icon: String?,
                tint: Color = Palette.mint,
                title: String,
                subtitle: String? = nil,
                padding: CGFloat = 13,
                spacing: CGFloat = 9,
                @ViewBuilder trailing: () -> Trailing,
                @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.tint = tint
        self.title = title
        self.subtitle = subtitle
        self.padding = padding
        self.spacing = spacing
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            HStack(alignment: .center, spacing: 7) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 22, height: 22)
                        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 8.5))
                            .foregroundStyle(Surface.caption)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                trailing
            }
            content
        }
        .padding(padding)
        .background(Surface.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Surface.cardStroke, lineWidth: 0.7)
        )
    }
}

public extension DetailCard where Trailing == EmptyView {
    init(icon: String?,
         tint: Color = Palette.mint,
         title: String,
         subtitle: String? = nil,
         padding: CGFloat = 13,
         spacing: CGFloat = 9,
         @ViewBuilder content: () -> Content) {
        self.init(icon: icon, tint: tint, title: title, subtitle: subtitle,
                  padding: padding, spacing: spacing,
                  trailing: { EmptyView() }, content: content)
    }
}

// MARK: - 大号读数 / 状态徽章

/// 卡片右上角（或正文里）的大号读数，例如「14.8 W」「67%」
public struct BigValue: View {
    let value: String
    let unit: String?
    let tint: Color
    let size: CGFloat
    let weight: Font.Weight

    public init(_ value: String, unit: String? = nil,
                tint: Color = .white.opacity(0.95),
                size: CGFloat = 23, weight: Font.Weight = .semibold) {
        self.value = value
        self.unit = unit
        self.tint = tint
        self.size = size
        self.weight = weight
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value)
                .font(.system(size: size, weight: weight, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
            if let unit {
                Text(unit)
                    .font(.system(size: max(9, size * 0.42), weight: .medium))
                    .foregroundStyle(tint.opacity(0.5))
            }
        }
        .fixedSize()
    }
}

/// 状态徽章：胶囊 + 圆点 / 图标 + 文字
public struct StatusPill: View {
    let text: String
    let icon: String?
    let tint: Color
    let dot: Bool
    let filled: Bool

    public init(_ text: String, icon: String? = nil, tint: Color,
                dot: Bool = false, filled: Bool = false) {
        self.text = text
        self.icon = icon
        self.tint = tint
        self.dot = dot
        self.filled = filled
    }

    public var body: some View {
        HStack(spacing: 4) {
            if dot {
                Circle().fill(tint).frame(width: 5, height: 5)
            } else if let icon {
                Image(systemName: icon).font(.system(size: 8.5, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 9, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(
            Capsule().fill(filled ? tint.opacity(0.16) : tint.opacity(0.11))
        )
        .overlay(Capsule().stroke(tint.opacity(0.14), lineWidth: 0.5))
    }
}

// MARK: - 明细行（标签 — 数值）

/// 「标签在左、数值在右」的明细行。
/// 数值过长会自动换行并右对齐；可用 `icon` 在标签前加一个小图标（网络接口等）。
public struct DetailRow: View {
    let label: String
    let value: String
    let icon: String?
    let iconTint: Color
    let valueTint: Color?
    let bold: Bool
    let fontSize: CGFloat

    public init(_ label: String, _ value: String,
                icon: String? = nil,
                iconTint: Color = .white.opacity(0.5),
                valueTint: Color? = nil,
                bold: Bool = false,
                fontSize: CGFloat = 9.5) {
        self.label = label
        self.value = value
        self.icon = icon
        self.iconTint = iconTint
        self.valueTint = valueTint
        self.bold = bold
        self.fontSize = fontSize
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(iconTint)
                        .frame(width: 11, alignment: .center)
                }
                Text(label)
                    .font(.system(size: fontSize))
                    .foregroundStyle(Surface.label)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 6)

            Text(value)
                .font(.system(size: fontSize, weight: bold ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(valueTint ?? Surface.value)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
    }
}

/// 明细行之间的细分隔线
public struct DetailDivider: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(Surface.hairline).frame(height: 0.5)
    }
}

/// 一組明细行（按固定行距排布）
public struct DetailGroup<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    public init(spacing: CGFloat = 5.5, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
    }
}

// MARK: - 进度条

/// 细圆角进度条（电池电量 / 电源占比 / 内存 / SSD 健康）
public struct MiniBar: View {
    let value: Double?
    let tint: Color
    let height: CGFloat
    let track: Color

    public init(value: Double?, tint: Color, height: CGFloat = 6, track: Color = Surface.track) {
        self.value = value
        self.tint = tint
        self.height = height
        self.track = track
    }

    private var clamped: Double {
        guard let value, value.isFinite else { return 0 }
        return max(0, min(1, value))
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(LinearGradient(colors: [tint, tint.opacity(0.62)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(clamped > 0 ? height : 0, geo.size.width * clamped))
            }
            .frame(height: height)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - 折叠栏

/// 全宽「收起 / 展开详细参数」按钮（参考样式的折叠条）
public struct CollapseBar: View {
    let expanded: Bool
    let action: () -> Void

    public init(expanded: Bool, action: @escaping () -> Void) {
        self.expanded = expanded
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                Text(expanded ? L("收起详细参数") : L("展开详细参数"))
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.55))
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(Surface.inset, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Surface.insetStroke, lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 底部圆形操作按钮

/// 参考设计底部的圆形操作按钮（图标 + 下方说明文字）
public struct CircleActionButton: View {
    let icon: String
    let title: String
    let tint: Color
    let active: Bool
    let action: () -> Void

    public init(icon: String, title: String, tint: Color = Palette.mint,
                active: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.title = title
        self.tint = tint
        self.active = active
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 5) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(active ? tint : .white.opacity(0.72))
                    .frame(width: 38, height: 38)
                    .background(
                        Circle().fill(active ? tint.opacity(0.18) : Color.white.opacity(0.055))
                    )
                    .overlay(
                        Circle().stroke(active ? tint.opacity(0.34) : Color.white.opacity(0.07),
                                        lineWidth: 0.7)
                    )
            }
            .buttonStyle(.plain)
            Text(title)
                .font(.system(size: 8.5))
                .foregroundStyle(.white.opacity(0.45))
                .lineLimit(1)
        }
    }
}

// MARK: - 小工具

/// 「标题 + 值」的内联片段（用于卡片正文里的一行摘要，例如「电源 14.8 W (100%)」）
public struct InlineStat: View {
    let label: String
    let value: String
    let color: Color
    let valueColor: Color

    public init(_ label: String, _ value: String, color: Color, valueColor: Color = .white.opacity(0.9)) {
        self.label = label
        self.value = value
        self.color = color
        self.valueColor = valueColor
    }

    public var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(valueColor)
        }
        .lineLimit(1)
    }
}

// MARK: - 功率流向卡片

/// 流向图卡片：标题行 + 居中流向图。
/// 面板里卡片内宽 364pt（panel padding 4 + header padding 13）；
/// 主窗口可以用 `scale` 放大（例如 1.35 倍），文字与节点保持矢量清晰。
public struct FlowCard: View {
    let reading: PowerReading?
    let scale: CGFloat
    let cardPadding: CGFloat
    let headerPadding: CGFloat
    let subtitle: String?

    public init(reading: PowerReading?,
                scale: CGFloat = 1,
                cardPadding: CGFloat = 4,
                headerPadding: CGFloat = 13,
                subtitle: String? = nil) {
        self.reading = reading
        self.scale = scale
        self.cardPadding = cardPadding
        self.headerPadding = headerPadding
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 7) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Palette.mint)
                    .frame(width: 22, height: 22)
                    .background(Palette.mint.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(L("功率流向"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer(minLength: 6)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 8.5))
                        .foregroundStyle(Surface.caption)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, headerPadding)
            .padding(.top, headerPadding - 4)

            FlowDiagram(reading: reading)
                .scaleEffect(scale)
                .frame(width: 364 * scale, height: 180 * scale)
                .frame(maxWidth: .infinity)
        }
        .padding(.bottom, cardPadding)
        .background(Surface.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Surface.cardStroke, lineWidth: 0.7)
        )
    }
}
