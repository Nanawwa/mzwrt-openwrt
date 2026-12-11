#!/usr/bin/env bash
set -euo pipefail

build_config="$(cd "$(dirname "$0")" && pwd)"
source "$build_config/version.conf"

# Use the same published package recipes, pinned to the last commit before
# the upstream build. Only index the directories used by that build.
feed_dir="$(dirname "$PWD")/mzwrt-package"
git init "$feed_dir"
git -C "$feed_dir" remote add origin https://github.com/mzwrt/package-lite.git
git -C "$feed_dir" config remote.origin.promisor true
git -C "$feed_dir" config remote.origin.partialclonefilter blob:none
git -C "$feed_dir" sparse-checkout set \
    luci-theme-argon luci-app-openclash luci-app-adguardhome wireless-regdb
git -C "$feed_dir" fetch --filter=blob:none --depth=1 origin "$MZWRT_PACKAGE_COMMIT"
git -C "$feed_dir" checkout --detach FETCH_HEAD
test "$(git -C "$feed_dir" rev-parse HEAD)" = "$MZWRT_PACKAGE_COMMIT"

cp "$build_config/mzwrt-feeds.conf" feeds.conf
printf 'src-link mzwrt_package %s\n' "$feed_dir" >> feeds.conf
./scripts/feeds update -a
./scripts/feeds install -a -p packages
./scripts/feeds install -a -p luci
./scripts/feeds install -a -p routing
./scripts/feeds install -a -p telephony
./scripts/feeds install -p mzwrt_package luci-theme-argon luci-app-openclash luci-app-adguardhome

# The matching Argon sources contain the status widget. Restore the same
# scoped read permissions and title that the upstream build applied.
argon="$feed_dir/luci-theme-argon"
acl="$argon/root/usr/share/rpcd/acl.d/luci-theme-argon.json"
jq '."luci-theme-argon".read.file = {
    "/bin/cat /sys/class/thermal/thermal_zone*/temp": ["exec"],
    "/bin/cat /sys/class/hwmon/hwmon*/temp1_input": ["exec"],
    "/usr/bin/head -1 /proc/stat": ["exec"]
}' "$acl" > "$acl.new"
mv "$acl.new" "$acl"
widget="$argon/htdocs/luci-static/resources/view/status/include/15_cpuinfo.js"
sed -i "s/title: _('CPU'),/title: 'CPU',/" "$widget"
grep -F "title: 'CPU'," "$widget"

# Keep the address used by the deployed NAND build.
generator=package/base-files/files/bin/config_generate
grep -F '"192.168.1.1"' "$generator"
sed -i 's/192\.168\.1\.1/192.168.20.1/g' "$generator"

overlay=package/base-files/files
install -D -m 0755 "$build_config/99-mzwrt-network" "$overlay/etc/uci-defaults/99-mzwrt-network"
install -D -m 0644 "$build_config/98-mzwrt.conf" "$overlay/etc/sysctl.d/98-mzwrt.conf"
install -D -m 0644 "$build_config/mwan3" "$overlay/etc/config/mwan3"
install -D -m 0644 "$build_config/openclash-tuning.txt" "$overlay/etc/mzwrt/openclash-tuning.txt"

cp "$build_config/rax3000m.config" .config
make defconfig

for option in \
    TARGET_mediatek_filogic_DEVICE_cmcc_rax3000m \
    KERNEL_CC_OPTIMIZE_FOR_SIZE \
    LUCI_LANG_zh_Hans \
    PACKAGE_luci-theme-argon PACKAGE_luci-i18n-base-zh-cn \
    PACKAGE_luci-app-openclash PACKAGE_luci-app-adguardhome PACKAGE_adguardhome \
    PACKAGE_dnsmasq-full PACKAGE_wpad-openssl PACKAGE_zram-swap \
    PACKAGE_libip4tc PACKAGE_libip6tc PACKAGE_libustream-openssl \
    PACKAGE_kmod-usb-net PACKAGE_kmod-mii \
    PACKAGE_kmod-usb-net-cdc-ether PACKAGE_kmod-usb-net-rndis \
    PACKAGE_mwan3 PACKAGE_luci-app-mwan3; do
    if ! grep -Fx "CONFIG_$option=y" .config; then
        echo "Required option was not enabled by make defconfig: CONFIG_$option" >&2
        exit 1
    fi
done
if grep -Ex 'CONFIG_PACKAGE_libustream-(mbedtls|wolfssl)=[ym]' .config; then
    echo 'Another TLS backend conflicts with libustream-openssl' >&2
    exit 1
fi

echo "The upstream RF power override is deliberately not applied. Standard OpenWrt regulatory limits remain in force."
