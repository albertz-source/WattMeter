# WattMeter 2.1.1

A native macOS menu-bar power monitor: live power, adapter vs battery split, CPU / GPU / ANE / DRAM
power, temperatures, fan speed, battery health, SSD SMART, every mounted volume (internal disk,
USB / Thunderbolt disks, network shares), memory, network and a Sankey-style power-flow diagram.

## About SMART on external disks

**Short answer:** USB enclosures cannot be read by a normal macOS app; network shares have no SMART
at all; **Thunderbolt / PCIe NVMe enclosures can**, and 2.1.1 reads them.

### Why USB drives show no SMART

macOS deliberately gives user-space programs no way to send ATA / NVMe commands to a disk behind a
USB bridge:

- The USB mass-storage driver (`IOUSBMassStorageDriver`) owns the device; the `SCSITaskUserClient`
  user client that could carry raw SCSI commands is not published for mass-storage devices
  (`ioreg -l | grep -c 'SCSITaskUserClient GUID'` → `0`; Apple QA1179).
- Newer Macs only vend `SCSITaskUserClient` for authoring devices (optical drives), not hard disks.
- `smartctl` therefore fails on macOS for USB disks with every transport: `-d sat`, `-d sat,16`,
  `-d sntrealtek`, `-d sntasmedia`, `-d nvme` and `-d ata` all return
  `Operation not supported by device`.
