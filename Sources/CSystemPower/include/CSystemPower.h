//
//  CSystemPower.h
//  WattMeter
//
//  免 root 的系统功率数据采集：
//   1) AppleSMC 用户客户端（PSTR / PDTR / PD0R 等 flt 功率键）
//   2) IORegistry: AppleSmartBattery（电池电压/电流、适配器参数、PowerTelemetryData）
//   3) IOPS: 电池电量、充放电状态、剩余时间、当前供电源
//
//  所有函数都可以从任意后台线程调用。
//

#ifndef CSYSTEMPOWER_H
#define CSYSTEMPOWER_H

#include <stdint.h>

/* 最多跟踪的网络接口数（en0 / en1 …） */
#define SP_MAX_NET_IFACES 8

/* 最多跟踪的物理磁盘数（内置 + 外接 USB / Thunderbolt） */
#define SP_MAX_DISKS 8

#ifdef __cplusplus
extern "C" {
#endif

typedef struct SPReading {
    /* ---- 电池 / 供电状态（IOPS + IORegistry） ---- */
    int32_t batteryInstalled;     // 是否有内置电池（台式机为 0）
    int32_t externalConnected;    // 是否接着电源
    int32_t isCharging;
    int32_t isCharged;

    /* ---- AppleSmartBattery.PowerTelemetryData（约 20s 才刷新一次，仅作兜底/取损耗） ---- */
    int32_t telemetryAvailable;
    double  systemPowerIn_mW;         // 适配器 -> 系统
    double  systemLoad_mW;            // 系统负载
    double  batteryPower_mW;          // 电池功率（符号含义随机型，仅作兜底）
    double  adapterEfficiencyLoss_mW; // 适配器/充电电路损耗估计
    double  systemVoltageIn_mV;       // 适配器输入电压（遥测，约 20 秒刷新）
    double  systemCurrentIn_mA;       // 适配器输入电流（遥测，约 20 秒刷新）

    /* ---- AppleSmartBattery.AdapterDetails ---- */
    int32_t adapterKnown;
    double  adapterRatedWatts;    // 适配器额定功率
    double  adapterVoltage_mV;
    double  adapterCurrent_mA;
    char    adapterName[128];

    /* ---- USB-C 对外供电分轨（D1..D4，逐通道） ---- */
    int32_t portRailCount;
    double  portRailPower_W[4];

    /* ---- 适配器输入电压 / 电流（SMC VD0R / ID0R） ---- */
    int32_t smcHasInputRails;
    double  smcInputVoltage_V;
    double  smcInputCurrent_A;

    /* ---- 电池电气量（AppleSmartBattery） ---- */
    double  batteryVoltage_mV;
    double  batteryAmperage_mA;   // 有符号：Apple 约定负值=放电
    double  socPercent;           // 0-100，-1 表示未知
    double  timeRemainingMinutes; // <0 表示未知/不限
    char    powerSourceState[32]; // "AC Power" / "Battery Power" / "Unknown"

    /* ---- 电池容量 / 健康度 / 循环次数（AppleSmartBattery + IOPS） ---- */
    int32_t batteryCapacityAvailable;      // 设计容量与满充容量都读到才置 1
    double  batteryDesignCapacity_mAh;     // DesignCapacity（出厂设计容量）
    double  batteryFullChargeCapacity_mAh; // AppleRawMaxCapacity（回退 NominalChargeCapacity / MaxCapacity）
    int32_t batteryCycleCount;             // CycleCount，-1 表示未知
    int32_t batteryDesignCycleCount;       // DesignCycleCount9C，-1 表示未知
    char    batteryHealth[40];             // IOPS BatteryHealth（"Good" / "Fair" / "Poor"）
    char    batteryHealthCondition[40];    // IOPS BatteryHealthCondition（"Normal" / "Service Battery"）

    /* ---- 芯片分项功率（W，读不到为 NaN；来自 IOReport Energy Model） ---- */
    int32_t cpuPowerAvailable;
    int32_t gpuPowerAvailable;
    int32_t anePowerAvailable;
    int32_t dramPowerAvailable;
    double  cpuPowerW;
    double  gpuPowerW;
    double  anePowerW;
    double  dramPowerW;

    /* ---- 内存（host_statistics64 + sysctl） ---- */
    int32_t memoryAvailable;
    double  memoryTotalBytes;
    double  memoryUsedBytes;      // App + Wired + Compressed
    double  memoryAppBytes;
    double  memoryWiredBytes;
    double  memoryCompressedBytes;
    double  memoryCachedBytes;    // 可回收（external + purgeable）
    double  swapTotalBytes;
    double  swapUsedBytes;

    /* ---- 网络（sysctl NET_RT_IFLIST2，累计字节数） ---- */
    int32_t networkAvailable;
    int32_t netInterfaceCount;    // 参与统计的 en* 接口数（已连上 / 有流量）
    double  netInBytes;           // 所有接口合计：开机以来累计流入
    double  netOutBytes;          // 所有接口合计：开机以来累计流出
    double  netLinkBps;           // 主用接口的连接速率（bit/s），0 表示未知
    char    netPrimaryName[16];   // 主用接口名（en0 / en1 …）

    /* ---- 每个网络接口的明细（按接口序号排列） ---- */
    int32_t netDetailCount;                          // 实际写入的条数（≤ SP_MAX_NET_IFACES）
    char    netNames[SP_MAX_NET_IFACES][16];
    int32_t netIsWiFi[SP_MAX_NET_IFACES];
    int32_t netIsUp[SP_MAX_NET_IFACES];
    double  netInBytesPerInterface[SP_MAX_NET_IFACES];
    double  netOutBytesPerInterface[SP_MAX_NET_IFACES];
    double  netLinkBpsPerInterface[SP_MAX_NET_IFACES];

    /* ---- SSD SMART（NVMe log page 0x02，用户态可读，不需要 root） ---- */
    int32_t ssdSmartAvailable;
    char    ssdModel[64];          // Model Number
    double  ssdPercentUsed;        // 寿命已用百分比
    double  ssdAvailableSpare;     // 可用备用块百分比
    double  ssdSpareThreshold;     // 备用块告警阈值
    double  ssdNvmeTempC;          // NVMe 上报温度
    double  ssdReadBytes;          // 累计读取字节数（Data Units Read × 512000）
    double  ssdWriteBytes;         // 累计写入字节数
    double  ssdPowerOnHours;
    double  ssdPowerCycles;
    double  ssdUnsafeShutdowns;
    int32_t ssdCriticalWarning;    // critical warning 位图

    /* ---- 每块盘的 NVMe SMART（内置 + Thunderbolt / PCIe 直连 NVMe） ---- */
    int32_t diskSmartAvailable[SP_MAX_DISKS];
    double  diskSmartPercentUsed[SP_MAX_DISKS];
    double  diskSmartReadBytes[SP_MAX_DISKS];
    double  diskSmartWriteBytes[SP_MAX_DISKS];
    double  diskSmartPowerOnHours[SP_MAX_DISKS];
    double  diskSmartPowerCycles[SP_MAX_DISKS];
    double  diskSmartUnsafeShutdowns[SP_MAX_DISKS];
    double  diskSmartAvailableSpare[SP_MAX_DISKS];
    double  diskSmartNvmeTempC[SP_MAX_DISKS];

    /* ---- 磁盘 I/O（IOBlockStorageDriver.Statistics，累计字节数） ---- */
    int32_t diskAvailable;
    int32_t diskCount;       /* 参与统计的物理磁盘数量 */
    double  diskReadBytes;   /* 开机以来累计读取字节数（所有物理盘合计） */
    double  diskWriteBytes;  /* 开机以来累计写入字节数 */
    double  diskReadOps;
    double  diskWriteOps;

    /* ---- 每块物理磁盘（内置 + 外接 USB / Thunderbolt；磁盘映像不计入） ---- */
    int32_t physicalDiskCount;
    char    diskBSD[SP_MAX_DISKS][16];          // disk0 / disk4 …
    char    diskModel[SP_MAX_DISKS][64];        // APPLE SSD AP0256Z / RTL9210B-CG
    char    diskVendor[SP_MAX_DISKS][32];       // Apple / Realtek
    char    diskInterconnect[SP_MAX_DISKS][24]; // Apple Fabric / USB / Thunderbolt
    int32_t diskIsExternal[SP_MAX_DISKS];       // 1 = 外接
    int32_t diskIsRemovable[SP_MAX_DISKS];      // 1 = 可移除介质
    double  diskSizeBytes[SP_MAX_DISKS];        // 整盘容量
    double  diskReadBytesPerDisk[SP_MAX_DISKS];
    double  diskWriteBytesPerDisk[SP_MAX_DISKS];
    double  diskReadOpsPerDisk[SP_MAX_DISKS];
    double  diskWriteOpsPerDisk[SP_MAX_DISKS];

    /* ---- 温度（°C，读不到为 NaN） ---- */
    double  cpuTempC;      // Tp* 集群传感器取最大；Intel 回退 TC0P/TC0D
    double  gpuTempC;      // Tg0D / Tg0B / Tg0P，Intel TG0P
    double  ssdTempC;      // TH0x / TH0a..TH0p
    double  batteryTempC;  // TB0T / TB1T
    double  platformTempC; // Ts0P / Ts1P / TsOP

    /* ---- 风扇（F0Ac / F0Mn / F0Mx） ---- */
    int32_t fanAvailable;
    int32_t fanCount;        /* 识别到的风扇数量（0..4） */
    double  fanRPM;          /* 多风扇时取最大值 */
    double  fanMinRPM;
    double  fanMaxRPM;
    double  fanTargetRPM;

    /* ---- 分项功率（笔记本机型可用） ---- */
    int32_t displayAvailable;     // 内置屏幕背光是否可读
    double  displayPower_W;       // SMC PDBR / PBwo / PBLR
    int32_t portTelemetryAvailable;
    double  portPower_W;          // PowerOutDetails 汇总（对外供电，W）

    /* ---- AppleSMC ---- */
    int32_t smcAvailable;
    int32_t smcHasSystemPower;      // PSTR
    int32_t smcHasAdapterPower;     // PDTR
    int32_t smcHasDesktopInputPower;// PD0R（台式机 DC 输入）
    double  smcSystemPower_W;
    double  smcAdapterPower_W;
    double  smcDesktopInputPower_W;
} SPReading;

typedef struct SPReader SPReader;

/* 创建/销毁读取器（内部会保持 AppleSMC 连接与 AppleSmartBattery 服务句柄） */
SPReader *sp_reader_create(void);
void      sp_reader_destroy(SPReader *reader);

/* 采集一次。返回 0 表示成功（部分字段可能缺失）。 */
int32_t sp_reader_read(SPReader *reader, SPReading *out);

/* 读取任意 SMC flt 键；返回 0 表示成功。用于扩展/调试。 */
int32_t sp_reader_read_smc_float(SPReader *reader, const char *key, double *out);

/* 该 SMC 键是否存在且为 flt 类型；返回 1/0。 */
int32_t sp_reader_smc_key_exists(SPReader *reader, const char *key);

/* 把所有风扇相关 SMC 键（F*）的名称、类型、数值写入缓冲区，供诊断使用。
   返回写入的字节数（不含结尾 0）。 */
int32_t sp_reader_dump_fan_keys(SPReader *reader, char *buffer, int32_t size);

/* 导出 IOReport 能耗通道（诊断 CPU/GPU/ANE/DRAM 读数用）。 */
int32_t sp_reader_dump_energy_channels(SPReader *reader, char *buffer, int32_t size);

/* 把 AppleSmartBattery 里与容量 / 循环 / 健康相关的键值写成文本（诊断用） */
int32_t sp_reader_dump_battery_keys(char *buffer, int32_t size);

/* 把挂载卷的设备（如 "/dev/disk3s1s1"、"disk4s1"）解析成物理整盘 BSD 名（disk0 / disk4）。
   网络卷或解析失败返回 0。 */
int32_t sp_resolve_physical_disk(const char *device, char *out, int32_t len);

#ifdef __cplusplus
}
#endif

#endif /* CSYSTEMPOWER_H */
