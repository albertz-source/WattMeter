import SwiftUI
import WattMeterCore

/// 主窗口 2.0：详细参数式双栏仪表盘。
///
/// 左列（自适应宽度）：整机功耗 / 电池摘要 → 功率流向 → 功率来源随时间变化 → 整机功耗 / 电池净功率；
/// 右列（300pt 侧栏）：外部供电 → 网络 → 硬件与系统 → 存储（SSD SMART + 磁盘）。
/// 卡片、明细行、状态胶囊与面板共用 `DetailComponents` 设计系统。
public struct MainWindowView: View {
    @ObservedObject private var store: PowerStore
    @ObservedObject private var l10n = Localization.shared
    /// 窗口里使用可滚动容器；离屏预览时关闭（ScrollView 无法被 ImageRenderer 渲染）
    private let scrollable: Bool
    private let onShowAbout: () -> Void

    // 窗口卡片比面板略松一点：同样的 12pt 圆角卡片 + 8pt 内容间距 + 4.5pt 行距
    private let cardPadding: CGFloat = 12
    private let cardSpacing: CGFloat = 8
    private let rowSpacing: CGFloat = 4.5
    /// 两列摘要卡的公共最小高度（保证并排卡片等高）
    private let summaryMinHeight: CGFloat = 210

    public init(store: PowerStore, scrollable: Bool = false,
                onShowAbout: @escaping () -> Void = {}) {
        self.store = store
        self.scrollable = scrollable
        self.onShowAbout = onShowAbout
    }

    // MARK: - Body

