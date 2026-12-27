import SwiftUI
import WattMeterCore

/// 菜单栏弹出面板（2.0「详细参数」版式）
///
/// 自上而下：身份区 → 整机功耗 / 电池两列 → 功率流向 → 外部供电 → 网络
/// → 硬件与系统 → 收起详细参数 → 四个圆形操作按钮。
/// 折叠时隐藏所有明细行、网络卡与硬件卡，只保留大号读数、状态胶囊、进度条与流向图。
public struct DashboardView: View {
    @ObservedObject private var store: PowerStore
    @ObservedObject private var loginItem: LoginItemController
    @ObservedObject private var l10n = Localization.shared
    @ObservedObject private var ui = PanelUIState.shared
    private let onOpenWindow: () -> Void
    private let onShowAbout: () -> Void
    private let onQuit: () -> Void

    public init(store: PowerStore,
                loginItem: LoginItemController = LoginItemController(),
                onOpenWindow: @escaping () -> Void = {},
                onShowAbout: @escaping () -> Void = {},
                onQuit: @escaping () -> Void = {}) {
        self.store = store
        self.loginItem = loginItem
        self.onOpenWindow = onOpenWindow
        self.onShowAbout = onShowAbout
        self.onQuit = onQuit
    }

    private var latest: PowerReading? { store.latest }
    private var samples: [PowerReading] { store.readings(in: store.windowSeconds) }
    private var hasBattery: Bool { latest?.hasBattery ?? false }
    private var onAC: Bool { latest?.onAC ?? false }
    private var expanded: Bool { ui.detailsExpanded }

    private let cardPadding: CGFloat = 9
    private let cardSpacing: CGFloat = 5
    private let rowSpacing: CGFloat = 3

    public var body: some View {
        VStack(alignment: .leading, spacing: 5.5) {
            header
            summaryRow
            FlowCard(reading: latest, scale: 0.9, subtitle: L("供电源 → 整机 → 负载"))
            supplyCard
            if expanded {
                networkCard
                hardwareCard
            }
            CollapseBar(expanded: expanded) { ui.toggleDetails() }
            footer
        }
        .padding(14)
        .frame(width: 400)
        .background(PanelBackground())
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .foregroundStyle(.white.opacity(0.9))
    }

