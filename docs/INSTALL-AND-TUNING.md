# Install and tune the RAX3000M NAND image

## Before flashing

1. Confirm the router is the RAX3000M **NAND** model. Do not use this image on the eMMC model.
2. Download the recovery image, sysupgrade image, NAND preloader/FIP pairs, manifest, `config.buildinfo`, `feeds.buildinfo`, and `SHA256SUMS` from the same GitHub Actions artifact.
3. Verify the image with `sha256sum -c SHA256SUMS`.
4. Back up the current configuration and factory data, including Wi-Fi calibration and MAC address data. Keep a known recovery route available before changing bootloader or NAND partitions.

## Which image to use

- If the router already runs a compatible OpenWrt build, use only the `squashfs-sysupgrade.itb` image through LuCI System → Backup / Flash Firmware, or upload it to `/tmp` and run `sysupgrade -T` before `sysupgrade`. A sysupgrade image is not an initial-install image for the vendor firmware.
- For first installation from vendor firmware, first establish the exact NAND board and memory type, then follow a device-specific recovery procedure to boot the `initramfs-recovery.itb`. The preloader and FIP files are bootloader components. They are not routine upgrade files. Use only the NAND pair matching the board's DDR type. Never flash the eMMC pair on NAND hardware, or guess DDR3 versus DDR4.
- From the temporary recovery system, confirm the model, NAND layout, and running initramfs before installing the sysupgrade image. Do not write preloader/FIP or erase NAND by copying generic commands without confirming the board's actual partition map and recovery method.
- The build artifact includes both NAND DDR3 and DDR4 preloader/FIP pairs for identification and recovery planning. They are alternatives, not a set to flash together.

## First boot network

The default LAN address is `192.168.20.1`.

- Connect the already-authenticating campus upstream router to the dedicated WAN port. The router receives an address by DHCP.
- Set the U30 Air USB networking mode to CDC-ECM and connect it to the RAX3000M USB port. Confirm the U30 Air is sharing its mobile data connection. On the tested RAX3000M and ZTE CDC Ethernet device, the interface is `eth2` and uses DHCP.
- LAN1, LAN2, LAN3, and Wi-Fi remain on the LAN bridge. LAN3 is available for the Debian host.
- mwan3 uses equal weights for new connections. It checks both links and stops assigning new connections to a link that fails its health checks. Existing sessions can reconnect when their selected WAN drops.
- Test with two or more simultaneous downloads or clients to see combined aggregate use. A single TCP flow remains on one uplink.

If the physical LAN labels do not match the detected interface mapping on your unit, use serial/U-Boot recovery and verify the switch port mapping before relying on the WAN setup.

## Wi-Fi and radio tuning

Start with the calibrated radio data, the correct regulatory country for the test location, automatic channel selection, and 80 MHz on 5 GHz. Measure coverage, throughput, packet loss, and latency at the same client positions before changing one setting at a time.

The firmware does not write an EEPROM or calibration override. For controlled power experiments, use a reversible runtime `iw`/UCI setting supported by the running driver, record the original value, and restore it after each comparison. The driver and radio calibration may clamp requested power. A higher AP transmit setting can reduce uplink balance because client devices transmit at lower power.

For broad stable coverage, placement, clean channels, and 5 GHz channel width usually matter more than a high configured power value. Test 160 MHz only where the router, client, channel availability, and interference conditions support it.

## IPv6

IPv6 packages are included. The campus DHCP router or U30 Air must actually supply IPv6 connectivity or a delegated prefix before clients can use routed IPv6. Check each WAN separately. Do not advertise a LAN prefix until the router has a valid upstream prefix or a deliberate ULA-only plan.

mwan3 policy in the core image balances IPv4. IPv6 path selection should be configured only after confirming which uplinks provide a usable IPv6 route and prefix delegation.

## UPnP

UPnP components are present for games and applications that request port mappings. The service is not enabled by the first-boot setup. Enable it only for the trusted LAN zone and check the resulting mappings in LuCI. UPnP on this router cannot create an inbound path through an upstream NAT that does not forward the requested port.

## Traffic accounting

`nlbwmon` and its LuCI page provide per-host traffic accounting. Keep accounting intervals and history appropriate for the 128 MB NAND overlay. Avoid high-frequency graph databases on internal flash.

## Remote access and Wake-on-LAN

- Enroll the router in your Tailscale network and confirm remote access before relying on it.
- `luci-app-wol` and `etherwake` provide the fallback WoL route from the router LAN.
- Install the UU Remote WOL router helper independently from its upstream project if you want its service. It is not a boot dependency of this firmware.

## Optional applications

OpenClash and AdGuardHome are omitted from this core image. Add either later through a separately verified package build, then review free overlay space and memory before enabling both.

## Performance controls

- mwan3 policy routing is the default, so software and hardware flow offload are disabled. This preserves policy routing behavior. Benchmark throughput and CPU load under the same dual-WAN policy before changing it.
- Packet steering is enabled.
- BBR and FQ-PIE are available for router-originated TCP and queueing experiments. BBR does not set the congestion control used by client devices, and changing the default qdisc does not replace WAN shaping. Use SQM only after measuring loaded latency because it can reduce maximum throughput and may interact with vendor acceleration.
- The image uses the upstream open-source wireless driver. A separate vendor-driver build should be treated as a different firmware line because kernel ABI, feeds, and acceleration behavior differ.

## Acceptance checks

Check both WAN interfaces, mwan3 status, and IPv4 reachability after first boot. Confirm each WAN can carry traffic independently by unplugging the other uplink. Then test concurrent traffic, DNS, IPv6 availability, Wi-Fi in the main use areas, Tailscale from outside the LAN, and WoL. Keep observations for idle latency, loaded latency, throughput, packet loss, radio stability, and memory/overlay free space.
