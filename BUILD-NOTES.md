# 构建说明与核验记录（自维护 / 二改 MzWrt）

> 目标设备：CMCC RAX3000M **NAND**（MediaTek MT7981 / Filogic / aarch64_cortex-a53）
> 基线：OpenWrt **24.10.8**
> 上位参考：MzWrt `v24.10.8-20261208053307`（2026-12-07 发布）

---

## 1. 先说结论：MzWrt 没有公开源码，只能"复刻构建 + 加料"

对 `mzwrt/mzwrt-openwrt` 逐层核验的结果：

| 核验项 | 结果 |
|---|---|
| 仓库内容（`git/trees/main?recursive=1`） | 只有 `.github/workflows/`、`build/`（config+脚本）、`Flash-NAND/`、`Flash-EMMC/`、`README.md`、`release_notes.txt`、`LICENSE`。**没有 OpenWrt 源码树，没有驱动代码，没有 patches 目录** |
| 其官方 workflow（`v24.10.8-20261208053307` 标签） | 先 `git clone -b v24.10.8 https://github.com/openwrt/openwrt.git`，再从**私有仓库 `mzwrt/config`** 检出 `mzwrt-openwrt/{version.conf,diy1.sh,diy2.sh,rax3000m.config}` 应用 |
| `mzwrt/config` 可访问性 | 对当前账号 **404**（私有） |
| `mzwrt/mzwrt-25-12` | 公开，但同样只有 workflow + 刷机说明，无源码/配置 |

**结论**：所谓"独家驱动 / 深度定制内核"，其载体是私有仓库里的 `rax3000m.config` 与 `diy1.sh`/`diy2.sh` 补丁脚本。
所以"直接给它加一个驱动"在物理上不存在（没有源码可改）。
唯一可复刻的路径 = **同一个上游 tag + 我们自己重写 config/脚本 + 额外打开 USB 模块**，即本仓库所做的事。

---

## 2. 反推：用公开发布产物确定 MzWrt 真实内核模块清单

`gh release download v24.10.8-20261208053307 -p packages.tar.gz` 拿到的 `packages.tar.gz`
是 `bin/targets/mediatek/filogic/packages` 的打包，共 **131 个 ipk**（= 该固件实际编入的
目标平台包与内核模块）。核验结果：

- USB 主机侧**齐全**：`kmod-usb-core / kmod-usb-xhci-hcd / kmod-usb-xhci-mtk / kmod-usb3 /
  kmod-usb2 / kmod-usb-storage{,-extras,-uas}`
- USB 网络侧**一个都没有**：无 `kmod-usb-net`、无 `kmod-mii`、无 `kmod-usb-net-cdc-ether`、
  无 `kmod-usb-net-rndis`
- mwan3 所需：无 `kmod-ipt-conntrack-extra`、无 `kmod-ipt-ipopt`（这正是 `mwan3` 装不全的原因）

再用 kernel ipk 里的 `lib/modules/6.6.144/modules.builtin` 交叉核验：

```
tar -xOf kernel_6.6.144~92fcd3956ad2d991ee4a5c7253afbd0b-r1_aarch64_cortex-a53.ipk ./data.tar.gz > data.tar.gz
tar -xzf data.tar.gz
# modules.builtin 共 236 行；grep -i 'usb' → 0 命中
```

**所以 USB 网络栈在该固件里既不是模块、也不是内建**——不是"没加载"，是根本没有。
强塞官方 `cdc_ether.ko` 时，内核版本串是 `6.6.144~92fcd3956ad2d991ee4a5c7253afbd0b`
（由**内核配置**派生的 hash），与官方发行版不一致 → 模块符号/vermagic 不匹配 → panic。
**这条 hash 也是唯一判据：任何跨构建混装 kmod 都会 panic，只能同一次编译产出。**

---

## 3. 本仓库构建了什么