    // MARK: - 顶部身份区

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            AppMark(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("WattMeter")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                    VersionChip()
                }
                Text(L("macOS 功率监视器") + " · " + L("每 1 秒读取"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Button(action: onShowAbout) {
                Image(systemName: "info.circle")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.055)))
                    .overlay(Circle().stroke(Color.white.opacity(0.07), lineWidth: 0.6))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(L("关于 WattMeter"))
        }
    }

    // MARK: - 第一行：整机功耗 / 电池（等宽、等高）

    private var summaryRow: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 0) {
            GridRow {
                systemCard
                batteryCard
            }
        }
    }

    private var systemCard: some View {
        DetailCard(icon: "bolt.fill", tint: Palette.mint, title: L("整机功耗"),
                   padding: cardPadding, spacing: cardSpacing) {
            HStack(alignment: .center, spacing: 5) {
                powerValue(latest?.totalW)
                Spacer(minLength: 2)
                pill(sourceState)
            }
            TrendSparkline(readings: samples, height: 32)
            if expanded {
                DetailGroup(spacing: rowSpacing) {
                    DetailRow(L("峰值") + " / " + L("平均"),
                              PowerFormat.watts(store.peakW) + " / " + PowerFormat.wattsWithUnit(store.averageW))
                    DetailRow(L("累计"), String(format: "%.2f", store.sessionEnergyWh) + " Wh")
                    shareRow
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var shareRow: some View {
        if let r = latest {
            if r.hasBattery {
                DetailRow(L("电源 / 电池"),
                          percent(r.adapterShare) + "% / " + percent(r.batteryShare) + "%")
            } else {
                DetailRow(L("电源占比"), percent(r.adapterShare) + "%")
            }
        }
    }

    @ViewBuilder
    private var batteryCard: some View {
        DetailCard(icon: "battery.100percent", tint: Palette.amber, title: L("电池"),
                   padding: cardPadding, spacing: cardSpacing) {
            if let r = latest {
                if r.hasBattery {
                    HStack(alignment: .center, spacing: 5) {
                        BigValue(percentText(r.batteryPercent),
                                 unit: r.batteryPercent == nil ? nil : "%",
                                 size: 22)
                        Spacer(minLength: 2)
                        pill(batteryState)
                    }
                    MiniBar(value: (r.batteryPercent ?? 0) / 100,
                            tint: r.isCharging ? Palette.mint : Palette.amber,
                            height: 6)
                    if expanded {
                        Spacer(minLength: 2)
                        DetailGroup(spacing: rowSpacing) {
                            if let power = r.batteryPowerW {
                                DetailRow(L("净功率"), signedPower(power), valueTint: batteryPowerTint(power))
                            }
                            if r.hasBatteryHealth {
                                DetailRow(L("健康度"), r.batteryHealthText)
                            }
                            if let cycles = r.batteryCycleCount {
                                DetailRow(L("循环次数"), "\(cycles)")
                            }
                            if r.batteryCapacityText != "—" {
                                DetailRow(L("容量"), r.batteryCapacityText)
                            }
                            if let minutes = r.timeRemainingMinutes, minutes > 0 {
                                DetailRow(L("剩余时间"), localizedTimeRemaining(minutes))
                            }
                        }
                    } else {
                        Spacer(minLength: 2)
                        if !batterySummary.isEmpty {
                            Text(batterySummary)
                                .font(.system(size: 9))
                                .foregroundStyle(Surface.caption)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                    }
                } else {
                    noBatteryBlock
                }
            } else {
                waitingBlock
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 无内置电池（Mac mini / Studio）：不堆「—」，用空状态说明代替
    private var noBatteryBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Image(systemName: "battery.0percent")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.32))
                StatusPill(L("无内置电池"), tint: .white.opacity(0.62), dot: true)
                Spacer(minLength: 0)
            }
            MiniBar(value: nil, tint: Palette.amber, height: 6)
            Text(L("本机由外部电源直接供电，无电池充放电数据"))
                .font(.system(size: 9.5))
                .foregroundStyle(Surface.caption)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    /// 折叠时电池卡的摘要行（净功率 / 剩余时间 / 健康度）
    private var batterySummary: String {
        guard let r = latest, r.hasBattery else { return "" }
        if let minutes = r.timeRemainingMinutes, minutes > 0, !r.onAC {
            return L("剩余时间") + " " + localizedTimeRemaining(minutes)
        }
        if let power = r.batteryPowerW, abs(power) >= 0.05 {
            return L("净功率") + " " + signedPower(power)
        }
        if r.hasBatteryHealth {
            return L("健康度") + " " + r.batteryHealthText
        }
        return ""
    }

    private var waitingBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                StatusPill(L("等待数据"), tint: Palette.muted, dot: true)
                Spacer(minLength: 0)
            }
            MiniBar(value: nil, tint: Palette.amber, height: 6)
            Text(L("正在读取功率…"))
                .font(.system(size: 9.5))
                .foregroundStyle(Surface.caption)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: - 外部供电

    private var supplyCard: some View {
        DetailCard(icon: "powerplug.fill", tint: Palette.mint, title: L("外部供电"),
                   padding: cardPadding, spacing: cardSpacing, trailing: { adapterTrailing }) {
            HStack(alignment: .center, spacing: 5) {
                powerValue(adapterInputW)
                Spacer(minLength: 2)
                pill(supplyState)
            }
            supplySplit
            if expanded { supplyRows }
        }
    }

    @ViewBuilder
    private var adapterTrailing: some View {
        if onAC, !adapterPillText.isEmpty {
            StatusPill(adapterPillText, icon: "bolt.fill", tint: Palette.mint)
        }
    }

    /// 适配器胶囊：优先显示适配器名称（含额定功率），名称缺失时退回「65 W」
    private var adapterPillText: String {
        if let name = latest?.adapterName, !name.isEmpty {
            return name.count > 26 ? String(name.prefix(25)) + "…" : name
        }
        if let rated = latest?.adapterRatedW, rated > 0 {
            return String(format: "%.0f W", rated)
        }
        return ""
    }

    private var adapterInputW: Double? {
        guard let r = latest else { return nil }
        if r.onAC { return r.adapterInputW }
        return 0
    }

    private var supplySplit: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                InlineStat(L("电源"), splitAdapterText, color: Palette.mint)
                Spacer(minLength: 4)
                if hasBattery {
                    InlineStat(L("电池"), splitBatteryText, color: Palette.amber)
                }
            }
            if latest == nil {
                MiniBar(value: nil, tint: Palette.mint, height: 5)
            } else {
                SupplySplitBar(adapterShare: latest?.adapterShare ?? 0)
            }
        }
    }

    private var splitAdapterText: String {
        guard let r = latest else { return "—" }
        return PowerFormat.wattsWithUnit(r.adapterToLoadW) + " (" + percent(r.adapterShare) + "%)"
    }

    private var splitBatteryText: String {
        guard let r = latest else { return "—" }
        return PowerFormat.wattsWithUnit(r.batteryToLoadW) + " (" + percent(r.batteryShare) + "%)"
    }

    /// 外部供电明细：接电时 = 输入 / 墙插估算（含损耗）；未接电源时无明细行。
    /// 电池净功率在「电池」卡里；没有数据的行直接隐藏，不堆「—」。
    @ViewBuilder
    private var supplyRows: some View {
        if let r = latest, r.onAC {
            let hasRails = r.inputRailsText != nil
            let hasWall = r.wallPowerW != nil
            if hasRails || hasWall {
                DetailGroup(spacing: rowSpacing) {
                    if let rails = r.inputRailsText {
                        DetailRow(L("输入"), rails)
                    }
                    if let wall = r.wallPowerW {
                        DetailRow(L("墙插估算"), wallWithLossText(wall: wall, loss: r.adapterLossW))
                    }
                }
            }
        }
    }

    private func wallWithLossText(wall: Double, loss: Double?) -> String {
        let wallText = PowerFormat.wattsWithUnit(wall)
        guard let loss, loss.isFinite, loss > 0 else { return wallText }
        return wallText + " · " + L("损耗") + " " + PowerFormat.wattsWithUnit(loss, digits: 2)
    }

    // MARK: - 网络

    private var networkCard: some View {
        DetailCard(icon: "wifi", tint: Palette.blue, title: L("网络"),
                   padding: cardPadding, spacing: cardSpacing, trailing: { networkTrailing }) {
            if let r = latest {
                if r.networkInterfaces.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.slash")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.32))
                        Text(L("无网络连接"))
                            .font(.system(size: 9.5))
                            .foregroundStyle(Surface.caption)
                        Spacer(minLength: 0)
                    }
                } else {
                    DetailGroup(spacing: rowSpacing) {
                        ForEach(r.networkInterfaces) { iface in
                            DetailRow(iface.name, interfaceValue(iface),
                                      icon: iface.icon,
                                      iconTint: iface.isWiFi ? Palette.blue : Palette.mint,
                                      fontSize: 9)
                        }
                        if r.hasNetwork {
                            DetailDivider().padding(.vertical, 1)
                            DetailRow(L("开机以来"),
                                      "↓ " + r.netInTotalText + " · ↑ " + r.netOutTotalText,
                                      fontSize: 9)
                        }
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Text(L("等待数据"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(Surface.caption)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    @ViewBuilder
    private var networkTrailing: some View {
        if let r = latest, r.hasNetwork {
            Text("↓ " + r.netInText + " · ↑ " + r.netOutText)
                .font(.system(size: 8.5))
                .monospacedDigit()
                .foregroundStyle(Surface.caption)
                .lineLimit(1)
        }
    }

    private func interfaceValue(_ iface: NetworkInterface) -> String {
        var parts: [String] = []
        if iface.linkText != "—" { parts.append(iface.linkText) }
        parts.append("↓ " + iface.inText)
        parts.append("↑ " + iface.outText)
        return parts.joined(separator: " · ")
    }

    // MARK: - 硬件与系统

    private var hardwareCard: some View {
        DetailCard(icon: "cpu", tint: Palette.purple, title: L("硬件与系统"),
                   padding: cardPadding, spacing: cardSpacing) {
            if let r = latest {
                DetailGroup(spacing: 2.5) {
                    DetailRow(L("芯片"), r.chipAndModelText, fontSize: 9)
                    if let memory = memoryRowText(r) {
                        DetailRow(L("内存"), memory, fontSize: 9)
                    }
                    if let ssd = ssdRowText(r) {
                        DetailRow(L("存储"), ssd, fontSize: 9)
                    }
                    if let disk = diskRowText(r) {
                        DetailRow(L("磁盘"), disk, fontSize: 9)
                    }
                    if let external = externalRowText(r) {
                        DetailRow(L("外接"), external, fontSize: 9)
                    }
                    if let network = networkRowText(r) {
                        DetailRow(L("网络"), network, fontSize: 9)
                    }
                    if let temps = temperatureRowText(r) {
                        DetailRow(L("温度"), temps, fontSize: 9)
                    }
                    if let fan = fanRowText(r) {
                        DetailRow(L("风扇"), fan, fontSize: 9)
                    }
                    if let system = systemRowText(r) {
                        DetailRow(L("系统与运行"), system, fontSize: 9)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Text(L("等待数据"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(Surface.caption)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func memoryRowText(_ r: PowerReading) -> String? {
        guard r.memoryUsedShare != nil else { return nil }
        var parts = [r.memoryUsedPercentText + " · " + r.memoryText]
        if let swap = r.swapText {
            parts.append(L("交换") + " " + swap)
        }
        return parts.joined(separator: " · ")
    }

    private func ssdRowText(_ r: PowerReading) -> String? {
        guard r.hasSSDSmart else { return nil }
        var parts: [String] = []
        if r.ssdHealthPercent != nil {
            parts.append(L("健康") + " " + r.ssdHealthText)
        }
        if r.ssdWriteBytesTotal != nil {
            parts.append(L("写入") + " " + r.ssdWriteTotalText)
        }
        if r.ssdReadBytesTotal != nil {
            parts.append(L("读取") + " " + r.ssdReadTotalText)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// 启动卷：可用 / 总量 + 该盘实时读写
    private func diskRowText(_ r: PowerReading) -> String? {
        let boot = r.bootVolume
        let free = boot?.freeBytes ?? r.diskFreeBytes
        let total = boot?.totalBytes ?? r.diskTotalBytes
        guard let free else { return nil }
        var parts: [String] = []
        if let total, total > 0 {
            parts.append(capFirst(L("可用")) + " " + ByteFormat.size(free) + " / " + ByteFormat.size(total))
        } else {
            parts.append(capFirst(L("可用")) + " " + ByteFormat.size(free))
        }
        let read = boot?.readBytesPerSec ?? r.diskReadBytesPerSec
        let write = boot?.writeBytesPerSec ?? r.diskWriteBytesPerSec
        if read != nil { parts.append(L("读取") + " " + ByteFormat.rate(read)) }
        if write != nil { parts.append(L("写入") + " " + ByteFormat.rate(write)) }
        return parts.joined(separator: " · ")
    }

    /// 外接 USB / Thunderbolt 盘：每块盘的卷名 + 可用空间
    private func externalRowText(_ r: PowerReading) -> String? {
        guard !r.externalVolumes.isEmpty else { return nil }
        return r.externalVolumes
            .map { "\($0.name) \($0.freeText) \(L("可用"))" }
            .joined(separator: " · ")
    }

    /// 网络挂载卷：卷名 + 可用空间 + 协议
    private func networkRowText(_ r: PowerReading) -> String? {
        guard !r.networkVolumes.isEmpty else { return nil }
        return r.networkVolumes
            .map { "\($0.name) \($0.freeText) \(L("可用")) · \($0.fileSystem)" }
            .joined(separator: " · ")
    }

    private func temperatureRowText(_ r: PowerReading) -> String? {
        let items: [(String, Double?)] = [
            ("CPU", r.cpuTempC), ("GPU", r.gpuTempC), ("SSD", r.ssdTempC),
            (L("电池"), r.batteryTempC),
        ]
        let parts = items.compactMap { name, value in
            value.map { "\(name) \(String(format: "%.0f°", $0))" }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func fanRowText(_ r: PowerReading) -> String? {
        guard let rpm = r.fanRPM, rpm.isFinite else { return nil }
        var parts: [String] = [String(format: "%.0f RPM", rpm)]
        if r.fanStopped { parts.append(L("已停转")) }
        if let count = r.fanCount, count > 1 {
            parts.append("\(count) " + L("个"))
        }
        if let min = r.fanMinRPM, let max = r.fanMaxRPM {
            parts.append(String(format: "%.0f–%.0f RPM", min, max))
        }
        return parts.joined(separator: " · ")
    }

    /// 「系统与运行」合并行：macOS 版本 + 开机时长
    private func systemRowText(_ r: PowerReading) -> String? {
        var parts: [String] = []
        if let os = r.osVersion, !os.isEmpty {
            parts.append(os)
        }
        if r.uptimeSeconds != nil, r.uptimeText != "—" {
            parts.append(r.uptimeText)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - 状态

    /// 胶囊文案与颜色
    private struct PillInfo {
        let text: String
        let tint: Color
    }

    private func pill(_ info: PillInfo) -> some View {
        StatusPill(info.text, tint: info.tint, dot: true)
    }

    /// 整机功耗卡：整体供电状态（充电中 / 混合供电中 / 已接电源 / 电池供电中）
    private var sourceState: PillInfo {
        guard let r = latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if r.isHybrid { return PillInfo(text: L("混合供电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        if r.onAC { return PillInfo(text: L("已接电源"), tint: Palette.mint) }
        return PillInfo(text: L("电池供电中"), tint: Palette.amber)
    }

    /// 电池卡：电池自身在做什么
    private var batteryState: PillInfo {
        guard let r = latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if r.isHybrid { return PillInfo(text: L("放电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        if r.isCharged { return PillInfo(text: L("已充满"), tint: Palette.mint) }
        if r.onAC { return PillInfo(text: L("外接电源"), tint: Palette.mint) }
        return PillInfo(text: L("放电中"), tint: Palette.amber)
    }

    /// 外部供电卡：适配器 / 混合 / 未接电源
    private var supplyState: PillInfo {
        guard let r = latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if !r.onAC { return PillInfo(text: L("未接电源"), tint: Palette.amber) }
        if r.isHybrid { return PillInfo(text: L("混合供电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        return PillInfo(text: L("已接电源"), tint: Palette.mint)
    }

    // MARK: - 底部操作栏

    private var footer: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                CircleActionButton(icon: "macwindow", title: L("完整窗口"),
                                   tint: Palette.mint, active: true) {
                    onOpenWindow()
                }
                .frame(maxWidth: .infinity)
                .help(L("打开主窗口"))

                CircleActionButton(icon: loginIcon, title: loginTitle,
                                   tint: loginItem.requiresApproval ? Palette.amber : Palette.mint,
                                   active: loginItem.enabled || loginItem.requiresApproval) {
                    if loginItem.requiresApproval {
                        loginItem.openSystemSettings()
                    } else {
                        loginItem.toggle()
                    }
                }
                .frame(maxWidth: .infinity)
                .help(L("登录时自动启动 WattMeter · ") + L(loginItem.statusDescription))

                CircleActionButton(icon: "globe",
                                   title: l10n.language == .zh ? "EN" : "中",
                                   tint: Palette.blue, active: false) {
                    l10n.toggle()
                }
                .frame(maxWidth: .infinity)
                .help(L("关于语言"))

                CircleActionButton(icon: "power", title: L("退出"),
                                   tint: Palette.amber, active: false) {
                    onQuit()
                }
                .frame(maxWidth: .infinity)
                .help(L("退出 WattMeter"))
            }

            // 折叠时用一行小字保留峰值 / 累计，展开时这两项已在「整机功耗」卡里
            if !expanded {
                Text(L("峰值") + " " + PowerFormat.wattsWithUnit(store.peakW)
                     + " · " + L("累计") + " " + String(format: "%.2f", store.sessionEnergyWh) + " Wh"
                     + " · " + L("数据仅在本机读取"))
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.32))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var loginIcon: String {
        if loginItem.requiresApproval { return "exclamationmark.circle" }
        return loginItem.enabled ? "checkmark.circle.fill" : "power.circle"
    }

    private var loginTitle: String {
        loginItem.requiresApproval ? L("待批准") : L("开机启动")
    }

    // MARK: - 小工具

    /// 大号功率读数（缺数据时不显示「— W」）
    private func powerValue(_ value: Double?, size: CGFloat = 22) -> some View {
        let text = PowerFormat.watts(value)
        return BigValue(text, unit: text == "—" ? nil : "W", size: size)
    }

    private func percent(_ share: Double) -> String {
        String(format: "%.0f", max(0, min(1, share)) * 100)
    }

    private func signedPower(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        if abs(value) < 0.05 { return "0.0 W" }
        return String(format: "%+.1f W", value)
    }

    private func batteryPowerTint(_ value: Double?) -> Color {
        guard let value, value.isFinite else { return Surface.value }
        if value > 0.05 { return Palette.mint }
        if value < -0.05 { return Palette.amber }
        return Surface.value
    }

    private func capFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return String(first).uppercased() + value.dropFirst()
    }
}

/// 电源 / 电池占比条：薄荷 = 适配器供给负载，琥珀 = 电池供给负载。
private struct SupplySplitBar: View {
    let adapterShare: Double

    private var clamped: Double {
        guard adapterShare.isFinite else { return 0 }
        return max(0, min(1, adapterShare))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(
                    LinearGradient(colors: [Palette.amber, Palette.amber.opacity(0.62)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                Capsule().fill(
                    LinearGradient(colors: [Palette.mint, Palette.mint.opacity(0.62)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .frame(width: max(clamped > 0 ? 5 : 0, geo.size.width * clamped))
            }
            .frame(height: 5)
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

// MARK: - 格式化辅助

public func percentText(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return String(format: "%.0f", value)
}
