# WattMeter 2.1.0

A native macOS menu-bar power monitor: live power (adapter input by default), adapter vs battery
split, CPU / GPU / ANE / DRAM power, temperatures, fan speed, battery health, SSD SMART, **every
mounted volume (internal disk, USB / Thunderbolt disks, network shares)**, memory, network and a
Sankey-style power-flow diagram.

## New: USB disks and network volumes

Storage probing previously covered the boot volume only (plus an aggregate read/write counter that
included every disk). 2.1 enumerates **every mounted volume** and **every physical disk**:

| What | How it is read |
| --- | --- |
| Mounted volumes | `FileManager.mountedVolumeURLs` (visible volumes) + `statfs` for free / total / filesystem. Internal boot volume, inserted **USB / Thunderbolt** disks and **SMB / NFS / AFP / WebDAV** network shares are all listed |
| Volume kind | `volumeIsLocal` + filesystem type + physical disk: 内置 / 外接 / 网络 |
| Network share address | `volumeURLForRemounting` → `smb://192.168.100.2/mydata` (credentials stripped) |
| Physical disks | IORegistry `IOMedia` (whole disk whose parent is `IOBlockStorageDriver`, so APFS containers and mounted disk images are skipped): BSD name, model, vendor, interconnect (`Apple Fabric` / `USB` / `Thunderbolt`), external flag, size, cumulative bytes and per-second read / write rates |
| Volume → disk mapping | `f_mntfromname` (`/dev/disk4s1`) resolved to its physical whole disk (`disk4`) through the IORegistry; APFS root (`disk3s1s1`) resolves to `disk0` |
| SSD SMART | still the internal NVMe only (`NVMeSMARTLib`); USB bridges such as RTL9210B do not expose SMART, so external disks show capacity + live rates, not a health percentage |

### Where it shows up

**Main window → Storage card**

- **Volumes**: one row per mounted volume with its kind icon (internal / external / network),
  `Free 24.1 GB / 954.0 GB · used 97 %`; the summary on the right reads `2 local · 1 Network`;
  network volumes print their remote address on a second line (`smb://192.168.100.2/mydata`).
- **Disk I/O**: one row per physical disk — `disk0 · Apple Fabric`, `disk4 · USB`, `disk5 · USB` —
  with each disk's own read / write rates; hovering shows the model and size. The header carries the
  aggregate `↓ 12.2 MB/s · ↑ 4.8 MB/s`.
- SSD SMART stays at the top (health bar, lifetime read / written, power-on hours, power-ons,
  unsafe shutdowns, spare blocks).

**Menu bar panel → Hardware & system**

