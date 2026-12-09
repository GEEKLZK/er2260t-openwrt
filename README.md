# TL-ER2260T 固件编译（GitHub Actions + qualcommax 移植）

在 GitHub Actions 上为 **TP-Link TL-ER2260T**（IPQ8070A / 512MB / 128MB NAND）编译 OpenWrt。
上游任何树都没有这台机器，所以本仓库**自带移植**（`port/`），CI 在编译前把它应用到源码树上。

## 1. 设备事实（来自原厂固件的现场取证）

| 项 | 值 |
|---|---|
| SoC | Qualcomm IPQ8070A（4×Cortex-A53，最高 2208 MHz） |
| 内存 | 512 MiB（`dmesg`：399240 kB 可用） |
| 闪存 | 128 MiB ESMT PSR1GA30DT，SLC，2 KiB 页 / 128 KiB 块 |
| 分区 | mtd0 SBL1 / mtd1 MIBIB / mtd2 QSEE / mtd3 QTSEC / mtd4 CDT / mtd5 DDRPARAM / mtd6 APPSBL / mtd7 APPSBLENV / mtd8 ART / mtd9 TRAINING / **mtd10 rootfs 121 MiB UBI** |
| 网口 | eth0–eth3 = GE LAN（dp1–dp4），eth4 = SFP2/10G（dp5，WAN），eth5 = SFP1/10G（dp6，LAN） |
| 原厂 | OpenWrt 19.07-SNAPSHOT r12659 / kernel 5.4.164（lean 风格，NSS 全套） |
| 引导 | `u-boot_mod` v22.06.01（带 Web 恢复页）+ 高通 SBL1 |

## 2. 移植内容（`port/`）

```
port/
├── apply-port.sh                                  # 幂等应用脚本（CI 调用）
├── device-block.mk                                # 追加到 image/ipq807x.mk 的设备定义
└── target/linux/qualcommax/
    ├── files/arch/arm64/boot/dts/qcom/ipq8070-tl-er2260t.dts   # 板级 DTS
    └── ipq807x/base-files/etc/board.d/09_er2260t.sh            # 网口/LED 默认值
```

`apply-port.sh` 做四件事（可重复执行）：
1. DTS 覆盖到内核 dts 目录（`files/` 会被 OpenWrt 覆盖进内核树），并在 `dts/` 留一份副本；
2. 安装 `09_er2260t.sh`（在 `02_network` 之后运行，不改动上游文件）；
3. 往 `image/ipq807x.mk` 追加 `Device/tplink_tl-er2260t`（DTS + FitImage + UbiFit，128k/2048）；
4. 自检，缺任何一项直接失败。

设备定义要点：

```make
DEVICE_DTS := ipq8070-tl-er2260t
SOC := ipq8070
BLOCKSIZE := 128k
PAGESIZE := 2048
DEVICE_DTS_CONFIG := config@hk07        # FIT 内部 config 名，任意字符串
DEVICE_PACKAGES += -kmod-ath11k-ahb -wpad-openssl kmod-i2c-gpio kmod-sfp
```

网口：LAN = `eth0 eth1 eth2 eth3 eth5`，WAN = `eth4`（SFP2）。

## 3. 推送到 GitHub 并编译

```powershell
# 1) 本地提交
cd <本目录>
git init
git add -A
git commit -m "TL-ER2260T: qualcommax port + CI"
git branch -M main
git remote add origin https://<你的用户名>:<TOKEN>@github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

或直接用 `push.ps1 -Repo owner/name -Token ghp_xxx`（会自动把 origin 洗成无凭据地址）。

2) 打开仓库 → **Actions** → 左侧 `Build OpenWrt · TP-Link TL-ER2260T` → **Run workflow**。
3) 默认源码 `coolsnowwolf/lede@master`（NSS 全套）；也可填 `source_repo` / `source_branch` 换树。
4) 编译完在 Run 页底部 **Artifacts** 下载 `openwrt-tl-er2260t-<n>.zip`。

打 `v*` 标签推送会自动构建并发布 Release：

```powershell
git tag v1.0.0; git push origin v1.0.0
```

## 4. 参数

| 输入 | 说明 |
|---|---|
| `source_repo` | 源码 `owner/repo`，留空 = `coolsnowwolf/lede` |
| `source_branch` | 分支/标签，留空 = `master` |
| `extra_packages` | 额外包，空格分隔，如 `luci-app-samba4 strongswan-full` |
| `make_jobs` | 编译并发，留空 = `nproc` |

## 5. 产物与刷机

- `*sysupgrade.bin`：日常升级（UBI/FIT，直接写 `rootfs` 分区）
- `*factory.ubi`（若生成）：恢复用
- CI 会检查镜像 < 121 MiB（rootfs 分区容量），超了直接失败

刷机（推荐先在原厂 Web 恢复页或 SSH 下备份）：

```sh
sysupgrade -n /tmp/openwrt-...-sysupgrade.bin
```

设备上的升级逻辑：`nand_do_upgrade` 写 `rootfs` 卷（与 cmcc_rm2-6 等 NAND 机型一致）。

**回滚**：本机已备份全部 11 个分区到 `backup-20261209-143650\`（含 `mtd0`–`mtd10` 与 `MANIFEST.txt` 校验）。
最坏情况下用 U-Boot 的 Web 恢复页（192.168.1.1，开机按住 reset 或上电即访问）上传原厂镜像恢复。

## 6. 已知风险（首次跑 CI 可能要迭代 1–3 轮）

1. **DTS 兼容性**：DTS 来自 5.4 时代的移植，lean 现在是 6.18（`KERNEL_PATCHVER:=6.18`）。个别 label/属性名可能需按 6.18 调整，编译日志会直接指出。
2. **`config@hk07`**：FIT 的 config 名由 `scripts/mkits.sh` 自由生成，不需要内核里存在同名节点；若某棵树报错，改成 `config@1` 即可。
3. **NSS 驱动**：10G 口与 PPPoE 加速依赖 `kmod-qca-nss-*`，lean 有全套；若 `nss-dp` 未绑定，先看 `dmesg | grep -i nss`。
4. **MAC 地址**：原厂 ART（mtd8）是空的（全 0xFF），MAC 存在 APPSBL 里。新固件首次启动 MAC 可能随机，需在 `/etc/config/network` 里写死或后续用 nvmem 从 APPSBL 读。
5. **无 WiFi**：本机没有无线芯片，设备定义已剥掉 `kmod-ath11k-ahb` / `wpad-openssl`，不要装无线包。
