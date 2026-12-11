# RAX3000M NAND 自维护构建

目标是 CMCC RAX3000M NAND。OpenWrt 基线为 24.10.8，目标设备为 `mediatek/filogic/cmcc_rax3000m`。

## 上游来源与复刻边界

恩山帖子明确链接 MzWrt 固件仓库。该公开仓库保存刷机文件、发布说明和 Actions workflow。它自身不包含 OpenWrt 源码树或内核驱动源码。Actions 日志显示其执行方式是检出 OpenWrt 24.10.8、检出私有 `mzwrt/config`、更新官方 feeds 以及 `mzwrt/package-lite`，然后套用私有配置编译。

当前账号对 `mzwrt/config` 仍收到 GitHub 404。2026 年 12 月 8 日的公开 Actions 日志和对应发布固件仍可用于复刻。官方 sysupgrade 固件 SHA-256 为 `1e577eb614e450b8983e26edeaac3f0b51f3269d9bb313d64fed4cb83eab7250`。已从其实际根文件系统提取已安装包清单、系统调优文件、默认初始化脚本、Argon 文件、OpenClash 与无线驱动信息。清单收录于 `build/mzwrt-reference-packages.txt`。

当前构建锁定 OpenWrt 提交 `0b795ce79e23b553aa184080c390f9ce92a2b6d4)，并锁定 MzWrt 插件 feed `mzwrt/package-lite` 提交 `ee89d50900fb167973ab434ed7853018e4ae099b`。上游 feed 提交固定在该次构建日志显示的 revision。日后更新时，先审核版本和 ABI，再有意更新这些 pin。

这可以复刻已公开可核验的 MzWrt 配置、包、插件版本及公开脚本效果。私有 `rax3000m.config` 和私有 DIY 脚本本身无法从 GitHub 404 取回，因此不能保证字节级重建原来的全部内核选项。工作流会把 `config.buildinfo`、`feeds.buildinfo`、镜像 manifest 和 SHA256 一并保存，方便后续逐版本比对。

## 无线与 USB 驱动核验

已刷入的 MzWrt 镜像使用 OpenWrt 24.10 内核驱动栈。固件包清单包括 `kmod-mt7915e`、`kmod-mt76-core`、`kmod-mt76-connac`、`kmod-mac80211`、`kmod-cfg80211`、`kmod-mt7981-firmware`、`mt7981-wo-firmware`、`kmod-thermal` 及 `kmod-hwmon-core`。网络卸载与硬件加密关联包包括 `kmod-nft-offload`、`kmod-crypto-hw-safexcel` 和 `eip197-mini-firmware`。配置从同一固定版本的 OpenWrt 源编译这些驱动。

原版同时具备 MT7981 xHCI、USB 2/3 与 USB 存储驱动，但**没有** USB 共享需要的 `kmod-usb-net`、`kmod-usb-net-cdc-ether`、`kmod-usb-net-rndis`、`kmod-mii`。新构建显式加入 ECM 与 RNDIS，并要求最终镜像同时存在 `cdc_ether`、`rndis_host`、`usbnet` 和 `mii` 模块。

另一个公开的 `MZwrt-RAx3000m-nand-Lite` 仓库是 2024 年的不同构建线。它使用 `kmod-mt_wifi`、`kmod-mediatek_hnat` 和 MediaTek 专用配置开关。当前 24.10.8 发布固件没有这些包，使用的是 `mt76/mt7915e`。因此不能把旧分支驱动模块直接塞进当前内核。新驱动需从锁定的同次源码和配置编译，不能混装其他固件的 kmod。

## MzWrt 功能与新增功能

构建复刻发布镜像内实际安装的 294 项包及其传递依赖，涵盖 Argon 主题、简体中文、OpenClash、AdGuardHome、USB 存储、BBR、fq_pie、zram、NTFS3、exFAT、ext4、Wi-Fi 和硬件加密依赖。另加 Tailscale、WoL、USB 共享及 mwan3 所需包。OpenClash、Argon 和 AdGuardHome 直接使用该次构建日志关联的公开 feed revision。

首启设置与上游脚本效果对齐，默认 LuCI 中文和 Argon 主题、上海时区、NTP、packet steering、conntrack 与 TCP 调优。`fstrim` 与 `f2fsck` 包也已纳入。上游说明建议定期运行 `fstrim`，公开镜像中没有发现定时任务配置，因此本构建提供命令但不擅自安排周期。新增 USB ECM/RNDIS、mwan3、LuCI mwan3、所需 iptables 包、Tailscale、WoL，并把默认 LAN 设为此前现场使用的 `192.168.20.1`。

双 WAN 默认使用 LAN3 上的校园网 `wan` 与 U30 Air ECM `wan_usb`。LAN3 从 `br-lan` 移出作为专用校园网口，LAN1、LAN2 和 Wi-Fi 保留为局域网。校园网优先级较高，U30 Air 通过 DHCP 接入，默认用 mwan3 按连接等权分流，并在任一路断线时把新连接切到仍在线的 WAN。LuCI mwan3 提供 `balanced`、`campus_first` 与 `usb_first` 策略。故障切换会影响新连接，既有连接通常需要应用重新连接。设备原有 WAN 插口在此配置中留空。ECM 网卡默认按 Linux 常见名称 `usb0` 配置，若当前内核枚举为其他名称，需在 LuCI 的网络接口页把 `wan_usb` 设备改成实际名称。mwan3 的链路检测使用 `223.5.5.5` 与 `119.29.29.29`。

为保留 mwan3 策略路由，软件与硬件 flow offloading 默认关闭。该设置与 MzWrt 发布镜像的原始首启脚本不同，双 WAN 的分流和故障切换优先于硬件卸载。各 WAN 的实际均衡效果、校园网认证兼容性和 U30 Air 的接口名称需在实机验证。

MzWrt 发布说明还记录了偏向体积的内核、关闭 memcg、MPTCP、io_uring、ELF core、Magic SysRq、DebugFS，以及 OpenSSL 关闭 compression、AFALG、devcrypto 并偏好 ChaCha。当前配置已加入能从公开 24.10.8 配置项直接确认的这些开关。Release 附件未包含 `config.buildinfo`，所以没有把这一部分描述成完整内核配置复原。

上游 `mzwrt/package-lite` 还含一份 `600-custom-change-txpower-and-dfs.patch`，会把 CN、US 等无线监管数据库的功率和 DFS 规则改到高于标准 OpenWrt 的值。为保持地区发射限制，本构建不应用这一射频功率覆盖，使用 OpenWrt 原版监管数据库。这是公开配置中已发现并明确保留标准值的一项差异。

## 构建和验收

推送 `Closure/**` 分支会启动 GitHub Actions，也可手动运行 workflow。构建完成前的验收脚本会：

- 将构建 manifest 与从上游 sysupgrade 提取的 294 项包清单逐项对比。
- 确认 Argon 主题资源、温度状态页、简体中文翻译、AdGuardHome、OpenClash、LAN 默认地址及调优文件实际进入镜像。
- 确认 USB ECM/RNDIS 内核模块进入最终文件系统，保留无线监管数据库校验和。
- 保存配置、feeds revision、manifest、sysupgrade、recovery 和 SHA256。

路由器 NAND 刷写步骤见 `Flash-NAND/README.md`。本次工作只构建固件，不操作路由器。