- 基线：上游 `openwrt/openwrt` **v24.10.8**（与 MzWrt 同一 tag，同一 target/profile）
- 设备：`cmcc_rax3000m`（NAND）
- 新增：`kmod-usb-net-cdc-ether`（U30 Air 首选 ECM）、`kmod-usb-net-rndis`（手机/随身WiFi）、
  `kmod-nf-nathelper-extra`、`mwan3` + `luci-app-mwan3` + `iptables-mod-conntrack-extra`/`-ipopt`
- 保留（MzWrt 已公开说明的优化）：BBR、`fq_pie`、`packet_steering`、
  `tcp_slow_start_after_idle=0`、`tcp_mtu_probing=1`、`nf_conntrack_max=32768`、`vm.min_free_kbytes`
- 保留常用能力：Tailscale、WoL（`etherwake` + `luci-app-wol`）、USB 存储（ext4/ntfs3/exfat/vfat）
- 默认 LAN：`192.168.20.1`（与现场一致）
- 依赖解析按上游 Kconfig 真实求值：`kmod-usb-net-cdc-ether` 自动带出 `kmod-usb-net` + `kmod-mii`

---

## 4. 明确**没有**复刻的部分（避免误判）

| MzWrt 特性 | 状态 | 原因 |
|---|---|---|
| "体积优先"的内核裁剪（关 memcg / MPTCP / io_uring / coredump 等） | ❌ 未复刻 | 需要私有 `rax3000m.config` 里的内核片段；只能看到结果（`modules.builtin`），无法安全反推全量 `.config` |
| OpenClash + AdGuardHome 集成、内置 tuning 文本 | ❌ 未包含 | 属私有 diy 脚本产物；如需可后续单独加包 |
| elc 主题、CPU/WiFi 温度显示等补丁 | ❌ 未包含 | 私有补丁，仓库内无痕迹 |
| 软/硬 flow offloading 默认开启 | ⚠️ 默认关闭 | 与 `mwan3` 按 WAN 策略分流冲突（卸载会绕过策略路由），需要时在 LuCI 手动开 |

**结论**：本固件 = 上游 24.10.8 + 可核验的调优 + USB/mwan3 能力。
它不是 MzWrt 的二进制等价物，但目标功能（U30 有线共享 + 双 WAN）能在它上面真正跑通。

---

## 5. 双 WAN 配置（刷入后手动做一次）

```
1. U30 Air 管理页把 USB 模式固定为 CDC-ECM（自动/ECM 均可，避免 RNDIS 抖动）
2. 插上 U30，确认出现网卡：ls /sys/class/net；dmesg | grep -i cdc
   正常会多出 usb0（有时 eth2）
3. LuCI → 网络 → 接口 → 新建 wan_u30：协议 DHCP，设备 usb0（或 eth2）
4. LuCI → 网络 → MultiWAN 管理器：wan 与 wan_u30 都加入，设权重/健康检查
5. 防火墙把 wan_u30 归到 wan 区域
```

**禁忌**：不要再从任何官方源装 `kmod-*`（含 `cdc_ether`/`usbnet`/`mii`），版本串必然不同 → panic。
需要额外内核模块时，改 `build/rax3000m.config` 重新构建一次，从同一次产物里拿 `packages.tar.gz`。

---

## 6. 构建与下载

- 推送 `Closure/**` 分支或手动 `workflow_dispatch` 触发
- 产物：Actions Artifacts（30 天）+ 自动 Release（长期）
- 关键校验步骤（编译后自动执行）：确认 `cdc_ether.ko`/`usbnet.ko`/`rndis_host.ko` 已生成，
  且镜像 manifest 内含 `kmod-usb-net-cdc-ether`、`mwan3`、`luci-app-mwan3` 等
- 刷机：用 Release 里的 `*squashfs-sysupgrade.itb`，先读 `Flash-NAND/README.md`，
  刷前 `cat /proc/mtd` 确认 `mtd0 = ubi`（NAND），并 `sysupgrade -b` 备份到电脑