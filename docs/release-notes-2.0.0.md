# WattMeter 2.0.0

A native macOS menu-bar power monitor: live power (adapter input by default), adapter vs battery
split, CPU / GPU / ANE / DRAM power, temperatures, fan speed, battery health, SSD SMART, memory,
network, disk I/O and a Sankey-style power-flow diagram.

**2.0 is a UI redesign: the panel and main window now use a "detailed parameters" card layout.**
It also drops Intel support — the app is arm64-only from this release.

## New: detailed-parameter card layout

The layout is modelled on the detailed-parameter panels of modern system monitors (the
[ErhaiStatus](https://github.com/yzddmr6/ErhaiStatus), the status-bar monitor for the OnePlus Pad 2 Pro macOS port was the layout reference): every card is one
information unit — icon + title, a large headline reading, a visual (sparkline / bar), and a set of
aligned **label — value** detail rows. Units are inline, related values share a row with `·`, and
nothing is hidden behind a click.

### Menu bar panel

```
┌ WattMeter v2.0.0 ──────────────────────── ⓘ ┐
│ 整机功耗                电池                │   two-up summary cards:
│ 14.8 W  ● 充电中        67%  ● 充电中       │   big value, status pill,
│ [sparkline]             [███████░░]        │   sparkline / battery bar,
│ 峰值 53.1 W            净功率 +18.7 W       │   detail rows
│ 平均 20.5 W            健康度 93%           │
│ 累计 1.70 Wh           循环 213 次          │
│ 电源 / 电池 100% / 0%   容量 5640/6075 mAh   │
├────────────────────────────────────────────┤
│ 功率流向  (flow diagram, unchanged)         │
├────────────────────────────────────────────┤
│ 外部供电   [65W USB-C 电源适配器]            │
│ 33.5 W  ● 充电中   电源 14.8 W  电池 0.0 W  │
│ [adapter ████████████████████░░░░ battery] │
│ 输入      19.50 V × 1.72 A                 │
│ 墙插估算  35.3 W · 损耗 1.84 W              │
│ 电池净功率 +18.7 W                          │
├────────────────────────────────────────────┤
│ 网络                  ↓ 433 KB/s ↑ 509 KB/s │
│ en0  1.0 Gb/s · ↓ 374 KB/s · ↑ 449 KB/s     │
│ en1  346 Mb/s · ↓ 135 KB/s · ↑ 19 KB/s      │
│ 开机以来  ↓ 256 MB · ↑ 5.3 GB               │
├────────────────────────────────────────────┤
│ 硬件与系统                                  │
│ 芯片      Apple M2 · Mac14,3                │
│ 内存      48% · 7.6 GB / 16.0 GB            │
│ 存储      健康 98% · 写 31.79 TB · 读 61.05 TB │
│ 磁盘      可用 420.3 GB / 994.7 GB          │
│ 温度      CPU 50° · GPU 43° · SSD 35° …     │
│ 风扇      2608 RPM · 2 个 · 1700–4900 RPM   │
│ 运行      4 天 11 小时                      │
│ 系统      macOS 27.3.1                      │
├────────────────────────────────────────────┤
│              ⌃ 收起详细参数                  │
│   (完整窗口) (开机启动) (语言) (退出)         │
└────────────────────────────────────────────┘
```

- **Panel size**: 400 × 918 pt expanded, 400 × 613 pt collapsed. On a display too short for the
  content the popover clamps to the available height and scrolls instead of being cut off.
- **Hide details**: the bar at the bottom collapses every detail row, the Network card and the
  Hardware & system card, leaving the headline readings, sparkline, battery bar, flow diagram and
  split bar. The state is remembered.
- **Every network connection is its own row** (Ethernet, Wi-Fi …), with link speed and live rates.
- **External power** is its own card: adapter input, adapter name and rating, input V × A, wall
  estimate, adapter loss and net battery power, over the adapter/battery split bar.
- **Hardware & system** adds chip name, model identifier, macOS version and uptime to the table.
- **Bottom actions** are circular icon buttons (full window, launch at login, language, quit),
  matching the reference design.
- Battery-less desktops (Mac mini / Studio) and MacBooks both get a sensible layout: the battery
  card reads “No internal battery” instead of a column of dashes.

### Main window

The main window keeps the big flow diagram and both charts, restyled with the same cards (1020 × 932
pt): a summary row (system power with sparkline / battery), a larger 1.35× flow diagram, the
source-over-time area chart with its window picker and the system/net-battery line chart on the
left; External power, Network, Hardware & system and a dedicated **Storage** card (SSD health bar,
lifetime read / written, power-on hours, power-ons, unsafe shutdowns, spare blocks, disk free space
and disk I/O) on the right. Without a battery the battery card shows a short empty state, and the
power chart drops the 0 W battery line.

### About window

Restyled with the same cards; version/build now come from one shared source (`AppInfo`), so the
version chip in the panel, the About window and diagnostics always agree.

## Changed

### Intel support removed (arm64-only)

WattMeter 2.0 is built for Apple Silicon only (`arm64`, macOS 13+). The `x86_64` slice, the
cross-build and the Intel-specific notes are gone; `scripts/build.sh` now defaults to `arm64`
(`ARCHS="arm64 x86_64" ./scripts/build.sh` still builds a universal binary if you need one).

### New data in the UI

- **Chip & model**: `machdep.cpu.brand_string` + `hw.model` (e.g. `Apple M2 · Mac14,3`)
- **macOS version**: `ProcessInfo.operatingSystemVersion` (e.g. `macOS 27.3.1`)
- **Uptime**: `ProcessInfo.systemUptime` (e.g. `4 天 11 小时`)
- `--system` now prints chip, OS and uptime as well.

| Panel (expanded) | Panel (collapsed) | Main window |
| --- | --- | --- |
| ![panel](https://raw.githubusercontent.com/albertz-source/WattMeter/main/docs/preview-panel.png) | ![collapsed](https://raw.githubusercontent.com/albertz-source/WattMeter/main/docs/preview-panel-collapsed.png) | ![window](https://raw.githubusercontent.com/albertz-source/WattMeter/main/docs/preview-window.png) |

## Also included since 1.2.2

Everything from 1.3.x–1.7.1: adapter input in the menu bar (metric switchable), self-healing status
item, battery health with full-charge / design capacity and cycle count, disk throughput, SSD SMART
lifetime writes / reads / health, memory, per-interface network rates / link speed / since-boot
traffic, split line-chart Y domain, flow diagram with CPU / GPU / ANE / DRAM branches, English-first
UI with Chinese available, launch at login, diagnostics (`--selftest`, `--diag`, `--battery`,
`--battery-keys`, `--disk`, `--ssd`, `--system`, `--fans`, `--chips`, `--split-test`).

## Requirements

- **macOS 13 or later** (macOS 13 / 14 / 15 and newer)
- **Apple Silicon (M-series)** — arm64 only (Intel Macs are not supported since 2.0)
- No root, no kernel extension, no network access; the app only reads IOKit / SMC / sysctl

## Install

1. Download **WattMeter-2.0.0.dmg** and open it.
2. Drag **WattMeter.app** into Applications, eject.
3. First launch: right-click → Open (ad-hoc signed), or
   `xattr -dr com.apple.quarantine /Applications/WattMeter.app`

## 简体中文

### 新增：详细参数式卡片布局（2.0 UI 重设计）

版式参考了现代系统监视器的「详细参数」面板（[ErhaiStatus](https://github.com/yzddmr6/ErhaiStatus)（OnePlus Pad 2 Pro 的状态栏监视器）为版式参考）：每张卡片是一个信息单元 —— 图标 + 标题、大号主读数、视觉元素（迷你趋势图 / 进度条），
以及一组对齐的「标签 — 数值」明细行。单位内联，相关数值用 `·` 放同一行，信息直接可读。

**面板尺寸**：展开 400 × 918 pt，收起 400 × 613 pt；屏幕可用高度不够时自动收窄并滚动，不会被裁掉。

**菜单栏面板**

- 顶部：品牌圆标 + `WattMeter` + 版本徽章 + 副标题，右侧 ⓘ；
- 第一行两张并排卡片：**整机功耗**（大号读数 + 状态胶囊 + 迷你趋势图 + 峰值/平均/累计/占比）与
  **电池**（电量百分比 + 电池进度条 + 净功率/健康度/循环/容量）；
- **功率流向**卡片（保留原流向图）；
- **外部供电**卡片：适配器输入大号读数 + 适配器胶囊 + 电源/电池占比条 + 输入/墙插估算/损耗/电池净功率；
- **网络**卡片：**每种连接方式一行**（以太网 / Wi-Fi 各自显示连接速率与实时速率），
  下方一行「开机以来」累计流量；
- **硬件与系统**卡片：芯片与机型、内存、SSD 健康与累计读写、磁盘容量与读写速率、温度、风扇、
  运行时间、系统版本；
- 底部**「收起详细参数」**整行按钮：收起后隐藏所有明细行与「硬件与系统」卡片，只保留主读数、
  趋势图、电池条与流向图（状态会记住）；
- 底部**圆形操作按钮**：完整窗口 / 开机启动 / 语言 / 退出。

**主窗口**（1020 × 932 pt）：保留大流向图与两张图表，同样换成卡片 + 明细行语言：左侧为摘要两卡
（整机功耗 / 电池）、1.35 倍放大的流向图、带时间窗口选择的功率来源面积图、整机/电池净功率折线图；
右侧为外部供电、网络、硬件与系统，以及独立的**存储**卡片（SSD 健康度进度条、累计读写、通电小时、
上电次数、异常断电、备用块、磁盘可用空间与读写速率）。无电池机型电池卡显示空状态说明，功率折线
自动去掉 0 W 的电池线。

**关于窗口**：同样换成新卡片样式；版本号统一由 `AppInfo` 提供，面板版本徽章、关于窗口与诊断输出
保持一致；致谢新增版式参考 ErhaiStatus。

### 变更：不再支持 Intel（仅 arm64）

2.0 只发布 Apple Silicon 版本（`arm64`，macOS 13+）。`x86_64` 切片、交叉构建与 Intel 说明已移除；
`scripts/build.sh` 默认只构建 `arm64`（需要时仍可用 `ARCHS="arm64 x86_64"` 手动构建通用二进制）。

### 新增数据

- **芯片与机型**：`machdep.cpu.brand_string` + `hw.model`（如 `Apple M2 · Mac14,3`）
- **macOS 版本**：`ProcessInfo.operatingSystemVersion`（如 `macOS 27.3.1`）
- **运行时间**：`ProcessInfo.systemUptime`（如 `4 天 11 小时`）
- `--system` 现在也会输出芯片、系统与运行时间。

### 同时包含 1.2.2 以来的全部更新

包括 1.3.x–1.7.1 的全部内容：菜单栏默认显示电源输入并可切换口径、状态项自愈、电池健康度、
磁盘读写、SSD SMART、内存、逐接口网络速率 / 连接速率 / 开机以来流量、折线图 Y 轴同时覆盖两条曲线、
流向图 CPU / GPU / ANE / DRAM 分项、英文优先可切中文、登录时启动、各项诊断命令。