    @ViewBuilder
    public var body: some View {
        if scrollable {
            ScrollView(.vertical, showsIndicators: false) {
                content
                    .padding(16)
                    .frame(minWidth: 980)
            }
            .background(PanelBackground())
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(.dark)
            .foregroundStyle(.white.opacity(0.9))
        } else {
            content
                .padding(16)
                .frame(minWidth: 980)
                .background(PanelBackground())
                .environment(\.colorScheme, .dark)
                .preferredColorScheme(.dark)
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 9) {
            header

            HStack(alignment: .top, spacing: 14) {
                leftColumn
                sidebar
                    .frame(width: 300)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            AppMark(size: 38)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("WattMeter")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                    VersionChip()
                }
                Text(L("macOS 功率监视器") + " · " + L("每 1 秒读取") + " · " + L(store.statusMessage))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            StatusPill(systemState.text, tint: systemState.tint, dot: true, filled: true)

            BigValue(PowerFormat.watts(store.latest?.totalW), unit: "W", size: 36, weight: .light)
                .padding(.leading, 2)

            Button {
                onShowAbout()
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.48))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.045)))
                    .overlay(Circle().stroke(Color.white.opacity(0.07), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .help(L("关于 WattMeter"))
        }
    }

    // MARK: - 左列

    private var leftColumn: some View {
        VStack(spacing: 9) {
            HStack(alignment: .top, spacing: 12) {
                totalCard
                batteryCard
            }
            flowCard
            sourceChartCard
            powerChartCard
        }
        .frame(maxWidth: .infinity)
    }

    /// 整机功耗卡：大号读数 + 迷你趋势 + 峰值 / 平均 / 累计 / 来源占比
    private var totalCard: some View {
        DetailCard(icon: "bolt.fill", tint: Palette.mint, title: L("整机功耗"),
                   padding: cardPadding, spacing: cardSpacing) {
            VStack(alignment: .leading, spacing: cardSpacing) {
                HStack(alignment: .center, spacing: 8) {
                    BigValue(PowerFormat.watts(store.latest?.totalW), unit: "W", size: 27, weight: .light)
                    Spacer(minLength: 6)
                    StatusPill(systemState.text, tint: systemState.tint, dot: true, filled: true)
                }

                TrendSparkline(readings: samples, height: 38)

                DetailGroup(spacing: rowSpacing) {
                    DetailRow(L("峰值"), PowerFormat.wattsWithUnit(store.peakW))
                    DetailRow(L("平均"), PowerFormat.wattsWithUnit(store.averageW))
                    DetailRow(L("累计"), String(format: "%.2f", store.sessionEnergyWh) + " Wh")
                    if let latest = store.latest, latest.hasBattery {
                        DetailRow(L("电源 / 电池"), splitShareText(latest))
                    } else {
                        DetailRow(L("电源占比"), percentText(store.latest?.adapterShare))
                    }
                }

                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, minHeight: hasBattery ? summaryMinHeight : nil, alignment: .top)
    }

    /// 电池卡：大号百分比 + 进度条 + 净功率 / 健康度 / 循环 / 容量 / 剩余时间；无电池时展示空状态
    @ViewBuilder
    private var batteryCard: some View {
        if let latest = store.latest, latest.hasBattery {
            DetailCard(icon: "battery.100percent", tint: Palette.amber, title: L("电池"),
                       padding: cardPadding, spacing: cardSpacing) {
                VStack(alignment: .leading, spacing: cardSpacing) {
                    HStack(alignment: .center, spacing: 8) {
                        BigValue(percentIntText(latest.batteryPercent),
                                 unit: latest.batteryPercent == nil ? nil : "%",
                                 size: 27, weight: .light)
                        Spacer(minLength: 6)
                        StatusPill(batteryState.text, tint: batteryState.tint, dot: true, filled: true)
                    }

                    MiniBar(value: latest.batteryPercent.map { $0 / 100 },
                            tint: latest.isCharging ? Palette.mint : Palette.amber,
                            height: 6)

                    DetailGroup(spacing: rowSpacing) {
                        if let power = latest.batteryPowerW {
                            DetailRow(L("净功率"), signedWattText(power), valueTint: batteryPowerTint(power))
                        }
                        if latest.hasBatteryHealth {
                            DetailRow(L("健康度"), latest.batteryHealthText)
                        }
                        if let cycles = latest.batteryCycleCount {
                            DetailRow(L("循环次数"), "\(cycles)")
                        }
                        if latest.batteryCapacityText != "—" {
                            DetailRow(L("容量"), latest.batteryCapacityText)
                        }
                        if let minutes = latest.timeRemainingMinutes, minutes > 0 {
                            DetailRow(L("剩余时间"), localizedTimeRemaining(minutes))
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, minHeight: summaryMinHeight, alignment: .top)
        } else {
            DetailCard(icon: "battery.100percent", tint: Palette.amber, title: L("电池"),
                       padding: cardPadding, spacing: cardSpacing) {
                VStack(alignment: .leading, spacing: cardSpacing) {
                    Spacer(minLength: 0)
                    HStack(spacing: 7) {
                        Image(systemName: "battery.0percent")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white.opacity(0.34))
                        Text(L("无内置电池"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                        Spacer(minLength: 0)
                    }
                    MiniBar(value: nil, tint: Palette.amber, height: 6)
                    Text(L("本机由外部电源直接供电，无电池充放电数据"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(Surface.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    /// 功率流向：主窗口把 364×180 的流向图放大到 1.35 倍
    private var flowCard: some View {
        FlowCard(reading: store.latest,
                 scale: 1.35,
                 cardPadding: 12,
                 headerPadding: 13,
                 subtitle: L("供电源 → 整机 → 负载"))
    }

    /// 功率来源随时间变化：图例 + 时间窗口选择都放在卡片标题行右侧，给图表让出高度
    private var sourceChartCard: some View {
        DetailCard(icon: "chart.xyaxis.line", tint: Palette.blue,
                   title: L("功率来源随时间变化"),
                   padding: cardPadding, spacing: cardSpacing,
                   trailing: {
            HStack(spacing: 10) {
                ChartLegend(items: sourceLegendItems)
                WindowPicker(options: windowOptions,
                             selected: store.windowSeconds,
                             onSelect: { store.setWindow($0) })
            }
        }) {
            SourceAreaChart(readings: samples, height: 124)
        }
    }

    /// 整机功耗 / 电池净功率：折线图 + 图例（无电池机器只显示整机功耗）
    private var powerChartCard: some View {
        DetailCard(icon: "waveform.path.ecg", tint: Palette.amber,
                   title: hasBattery ? L("整机功耗 / 电池净功率") : L("整机功耗"),
                   padding: cardPadding, spacing: cardSpacing,
                   trailing: {
            ChartLegend(items: powerLegendItems)
        }) {
            PowerLineChart(readings: samples, height: 88)
        }
    }

    private var sourceLegendItems: [(String, Color)] {
        var items: [(String, Color)] = [(L("电源"), Palette.adapter)]
        if hasBattery { items.append((L("电池"), Palette.battery)) }
        return items
    }

    private var powerLegendItems: [(String, Color)] {
        var items: [(String, Color)] = [(L("整机功耗"), Palette.adapter)]
        if hasBattery { items.append((L("电池净功率"), Palette.battery)) }
        return items
    }

    private var windowOptions: [WindowOption] {
        [WindowOption(L("1 分钟"), 60),
         WindowOption(L("5 分钟"), 300),
         WindowOption(L("15 分钟"), 900),
         WindowOption(L("1 小时"), 3600)]
    }

    // MARK: - 右侧栏

    private var sidebar: some View {
        VStack(spacing: 10) {
            externalPowerCard
            networkCard
            hardwareCard
            storageCard
        }
        .frame(maxWidth: .infinity)
    }

    /// 外部供电：大号输入功率 + 状态胶囊 + 电源 / 电池占比条 + 明细行
    private var externalPowerCard: some View {
        let latest = store.latest
        let connected = latest?.onAC ?? false
        return DetailCard(icon: "powerplug.fill", tint: Palette.mint,
                          title: L("外部供电"),
                          subtitle: adapterDisplayName,
                          padding: cardPadding, spacing: cardSpacing,
                          trailing: {
            if let pill = adapterRatedPill {
                StatusPill(pill, icon: "bolt.fill", tint: Palette.mint)
            }
        }) {
            VStack(alignment: .leading, spacing: cardSpacing) {
                HStack(alignment: .center, spacing: 8) {
                    BigValue(adapterInputText, unit: "W",
                             tint: connected ? .white.opacity(0.95) : .white.opacity(0.48),
                             size: 27, weight: .light)
                    Spacer(minLength: 6)
                    StatusPill(supplyState.text, tint: supplyState.tint, dot: true, filled: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        InlineStat(L("电源"), splitAdapterText(latest), color: Palette.adapter)
                        if latest?.hasBattery ?? false {
                            InlineStat(L("电池"), splitBatteryText(latest), color: Palette.battery)
                        }
                        Spacer(minLength: 0)
                    }
                    MiniBar(value: latest?.adapterShare ?? 0, tint: Palette.mint, height: 6)
                }

                DetailGroup(spacing: rowSpacing) {
                    externalPowerRows
                }
            }
        }
    }

    /// 外部供电明细：接电 = 输入 / 墙插估算（含损耗）；未接电 = 额定 / 剩余时间。
    /// 电池净功率在电池卡里，这里不重复；没有数据的行直接隐藏，不堆「—」。
    @ViewBuilder
    private var externalPowerRows: some View {
        if let latest = store.latest {
            if latest.onAC {
                if let rails = latest.inputRailsText {
                    DetailRow(L("输入"), rails)
                }
                if let wall = latest.wallPowerW {
                    DetailRow(L("墙插估算"), wallWithLossText(wall: wall, loss: latest.adapterLossW))
                }
            } else {
                if let rated = adapterRatedPill {
                    DetailRow(L("额定"), rated)
                }
                if let minutes = latest.timeRemainingMinutes, minutes > 0 {
                    DetailRow(L("剩余时间"), localizedTimeRemaining(minutes))
                }
            }
        }
    }

    /// 网络：标题右侧显示实时合计速率；正文每个接口一行（链路 + 实时 ↓↑），末行开机以来累计
    private var networkCard: some View {
        let latest = store.latest
        let interfaces = latest?.networkInterfaces ?? []
        return DetailCard(icon: "wifi", tint: Palette.blue, title: L("网络"),
                          padding: cardPadding, spacing: cardSpacing,
                          trailing: {
            if let latest, latest.hasNetwork {
                HStack(spacing: 8) {
                    netRateText("↓ " + latest.netInText, tint: Palette.mint)
                    netRateText("↑ " + latest.netOutText, tint: Palette.amber)
                }
            }
        }) {
            if interfaces.isEmpty {
                Text(L("无网络连接"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(Surface.label)
            } else {
                DetailGroup(spacing: rowSpacing) {
                    ForEach(interfaces) { iface in
                        DetailRow(iface.name, interfaceValue(iface),
                                  icon: iface.icon,
                                  iconTint: iface.isWiFi ? Palette.blue : Palette.mint)
                    }
                    if latest?.hasNetwork ?? false {
                        DetailDivider().padding(.vertical, 1)
                        DetailRow(L("开机以来"),
                                  "↓ \(latest?.netInTotalText ?? "—") · ↑ \(latest?.netOutTotalText ?? "—")")
                    }
                }
            }
        }
    }

    /// 硬件与系统：芯片 / 芯片分项 / 内存 / 温度 / 风扇 / 运行 / 系统。
    /// 300pt 侧栏用 9pt 明细行（与面板硬件卡一致），保证英文也不折行。
    private var hardwareCard: some View {
        let latest = store.latest
        return DetailCard(icon: "cpu", tint: Palette.purple, title: L("硬件与系统"),
                          padding: cardPadding, spacing: cardSpacing) {
            if let r = latest {
                DetailGroup(spacing: rowSpacing) {
                    DetailRow(L("芯片"), r.chipAndModelText, fontSize: 9)
                    if let chips = chipBreakdownText(r) {
                        DetailRow("SoC", chips, fontSize: 9)
                    }
                    DetailRow(L("内存"), memoryLine(r), fontSize: 9)
                    if let temps = temperatureLine(r) {
                        DetailRow(L("温度"), temps, fontSize: 9)
                    }
                    if let secondary = secondaryTemperatureLine(r) {
                        DetailRow(secondary.label, secondary.value, fontSize: 9)
                    }
                    if let fan = fanLine(r) {
                        DetailRow(L("风扇"), fan, fontSize: 9)
                    }
                    DetailRow(L("运行"), r.uptimeText, fontSize: 9)
                    if let os = r.osVersion, !os.isEmpty {
                        DetailRow(L("系统"), os, fontSize: 9)
                    }
                }
            } else {
                Text(L("等待数据"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(Surface.label)
            }
        }
    }

    /// 存储：SSD SMART（健康度大号读数 + 进度条 + 累计读写 / 通电 / 上电 / 异常断电 / 备用块）
    /// 与磁盘（可用 / 已用 + 进度条 + 实时读写）。把原来挤在「硬件与系统」里的存储细节独立成卡，
    /// 既保留全部旧数据，也让 300pt 侧栏的视觉重量与左列图表平衡。
    @ViewBuilder
    private var storageCard: some View {
        let latest = store.latest
        let model = latest?.ssdModel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasSSD = latest?.hasSSDSmart ?? false
        let hasVolumes = !(latest?.storageVolumes.isEmpty ?? true)
        let hasDisks = !(latest?.physicalDisks.isEmpty ?? true)
        DetailCard(icon: "internaldrive", tint: Palette.mint, title: L("存储"),
                   subtitle: model.isEmpty ? nil : model,
                   padding: cardPadding, spacing: cardSpacing) {
            if let r = latest, hasSSD || hasVolumes || hasDisks {
                VStack(alignment: .leading, spacing: cardSpacing) {
                    if hasSSD {
                        ssdBlock(r)
                    }
                    if hasVolumes {
                        if hasSSD { DetailDivider() }
                        volumesBlock(r)
                    }
                    if hasDisks {
                        if hasSSD || hasVolumes { DetailDivider() }
                        disksBlock(r)
                    }
                }
            } else {
                Text(L("等待数据"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(Surface.label)
            }
        }
    }

    @ViewBuilder
    private func ssdBlock(_ r: PowerReading) -> some View {
        VStack(alignment: .leading, spacing: cardSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                BigValue(r.ssdHealthPercent.map { String(format: "%.0f", $0) } ?? "—",
                         unit: r.ssdHealthPercent == nil ? nil : "%",
                         size: 24, weight: .light)
                Text("SSD " + L("健康度"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(Surface.label)
                Spacer(minLength: 0)
            }

            MiniBar(value: r.ssdHealthPercent.map { $0 / 100 }, tint: Palette.mint, height: 5)

            DetailGroup(spacing: rowSpacing) {
                if r.ssdWriteBytesTotal != nil {
                    DetailRow(L("总写入量"), r.ssdWriteTotalText, fontSize: 9)
                }
                if r.ssdReadBytesTotal != nil {
                    DetailRow(L("总读取量"), r.ssdReadTotalText, fontSize: 9)
                }
                // 通电小时 · 上电次数 · 异常断电合并成一行，给外接盘提示腾出高度
                if let uptime = ssdUptimeRowText(r) {
                    DetailRow(capFirst(L("通电")), uptime, fontSize: 9)
                }
                if let spare = ssdSpareRowText(r) {
                    DetailRow(capFirst(L("备用块")), spare, fontSize: 9)
                }
            }
        }
    }

    /// SSD 卡片里的「通电 / 上电」合并行（异常断电并入备用块一行，避免英文换行）
    private func ssdUptimeRowText(_ r: PowerReading) -> String? {
        var parts: [String] = []
        if r.ssdPowerOnHours != nil { parts.append(r.ssdPowerOnHoursText + " h") }
        if let cycles = r.ssdPowerCycles { parts.append(localizedPowerOns(cycles)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// SSD 卡片里的「备用块 · 异常断电」合并行
    private func ssdSpareRowText(_ r: PowerReading) -> String? {
        var parts: [String] = []
        if let spare = r.ssdAvailableSpare, spare.isFinite {
            parts.append(String(format: "%.0f%%", spare))
        }
        if let unsafe = r.ssdUnsafeShutdowns {
            parts.append(localizedUnsafeShutdowns(unsafe))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// 小标题 + 右侧摘要（卷 / 磁盘读写）
    private func sectionCaption(_ title: String, trailing: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.52))
            Spacer(minLength: 6)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 8.5))
                    .foregroundStyle(Surface.caption)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - 卷（内置 / 外接 USB / 网络共享）

    @ViewBuilder
    private func volumesBlock(_ r: PowerReading) -> some View {
        VStack(alignment: .leading, spacing: cardSpacing) {
            sectionCaption(L("卷"), trailing: volumesSummary(r))
            DetailGroup(spacing: rowSpacing) {
                ForEach(r.storageVolumes) { volume in
                    VStack(alignment: .leading, spacing: 1.5) {
                        DetailRow(volume.name, volumeRowText(volume),
                                  icon: volume.kind.icon,
                                  iconTint: volumeTint(volume.kind),
                                  fontSize: 9)
                        if let remote = volume.remotePath {
                            Text(remote)
                                .font(.system(size: 8))
                                .foregroundStyle(Surface.caption)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .padding(.leading, 15)
                        }
                    }
                    .help(volumeTooltip(volume))
                }
            }
        }
    }

    private func volumesSummary(_ r: PowerReading) -> String? {
        var parts: [String] = []
        let localOthers = r.storageVolumes.filter { $0.isLocal && $0.mountPoint != "/" }
        if !localOthers.isEmpty { parts.append("\(localOthers.count) " + L("本地")) }
        if !r.networkVolumes.isEmpty {
            parts.append("\(r.networkVolumes.count) " + L("网络"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func volumeTint(_ kind: StorageKind) -> Color {
        switch kind {
        case .internalDisk: return Palette.mint
        case .externalDisk: return Palette.amber
        case .network: return Palette.blue
        case .other: return Palette.muted
        }
    }

    /// 「Free 41.5 GB / 245.1 GB · used 83%」；网络卷的远端地址单独一行显示
    private func volumeRowText(_ volume: StorageVolume) -> String {
        var parts: [String] = []
        parts.append(capFirst(L("可用")) + " " + volume.capacityText)
        if let share = volume.usedShare {
            parts.append(L("已用") + " " + String(format: "%.0f%%", share * 100))
        }
        return parts.joined(separator: " · ")
    }

    private func volumeTooltip(_ volume: StorageVolume) -> String {
        var parts = [volume.mountPoint, volume.fileSystem, L(volume.kind.label)]
        if let device = volume.deviceBSD { parts.append(device) }
        if let remote = volume.remotePath { parts.append(remote) }
        return parts.joined(separator: " · ")
    }

    // MARK: - 物理磁盘读写

    @ViewBuilder
    private func disksBlock(_ r: PowerReading) -> some View {
        let bootBSD = r.bootVolume?.deviceBSD
        return VStack(alignment: .leading, spacing: cardSpacing) {
            sectionCaption(L("磁盘读写"), trailing: disksSummary(r))
            DetailGroup(spacing: rowSpacing) {
                ForEach(r.physicalDisks) { disk in
                    DetailRow(disk.shortName, diskRowText(disk, bootBSD: bootBSD),
                              icon: disk.isExternal ? "externaldrive" : "internaldrive",
                              iconTint: disk.isExternal ? Palette.amber : Palette.mint,
                              fontSize: 9)
                        .help(diskTooltip(disk))
                }
            }
            // USB 桥不透传 SMART：明确说明，免得以为是漏读了
            if r.physicalDisks.contains(where: { $0.isExternal && !$0.smartAvailable }) {
                Text(L("USB 盘不提供 SMART（Thunderbolt NVMe 可读）"))
                    .font(.system(size: 8))
                    .foregroundStyle(Surface.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
    }

    private func disksSummary(_ r: PowerReading) -> String? {
        guard r.diskReadBytesPerSec != nil || r.diskWriteBytesPerSec != nil else { return nil }
        return "↓ " + r.diskReadText + " · ↑ " + r.diskWriteText
    }

    private func diskRowText(_ disk: PhysicalDisk, bootBSD: String?) -> String {
        var text = L("读取") + " " + disk.readText + " · " + L("写入") + " " + disk.writeText
        // 启动盘的 SMART 已经在上面的 SSD 区块展示；其他 NVMe 盘（如 Thunderbolt 外接）在这里补健康度
        if disk.bsdName != bootBSD, let health = disk.smartHealthPercent {
            text += " · " + L("健康度") + " " + String(format: "%.0f%%", health)
        }
        return text
    }

    private func diskTooltip(_ disk: PhysicalDisk) -> String {
        var parts: [String] = []
        if let model = disk.model { parts.append(model) }
        parts.append(disk.sizeText)
        if let interconnect = disk.interconnect { parts.append(interconnect) }
        if disk.smartAvailable {
            parts.append("SMART " + disk.smartHealthText)
            if disk.smartWriteBytesTotal != nil {
                parts.append(L("总写入量") + " " + disk.smartWriteText)
            }
        } else if disk.isExternal {
            parts.append(L("SMART 不可用（USB 桥不透传）"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 状态

    private struct PillInfo {
        let text: String
        let tint: Color
    }

    private var hasBattery: Bool { store.latest?.hasBattery ?? false }

    /// 整机供电状态（标题栏 / 整机功耗卡）
    private var systemState: PillInfo {
        guard let r = store.latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if r.isHybrid { return PillInfo(text: L("混合供电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        if r.onAC { return PillInfo(text: L("已接电源"), tint: Palette.mint) }
        return PillInfo(text: L("电池供电中"), tint: Palette.amber)
    }

    /// 电池自身状态（电池卡）
    private var batteryState: PillInfo {
        guard let r = store.latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if r.isHybrid { return PillInfo(text: L("放电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        if r.isCharged { return PillInfo(text: L("已充满"), tint: Palette.mint) }
        if r.onAC { return PillInfo(text: L("外接电源"), tint: Palette.mint) }
        return PillInfo(text: L("放电中"), tint: Palette.amber)
    }

    /// 外部供电状态（外部供电卡）
    private var supplyState: PillInfo {
        guard let r = store.latest else { return PillInfo(text: L("等待数据"), tint: Palette.muted) }
        if !r.onAC { return PillInfo(text: L("未接电源"), tint: Palette.amber) }
        if r.isHybrid { return PillInfo(text: L("混合供电中"), tint: Palette.amber) }
        if r.isCharging { return PillInfo(text: L("充电中"), tint: Palette.mint) }
        return PillInfo(text: L("已接电源"), tint: Palette.mint)
    }

    // MARK: - 格式化辅助（全部可选安全）

    private var samples: [PowerReading] { store.readings(in: store.windowSeconds) }

    private func percentIntText(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.0f", value)
    }

    private func percentText(_ share: Double?) -> String {
        guard let share, share.isFinite else { return "—" }
        return "\(Int((max(0, min(1, share)) * 100).rounded()))%"
    }

    private func splitShareText(_ reading: PowerReading) -> String {
        "\(percentText(reading.adapterShare)) / \(percentText(reading.batteryShare))"
    }

    private func signedWattText(_ value: Double?, digits: Int = 1) -> String {
        guard let value, value.isFinite else { return "—" }
        let clamped = abs(value) < 0.05 ? 0 : value
        let body = String(format: "%.\(digits)f", abs(clamped))
        if clamped > 0 { return "+\(body) W" }
        if clamped < 0 { return "-\(body) W" }
        return "\(body) W"
    }

    private func batteryPowerTint(_ value: Double?) -> Color? {
        guard let value, value.isFinite, abs(value) >= 0.05 else { return nil }
        return value > 0 ? Palette.mint : Palette.amber
    }

    private var adapterInputText: String {
        guard let latest = store.latest else { return "—" }
        return PowerFormat.watts(latest.adapterInputW ?? 0)
    }

    private var adapterRatedPill: String? {
        guard let rated = store.latest?.adapterRatedW, rated.isFinite, rated > 0 else { return nil }
        return "\(Int(rated.rounded())) W"
    }

    /// 适配器名称：英文界面下若系统给的是中文名（SMC 本地化字符串），退回「额定 W + Power adapter」
    private var adapterDisplayName: String? {
        guard let latest = store.latest else { return nil }
        let rated = adapterRatedPill
        let fallback = [rated, L("电源适配器")].compactMap { $0 }.joined(separator: " ")
        let raw = latest.adapterName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !raw.isEmpty else { return fallback.isEmpty ? nil : fallback }
        if l10n.language == .en, raw.unicodeScalars.contains(where: { $0.value > 0x2E80 }) {
            return fallback.isEmpty ? L("电源适配器") : fallback
        }
        return raw
    }

    private func splitAdapterText(_ latest: PowerReading?) -> String {
        guard let latest else { return "—" }
        return PowerFormat.watts(latest.adapterToLoadW) + " W · " + percentText(latest.adapterShare)
    }

    private func splitBatteryText(_ latest: PowerReading?) -> String {
        guard let latest else { return "—" }
        return PowerFormat.watts(latest.batteryToLoadW) + " W · " + percentText(latest.batteryShare)
    }

    private func wallWithLossText(wall: Double, loss: Double?) -> String {
        let wallText = PowerFormat.wattsWithUnit(wall)
        guard let loss, loss.isFinite, loss > 0 else { return wallText }
        return wallText + " · " + L("损耗") + " " + PowerFormat.wattsWithUnit(loss, digits: 2)
    }

    private func netRateText(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(tint)
            .lineLimit(1)
    }

    private func interfaceValue(_ iface: NetworkInterface) -> String {
        var parts: [String] = []
        if iface.linkText != "—" { parts.append(iface.linkText) }
        parts.append("↓ " + iface.inText)
        parts.append("↑ " + iface.outText)
        return parts.joined(separator: " · ")
    }

    private func chipBreakdownText(_ r: PowerReading) -> String? {
        var parts: [String] = []
        if let v = r.cpuPowerW { parts.append("CPU " + PowerFormat.watts(v) + " W") }
        if let v = r.gpuPowerW { parts.append("GPU " + PowerFormat.watts(v) + " W") }
        if let v = r.anePowerW { parts.append("ANE " + PowerFormat.watts(v) + " W") }
        if let v = r.dramPowerW { parts.append("DRAM " + PowerFormat.watts(v) + " W") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func memoryLine(_ reading: PowerReading) -> String {
        var line = reading.memoryUsedPercentText + " · " + reading.memoryText
        if let swap = reading.swapText {
            line += " · " + L("交换") + " " + swap
        }
        return line
    }

    private func tempText(_ value: Double?) -> String? {
        guard let value, value.isFinite else { return nil }
        return "\(Int(value.rounded()))°"
    }

    /// 主温度行：CPU / GPU / SSD（缺失的跳过）
    private func temperatureLine(_ reading: PowerReading) -> String? {
        var parts: [String] = []
        if let v = tempText(reading.cpuTempC) { parts.append("CPU " + v) }
        if let v = tempText(reading.gpuTempC) { parts.append("GPU " + v) }
        if let v = tempText(reading.ssdTempC) { parts.append("SSD " + v) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// 电池 / 平台温度：300pt 侧栏放不下一行五个温度，拆成独立一行避免英文折行
    private func secondaryTemperatureLine(_ reading: PowerReading) -> (label: String, value: String)? {
        var names: [String] = []
        var values: [String] = []
        if let v = tempText(reading.batteryTempC) { names.append(L("电池")); values.append(v) }
        if let v = tempText(reading.platformTempC) { names.append(L("平台")); values.append(v) }
        guard !values.isEmpty else { return nil }
        return (names.joined(separator: " / "), values.joined(separator: " · "))
    }

    private func fanLine(_ reading: PowerReading) -> String? {
        guard let rpm = reading.fanRPM, rpm.isFinite else { return nil }
        var parts: [String] = [String(format: "%.0f RPM", rpm)]
        if reading.fanStopped { parts.append(L("已停转")) }
        if let count = reading.fanCount, count > 1 {
            parts.append("\(count) " + L("个"))
        }
        if let lo = reading.fanMinRPM, let hi = reading.fanMaxRPM,
           lo.isFinite, hi.isFinite, hi > lo {
            parts.append(String(format: "%.0f–%.0f RPM", lo, hi))
        }
        return parts.joined(separator: " · ")
    }

    /// 英文词典里部分标签是小写（spare / power-ons / powered on…），作行标签时首字母大写
    private func capFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return String(first).uppercased() + value.dropFirst()
    }
}
