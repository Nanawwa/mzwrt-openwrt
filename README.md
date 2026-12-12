# RAX3000M NAND cloud build

This repository builds an OpenWrt 25.12.6 image for the CMCC RAX3000M NAND model through GitHub Actions. The source tag and resolved commit are pinned in the workflow.

The default image contains the LuCI web server and full network, wireless, status, and system pages in Simplified Chinese with Argon, two-WAN load balancing and failover, USB CDC-ECM/RNDIS drivers, Tailscale, IPv6 client/server support, nlbwmon traffic accounting, UPnP packages, and standard Wake-on-LAN tools. UPnP is installed but remains disabled until deliberately configured.

AdGuardHome and OpenClash are not built into the core image. They can be added in a later optional package build. The UU Remote WOL helper stays separately installable, with LuCI WoL and `etherwake` as the fallback.

Read [the install and tuning guide](docs/INSTALL-AND-TUNING.md) before flashing. GitHub Actions artifacts include the sysupgrade image, package manifest, build configuration, feed revisions, guide, and SHA256SUMS.

## Cloud build

Open Actions, select “RAX3000M NAND cloud build”, then choose “Run workflow”.

The `Closure/rax3000m-experience-build` branch also starts the build when pushed.

## Network layout

- The campus upstream router uses the dedicated WAN port and supplies DHCP after its own authentication.
- U30 Air connects over USB in CDC-ECM mode. On the tested ZTE CDC Ethernet device it appears as `eth2` and supplies DHCP when Internet sharing is enabled.
- LAN1, LAN2, LAN3, and Wi-Fi remain on the LAN bridge. LAN3 is available for the Debian host.
- mwan3 distributes new IPv4 connections across both WAN links and removes failed links from the policy.
- Single connections use one WAN at a time. Link aggregation across one connection requires a remote multipath endpoint.

The campus upstream router remains responsible for its own authentication.
