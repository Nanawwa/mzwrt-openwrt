#!/usr/bin/env bash
set -euo pipefail

reference="$(dirname "$0")/mzwrt-reference-packages.txt"
output=bin/targets/mediatek/filogic
profile=openwrt-mediatek-filogic-cmcc_rax3000m
manifest="$output/$profile.manifest"
image="$output/$profile-squashfs-sysupgrade.itb"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export LC_ALL=C

if [[ ! -s "$manifest" ]]; then
    echo "Build manifest is missing or empty: $manifest" >&2
    exit 1
fi

awk '{ sub(/\r$/, ""); print $1 }' "$manifest" | sort -u > "$work/packages"
awk '{ sub(/\r$/, ""); if (NF) print $1 }' "$reference" | sort -u > "$work/reference"
if [[ ! -s "$work/packages" || ! -s "$work/reference" ]]; then
    echo "Could not parse build or reference package manifest" >&2
    exit 1
fi
comm -23 "$work/reference" "$work/packages" > "$work/missing"
if [[ -s "$work/missing" ]]; then
    echo "Missing packages from the reference image:"
    cat "$work/missing"
    exit 1
fi
for package in kmod-mt7915e kmod-mt76-core kmod-mt76-connac kmod-mt7981-firmware \
    kmod-usb3 kmod-usb-storage kmod-usb-net-cdc-ether kmod-usb-net-rndis \
    kmod-usb-net kmod-mii fstrim f2fsck mwan3 luci-app-mwan3; do
    grep -Fx "$package" "$work/packages"
done

# The RAX3000M FIT embeds a 4 KiB-aligned SquashFS root filesystem.
offset="$(python3 - "$image" <<'PY'
import struct
import sys
from pathlib import Path

image = Path(sys.argv[1]).read_bytes()
for start in range(4096, len(image) - 96, 4096):
    if image[start:start + 4] != b"hsqs":
        continue
    version = struct.unpack_from("<HH", image, start + 28)
    size = struct.unpack_from("<Q", image, start + 40)[0]
    if version == (4, 0) and 96 <= size <= len(image) - start:
        print(start)
        break
else:
    sys.exit("SquashFS not found in sysupgrade image")
PY
)"
# GitHub-hosted runners do not grant the verifier permission to create device
# nodes such as /dev/console. They are irrelevant to the file and package
# checks below, so keep extracting after those non-fatal write errors.
fakeroot unsquashfs -offset "$offset" -no-xattrs -ignore-errors -d "$work/root" "$image"
root="$work/root"
test -s "$root/usr/lib/lua/luci/i18n/base.zh-cn.lmo"
test -s "$root/usr/lib/lua/luci/i18n/argon-config.zh-cn.lmo"
test -s "$root/www/luci-static/argon/css/base.css"
test -s "$root/www/luci-static/resources/view/status/include/15_cpuinfo.js"
grep -F "CPU 温度" "$root/www/luci-static/resources/view/status/include/15_cpuinfo.js"
test -x "$root/usr/bin/AdGuardHome"
test -x "$root/etc/init.d/openclash"
grep -F "luci.main.lang='zh_cn'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "luci.main.mediaurlbase='/luci-static/argon'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F '192.168.20.1' "$root/bin/config_generate"
grep -F "uci set firewall.@defaults[0].flow_offloading='0'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "uci set firewall.@defaults[0].flow_offloading_hw='0'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "uci del_list \"network.\${lan_bridge}.ports=lan3\"" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "uci set network.wan.device='lan3'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "uci set network.wan_usb.device='usb0'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "uci set network.wan_usb.proto='dhcp'" "$root/etc/uci-defaults/99-mzwrt-network"
grep -F 'uci add_list "firewall.${wan_zone}.network=wan_usb"' "$root/etc/uci-defaults/99-mzwrt-network"
grep -F "option use_policy 'balanced'" "$root/etc/config/mwan3"
grep -F "list use_member 'wan_usb_m1_w1'" "$root/etc/config/mwan3"
grep -Fx 'net.core.default_qdisc = fq_pie' "$root/etc/sysctl.d/98-mzwrt.conf"
grep -Fx 'vm.min_free_kbytes = 24576' "$root/etc/sysctl.d/98-mzwrt.conf"
jq -e '."luci-theme-argon".read.file["/bin/cat /sys/class/thermal/thermal_zone*/temp"] == ["exec"]' \
    "$root/usr/share/rpcd/acl.d/luci-theme-argon.json"
for module in mt7915e mt76 mt76-connac-lib mac80211 xhci-mtk-hcd crypto_safexcel \
    cdc_ether rndis_host usbnet mii; do
    path="$(find "$root/lib/modules" -type f \( -name "$module.ko" -o -name "$module.ko.gz" -o -name "$module.ko.zst" \) -print -quit)"
    test -n "$path"
    printf '%s\n' "$path"
done
sha256sum "$root/lib/firmware/regulatory.db"
echo "Verified $(wc -l < "$work/reference") original package names in the rebuilt image."