- `Disk` is the boot volume (`Free 42.0 GB / 245.1 GB · Read 11.4 MB/s · Write 3.4 MB/s`).
- `External` lists each external volume with its free space (`1T 24.1 GB free · 未命名1 806.0 GB free`).
- `Network` lists each network share (`mydata 138.0 GB free · SMB`).
- Rows appear only when such volumes exist. The chip-breakdown row moved out of the panel (CPU /
  GPU / ANE are already in the flow diagram; DRAM and the full SoC breakdown stay in the main
  window's Hardware & system card).

**Panel height is now measured, not hard-coded**

The popover reports the real SwiftUI content height and resizes itself, so expanding / collapsing
and plugging in a USB disk or network share all change the height naturally: 931 pt with two USB
disks + one SMB share, 904 pt with the boot volume only, 600 pt collapsed. Displays shorter than the
content still get a clamped, scrollable panel.

**Tooltip, diagnostics and About**

- Menu bar tooltip adds external volumes (free / total, used %, device) and network volumes
  (free / total, used %, remote address).
- `--disk` now prints every physical disk and every mounted volume (see below).
- “Copy diagnostics” in the About window includes the storage section.

```text
$ WattMeter --disk
== 存储诊断（物理磁盘 / 挂载卷，1 秒窗口） ==
物理磁盘: 3 块   读取合计: 3.0 MB/s   写入合计: 5.4 MB/s
  disk0  APPLE SSD AP0256Z  Apple Fabric  内置  251.0 GB  读 3.0 MB/s / 写 5.4 MB/s
  disk4  RTL9210B-CG  USB  外接  1.02 TB  读 0 B/s / 写 0 B/s
  disk5  RTL9210B-CG  USB  外接  1.00 TB  读 0 B/s / 写 0 B/s
挂载卷: 4 个
  Macintosh HD  /  APFS  内置  可用 41.5 GB / 245.1 GB（已用 83%）  读 3.0 MB/s / 写 5.4 MB/s
  1T  /Volumes/1T  ExFAT  外接  可用 25.8 GB / 1.02 TB（已用 97%）  读 0 B/s / 写 0 B/s
  未命名1  /Volumes/未命名1  ExFAT  外接  可用 865.2 GB / 1000.0 GB（已用 13%）  读 0 B/s / 写 0 B/s
  mydata  /Volumes/mydata  SMB  网络  可用 147.7 GB / 1.08 TB（已用 86%）  smb://192.168.100.2/mydata
```

### Notes and limits

- **SMART** is only available on the internal NVMe drive. USB enclosures (RTL9210B, ASM, JMicron …)
  and network shares show capacity / activity instead; this is a limitation of the bridge, not the
  app (`diskutil info` reports “SMART Status: Not Supported” for those).
- **Network shares** show capacity and usage; their traffic is already counted per interface in the
  Network card, so there is no separate per-share throughput.
- Volume enumeration and `statfs` run on a background queue and refresh every 2 s, so an unreachable
  network share cannot stall the 1 Hz power sampling; the list simply stays at its last reading.
- APFS synthetic containers, snapshots, `autofs`/`devfs`, `/System/Volumes/*` and mounted disk images
  are excluded; each physical disk is counted once.
- External disks appear as soon as macOS mounts a volume (within ~2 s). Unmounted disks (no volume)
  are not listed.

## Also included since 2.0

2.0's detailed-parameter UI, arm64-only build, chip / model / macOS version / uptime, memory,
per-interface network, battery health, SSD SMART, menu bar metrics and diagnostics — plus everything
from 1.3.x–1.7.1. See `release-notes-2.0.0.md` for the UI redesign.

## Requirements

- **macOS 13 or later** (macOS 13 / 14 / 15 and newer)
- **Apple Silicon (M-series)** — arm64 only (Intel Macs are not supported since 2.0)
- No root, no kernel extension, no network access; the app only reads IOKit / SMC / sysctl

## Install

1. Download **WattMeter-2.1.0.dmg** and open it.
2. Drag **WattMeter.app** into Applications, eject.
3. First launch: right-click → Open (ad-hoc signed), or
   `xattr -dr com.apple.quarantine /Applications/WattMeter.app`

## 简体中文

### 新增：外接 USB 磁盘与网络挂载卷探测

之前存储只统计启动卷容量（读写是全部磁盘的合计）。2.1 起会枚举**每个已挂载的卷**和**每块物理盘**：

| 内容 | 读取方式 |
| --- | --- |
| 挂载卷 | `FileManager.mountedVolumeURLs`（用户可见卷）+ `statfs` 取可用 / 总量 / 文件系统。启动卷、插入的 **USB / Thunderbolt** 磁盘、**SMB / NFS / AFP / WebDAV** 网络共享都会列出 |
| 卷类型 | 由 `volumeIsLocal`、文件系统类型与物理盘判断：内置 / 外接 / 网络 |
| 网络共享地址 | `volumeURLForRemounting` → `smb://192.168.100.2/mydata`（已去掉用户名） |
| 物理磁盘 | IORegistry `IOMedia`（只取父节点为 `IOBlockStorageDriver` 的整盘，跳过 APFS 合成容器与挂载的磁盘映像）：BSD 名、型号、厂商、互联方式（`Apple Fabric` / `USB` / `Thunderbolt`）、是否外接、容量、累计字节与每秒读写速率 |
| 卷 → 物理盘映射 | 由 `f_mntfromname`（`/dev/disk4s1`）经 IORegistry 解析到物理整盘（`disk4`）；APFS 启动卷（`disk3s1s1`）解析到 `disk0` |
| SSD SMART | 仍只读内置 NVMe（`NVMeSMARTLib`）；RTL9210B 这类 USB 桥不提供 SMART，因此外接盘显示容量与实时读写，不显示健康度 |

### 显示位置

**主窗口 → 存储卡片**

- **卷**：每个已挂载卷一行，带类型图标（内置 / 外接 / 网络），`可用 24.1 GB / 954.0 GB · 已用 97%`；
  右侧摘要显示 `2 本地 · 1 网络`；网络卷的第二行显示远端地址（`smb://192.168.100.2/mydata`）。
- **磁盘读写**：每块物理盘一行 —— `disk0 · Apple Fabric`、`disk4 · USB`、`disk5 · USB` ——
  各自显示实时读写速率；悬停可看型号与容量。标题右侧为合计 `↓ 12.2 MB/s · ↑ 4.8 MB/s`。
- 顶部仍是内置 SSD 的 SMART（健康度进度条、累计读写、通电小时、上电次数、异常断电、备用块）。

**菜单栏面板 → 硬件与系统**

- `磁盘` 为启动卷（`可用 42.0 GB / 245.1 GB · 读 11.4 MB/s · 写 3.4 MB/s`）。
- `外接` 列出每块外接卷及可用空间（`1T 24.1 GB 可用 · 未命名1 806.0 GB 可用`）。
- `网络` 列出每个网络卷（`mydata 138.0 GB 可用 · SMB`）。
- 只有存在对应卷时才显示；芯片分项从面板移除（CPU/GPU/ANE 流向图里已有，DRAM 与完整分项保留在主窗口）。

**面板高度改为实测**

弹窗会回报 SwiftUI 内容的真实高度并自动调整：展开/收起、插拔 USB 盘或网络共享都会自然改变高度
（两块 USB + 一个 SMB 共享时 931 pt，只有启动卷时 904 pt，收起 600 pt）。屏幕可用高度不足时仍会
收窄并滚动。

**tooltip、诊断与关于**

- 菜单栏 tooltip 增加外接卷（可用 / 总量、已用百分比、设备）与网络卷（可用 / 总量、已用百分比、远端地址）。
- `--disk` 输出每块物理盘与每个挂载卷（见英文示例）；「关于 → 复制诊断信息」包含存储部分。

### 说明与限制

- **SMART** 只有内置 NVMe 可读；USB 硬盘盒（RTL9210B、ASM、JMicron 等）与网络共享只显示容量 / 活动
  （`diskutil info` 对这类盘也显示 “SMART Status: Not Supported”）。
- **网络共享**只显示容量与使用率；流量已按接口计入「网络」卡片，不再单独统计每个共享的吞吐。
- 卷枚举与 `statfs` 放在后台队列、每 2 秒刷新一次，网络共享离线时不会卡住 1 Hz 功率采样，列表保持上次读数。
- APFS 合成容器、快照、`autofs`/`devfs`、`/System/Volumes/*` 与挂载的磁盘映像不计入；每块物理盘只计一次。
- 外接盘在 macOS 挂载卷后约 2 秒内出现；没有挂载卷的磁盘不会列出。

### 同时包含 2.0 的全部内容

详细参数式 UI、仅 arm64、芯片 / 机型 / macOS 版本 / 运行时间、内存、逐接口网络、电池健康度、
SSD SMART、菜单栏口径切换与诊断命令，以及 1.3.x–1.7.1 的全部更新（详见 `release-notes-2.0.0.md`）。
