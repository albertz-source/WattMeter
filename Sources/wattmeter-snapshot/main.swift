import AppKit
import SwiftUI
import WattMeterCore
import WattMeterUI

// wattmeter-snapshot：不依赖屏幕录制权限，把界面离屏渲染成 PNG。
// 用法：wattmeter-snapshot --out preview.png [--width 380] [--scale 2]

var outPath: String?
var width: CGFloat = 380
var scale: CGFloat = 2
var viewName = "dashboard"
var stateName = "auto"
var langName: String?
var collapsedDetails = false

var index = 1
while index < CommandLine.arguments.count {
    let arg = CommandLine.arguments[index]
    switch arg {
    case "--out":
        index += 1
        if index < CommandLine.arguments.count { outPath = CommandLine.arguments[index] }
    case "--width":
        index += 1
        if index < CommandLine.arguments.count, let v = Double(CommandLine.arguments[index]) {
            width = CGFloat(v)
        }
    case "--scale":
        index += 1
        if index < CommandLine.arguments.count, let v = Double(CommandLine.arguments[index]) {
            scale = CGFloat(v)
        }
    case "--view":
        index += 1
        if index < CommandLine.arguments.count { viewName = CommandLine.arguments[index] }
    case "--state":
        index += 1
        if index < CommandLine.arguments.count { stateName = CommandLine.arguments[index] }
    case "--lang":
        index += 1
        if index < CommandLine.arguments.count { langName = CommandLine.arguments[index] }
    case "--collapsed":
        collapsedDetails = true
    default:
        break
    }
    index += 1
}

guard let outPath else {
    print("用法: wattmeter-snapshot --out preview.png [--width 380] [--scale 2]")
    exit(2)
}

// 顶层代码运行在主线程上，这里显式进入 MainActor 以满足 SwiftUI 的隔离要求。
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    RenderSettings.isPreviewing = true
    // 每次渲染都显式设置展开 / 收起，避免上一次 --collapsed 通过 UserDefaults 残留
    PanelUIState.shared.detailsExpanded = !collapsedDetails
    if let langName {
        // 接受 zh / zh-Hans / zh-CN 与 en / en-US；AppLanguage 的 rawValue 是 "zh-Hans" / "en"
        let parsed: AppLanguage?
        switch langName.lowercased() {
        case "zh", "zh-hans", "zh-cn", "zh_cn": parsed = .zh
        case "en", "en-us", "en_us": parsed = .en
        default: parsed = AppLanguage(rawValue: langName)
        }
        if let parsed {
            Localization.shared.setLanguage(parsed)
        } else {
            print("未知语言：\(langName)（可用：zh / en）")
            exit(2)
        }
    }

    let store = PowerStore()
    let endPhase: Double?
    var includeBattery = true
    var includeRemovableStorage = true
    switch stateName {
    case "battery":  endPhase = 30   // 电池放电
    case "charging": endPhase = 70   // 接电源 + 充电
    case "ac":       endPhase = 90   // 接电源 + 已充满
    case "hybrid":   endPhase = 50   // 45W 适配器 + 高负载 → 电池补足
    case "nochip":   endPhase = 90   // 预览「拿不到芯片分项」时的布局
    case "desktop":  endPhase = 90; includeBattery = false   // 无电池台式机
    case "internal": endPhase = 70; includeRemovableStorage = false   // 只有启动卷（无外接盘 / 网络卷）
    default:         endPhase = nil
    }
    store.loadPreview(samples: DemoGenerator.history(seconds: 300, endPhase: endPhase,
                                                     includeChips: stateName != "nochip",
                                                     includeBattery: includeBattery,
                                                     includeRemovableStorage: includeRemovableStorage))

    let content: AnyView
    if viewName == "main" {
        content = AnyView(MainWindowView(store: store, scrollable: false).frame(width: width))
    } else if viewName == "about" {
        content = AnyView(AboutView())
    } else if viewName == "flow" {
        content = AnyView(
            FlowDiagram(reading: store.latest)
                .frame(width: 364, height: 180)
                .background(Color(red: 0.09, green: 0.11, blue: 0.13))
        )
    } else {
        content = AnyView(DashboardView(store: store).frame(width: width))
    }
    let renderer = ImageRenderer(content: content)
    renderer.scale = scale
    renderer.proposedSize = ProposedViewSize(width: width, height: nil)

    guard let cgImage = renderer.cgImage else {
        print("渲染失败：ImageRenderer 没有产生图像")
        exit(3)
    }

    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        print("PNG 编码失败")
        exit(4)
    }

    do {
        try data.write(to: URL(fileURLWithPath: outPath))
        print("已生成 \(outPath)（\(cgImage.width)×\(cgImage.height)）")
    } catch {
        print("写入失败：\(error.localizedDescription)")
        exit(5)
    }
}
