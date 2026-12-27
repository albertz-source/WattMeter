import SwiftUI
import AppKit
import WattMeterCore

// 2.0 起，卡片 / 明细行 / 状态胶囊 / 进度条 / 圆形按钮等统一放在 DetailComponents.swift；
// 这里只保留背景、配色、时间窗口选择器与图例等基础部件。

// MARK: - 渲染模式（离屏预览时替换毛玻璃背景）

public enum RenderSettings {
    /// 由 wattmeter-snapshot 在渲染前置为 true。
    /// NSVisualEffectView（毛玻璃）无法被 ImageRenderer 导出，预览时改用纯色底。
    public static var isPreviewing = false
}

// MARK: - 配色（参考 PowerLens 的深色强调色系）

public enum Palette {
    /// 主色：电源 / 正向数值
    public static let mint = Color(red: 0.43, green: 0.88, blue: 0.76)
    /// 电池放电 / 充电
    public static let amber = Color(red: 0.96, green: 0.76, blue: 0.45)
    /// 系统负载
    public static let blue = Color(red: 0.49, green: 0.69, blue: 0.98)
    /// 适配器 / 端口 / 次要强调
    public static let purple = Color(red: 0.73, green: 0.61, blue: 0.96)
    /// 充电绿
    public static let charge = Color(red: 0.43, green: 0.88, blue: 0.76)

    // 语义别名（图表和旧代码使用）
    public static let adapter = mint
    public static let battery = amber
    public static let muted = Color.white.opacity(0.45)
}

// MARK: - 深色毛玻璃背景

/// 采样窗口背后的系统材质；「降低透明度」等辅助功能设置仍由系统尊重。
public struct FrostedPanelBackground: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    public func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// 面板统一背景：毛玻璃（预览时纯色）+ 深色渐变叠加
public struct PanelBackground: View {
    public init() {}

    public var body: some View {
        ZStack {
            if RenderSettings.isPreviewing {
                Color(red: 0.09, green: 0.11, blue: 0.13)
            } else {
                FrostedPanelBackground()
            }
            LinearGradient(
                colors: [
                    Color(red: 0.115, green: 0.13, blue: 0.15).opacity(0.22),
                    Color(red: 0.075, green: 0.085, blue: 0.10).opacity(0.35),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .allowsHitTesting(false)
    }
}


// MARK: - 时间窗口选择（自定义分段控件，避免依赖 @State/@Binding）

public struct WindowOption: Identifiable {
    public let id: Double
    public let label: String

    public init(_ label: String, _ seconds: Double) {
        self.label = label
        self.id = seconds
    }
}

public struct WindowPicker: View {
    let options: [WindowOption]
    let selected: Double
    let onSelect: (Double) -> Void

    public init(options: [WindowOption], selected: Double, onSelect: @escaping (Double) -> Void) {
        self.options = options
        self.selected = selected
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 1) {
            ForEach(options) { option in
                Button {
                    onSelect(option.id)
                } label: {
                    Text(option.label)
                        .font(.system(size: 9, weight: .medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(selected == option.id ? Palette.mint.opacity(0.18) : Color.clear)
                        )
                        .foregroundStyle(selected == option.id ? Palette.mint : Color.white.opacity(0.55))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(.white.opacity(0.06))
        )
    }
}

// MARK: - 图例

public struct ChartLegend: View {
    let items: [(String, Color)]

    public init(items: [(String, Color)]) {
        self.items = items
    }

    public var body: some View {
        HStack(spacing: 10) {
            ForEach(items, id: \.0) { item in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(item.1)
                        .frame(width: 8, height: 8)
                    Text(item.0)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
    }
}