- `diskutil info disk4` reports `Protocol: USB`, `SMART Status: Not Supported` for such a bridge.
- The only ways to read SMART behind USB are extensions:
  - a **kernel extension** (e.g. the SAT SMART Driver used by DriveDx), which requires **Reduced
    Security** and a kext approval; or
  - a **DriverKit extension** (e.g. [USBSmart](https://github.com/osx86maniac/usbsmart)), which needs
    a paid Apple Developer account with DriverKit entitlements, notarisation and user approval, and
    replaces Apple's USB disk driver for matched bridges (only selected bridge chips are supported;
    Realtek NVMe framing is not implemented there).
  Neither is something an ad-hoc, single-app, no-root monitor can ship — and both would make the
  app's ability to see your disks depend on a system extension.
- Network shares (SMB / NFS / AFP) have no SMART data at all — only capacity and usage.

### What 2.1.1 does instead

- **Every NVMe-SMART-capable disk is now read**, not just the boot drive: the internal NVMe SSD and
  **Thunderbolt / PCIe NVMe enclosures**. The boot disk keeps the big SSD health block; any other
  NVMe disk shows its health in the Disk I/O row (`… · Health 98%`) and in the tooltip, and
  `--ssd` lists every SMART-capable NVMe disk.
- **USB disks are clearly labelled**: the Storage card shows
  “USB disks do not expose SMART (Thunderbolt NVMe does)”, the disk tooltip and `--disk` print
  `SMART unavailable (bridge does not expose it)` — no more guessing whether it was a read failure.
- The per-disk SMART fields (health, lifetime read / written, power-on hours, power-ons, unsafe
  shutdowns, spare blocks, temperature) are collected for every SMART-capable disk, ready for
  Thunderbolt NVMe enclosures.
- The SSD rows were compacted (power-on + power-ons on one row, spare + unsafe shutdowns on one
  row) so the storage card stays the same height (window still 1020 × 932 pt).

```text
$ WattMeter --ssd            # run with the menu-bar app closed
== SSD SMART（NVMe log page 0x02，无需 root） ==
-- disk0  APPLE SSD AP0256Z  Apple Fabric  内置
健康度: 98%（寿命已用 2%）
出厂以来总读取: 66.19 TB   总写入: 34.39 TB
可用备用: 100%   温度: 30°C
通电: 1318 小时 · 上电 2897 次 · 异常断电 53 次

$ WattMeter --disk
  disk0  APPLE SSD AP0256Z  Apple Fabric  内置  251.0 GB  读 1.9 MB/s / 写 0 B/s  SMART 98%
  disk4  RTL9210B-CG  USB  外接  1.02 TB  读 0 B/s / 写 0 B/s  SMART 不可用（桥接芯片不透传）
  disk5  RTL9210B-CG  USB  外接  1.00 TB  读 0 B/s / 写 0 B/s  SMART 不可用（桥接芯片不透传）
```

### Notes

- The NVMe SMART user client is exclusive: while the menu-bar app is running it holds the
  interface, so `--ssd` / `--disk` run from a second process cannot read SMART. Quit the menu-bar
  app first (the diagnostics now say so). The app itself retries opening every 10 s if another
  SMART tool was holding the interface at launch.
- USB SMART is not “missing data”: it is not exposed by macOS. If you also want USB SMART, install
  a DriverKit-based tool such as USBSmart alongside WattMeter — or, if there is demand, this app
  could grow a DriverKit extension in the future (it would need a paid Developer ID, notarisation
  and a one-time driver approval).
- Thunderbolt / PCIe NVMe support was implemented against the IOKit contract
  (`IOBlockStorageDevice` + `NVMe SMART Capable` → `NVMeSMARTLib`), verified on the internal NVMe;
  no Thunderbolt NVMe enclosure was available to test here. `--ssd` prints every detected device,
  so it is easy to check on such a machine.

## Also included

Everything from 2.1.0: volume / physical-disk probing (USB disks, SMB / NFS shares, per-disk I/O),
dynamic panel height, the 2.0 detailed-parameter UI, arm64-only build, chip / model / macOS / uptime,
memory, per-interface network, battery health, SSD SMART and diagnostics.

## Requirements

- **macOS 13 or later** (macOS 13 / 14 / 15 and newer)
- **Apple Silicon (M-series)** — arm64 only (Intel Macs are not supported since 2.0)
- No root, no kernel extension, no network access; the app only reads IOKit / SMC / sysctl

## Install

1. Download **WattMeter-2.1.1.dmg** and open it.
2. Drag **WattMeter.app** into Applications, eject.
3. First launch: right-click → Open (ad-hoc signed), or
   `xattr -dr com.apple.quarantine /Applications/WattMeter.app`

## 简体中文

### 外接盘的 SMART：能读哪些、为什么 USB 读不到

**结论：** USB 硬盘盒在 macOS 上无法被普通 App 读取 SMART；网络共享没有 SMART；**Thunderbolt /
PCIe 直连的 NVMe 硬盘盒可以**，2.1.1 已支持。

**为什么 USB 盘没有 SMART**

macOS 不向用户态程序开放「向 USB 桥后面的磁盘发送 ATA / NVMe 命令」的通道：

- USB 大容量存储驱动（`IOUSBMassStorageDriver`）独占设备；能承载原始 SCSI 命令的
  `SCSITaskUserClient` 对普通磁盘不发布（`ioreg -l | grep -c 'SCSITaskUserClient GUID'` → `0`，
  参见 Apple QA1179）。
- 较新的 Mac 只对刻录机类设备提供 `SCSITaskUserClient`，硬盘没有。
- 因此在 macOS 上 `smartctl` 对 USB 盘的所有传输方式（`-d sat`、`sat,16`、`sntrealtek`、
  `sntasmedia`、`nvme`、`ata`）都失败：`Operation not supported by device`。
- `diskutil info disk4` 也显示 `Protocol: USB`、`SMART Status: Not Supported`。
- 想读 USB SMART 只能装扩展：
  - **内核扩展**（如 DriveDx 用的 SAT SMART Driver）：需要**降低安全性**并批准 kext；
  - **DriverKit 扩展**（如 [USBSmart](https://github.com/osx86maniac/usbsmart)）：需要付费开发者账号与
    DriverKit 权限、公证、用户在系统设置里批准，并且会接管匹配的 USB 盘驱动（只支持部分桥接芯片；
    Realtek 的 NVMe 透传它也没实现）。
  这两种都不是一个免 root、免扩展、ad-hoc 签名的菜单栏小工具能顺带提供的，也会让「能不能看到盘」
  依赖系统扩展。
- 网络共享（SMB / NFS / AFP）本身没有 SMART，只有容量与使用率。

**2.1.1 做了哪些**

- **读取所有支持 NVMe SMART 的磁盘**，不再只读启动盘：内置 NVMe 与 **Thunderbolt / PCIe NVMe 外接盒**。
  启动盘仍显示大号 SSD 健康度区块；其他 NVMe 盘在「磁盘读写」行内显示健康度（`… · 健康度 98%`）
  与 tooltip，`--ssd` 会列出所有支持 SMART 的 NVMe 盘。
- **USB 盘明确标注**：存储卡底部显示「USB 盘不提供 SMART（Thunderbolt NVMe 可读）」，
  tooltip 与 `--disk` 输出 `SMART 不可用（桥接芯片不透传）`，不再让人误以为是漏读。
- 每块盘的 SMART 字段（健康度、累计读写、通电小时、上电次数、异常断电、备用块、温度）均已采集，
  供 Thunderbolt NVMe 外接盘使用。
- SSD 行做了合并（通电 + 上电一行，备用块 + 异常断电一行），存储卡高度不变（窗口仍 1020 × 932 pt）。

**注意**

- NVMe SMART 用户客户端是独占的：菜单栏 App 运行时持有该接口，另一个进程跑 `--ssd` / `--disk`
  读不到 SMART（诊断信息里会提示），请先退出菜单栏 App。若启动时被其他 SMART 工具占用，App 会每
  10 秒重试打开。
- 这不是「漏读」：macOS 就是没有把 USB 盘的 SMART 暴露给用户态。如果你也想要 USB SMART，可以同时装
  USBSmart 这类 DriverKit 工具；若需求多，本应用未来也可以做自己的 DriverKit 扩展（需要付费
  Developer ID、公证和一次性驱动授权）。
- Thunderbolt / PCIe NVMe 支持是按 IOKit 契约（`IOBlockStorageDevice` + `NVMe SMART Capable` →
  `NVMeSMARTLib`）实现的，已在内部 NVMe 上验证；本机没有 Thunderbolt NVMe 硬盘盒可实测，
  `--ssd` 会列出它检测到的所有设备，方便在那类机器上核对。

### 同时包含 2.1.0 的全部内容

卷 / 物理盘探测（USB 盘、SMB / NFS 共享、每盘读写）、面板高度动态测量、2.0 详细参数 UI、仅 arm64、
芯片 / 机型 / macOS / 运行时间、内存、逐接口网络、电池健康度、SSD SMART 与各项诊断命令。
