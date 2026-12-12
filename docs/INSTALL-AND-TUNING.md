# Install and tune the RAX3000M NAND image

## Before flashing

1. Confirm the router is the RAX3000M **NAND** model. Do not use this image on the eMMC model.
2. Download the sysupgrade image, manifest, `config.buildinfo`, `feeds.buildinfo`, and `SHA256SUMS` from the same GitHub Actions artifact.
3. Verify the image with `sha256sum -c SHA256SUMS`.
4. Back up the current configuration and recovery files. Keep a known recovery route available before changing bootloader or NAND partitions.

## First boot network

The default LAN address is `192.168.20.1`.

- Connect the campus uplink to LAN3. It gets an address by DHCP from the already-authenticating upstream router.
- Set the U30 Air USB networking mode to CDC-ECM, connect it to the RAX3000M USB port, and confirm the U30 Air itself has mobile data service. Its interface is configured as DHCP on `usb0`.
- LAN1, LAN2, and Wi-Fi remain on the LAN bridge.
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
