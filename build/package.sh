#!/bin/bash
# Package the built aic8800 modules + firmware + udev rule as a Slackware .txz.
# This plain-tar .txz is an intermediate: the published package is re-made from the same tree
# with Unraid's own makepkg (on the NAS: extract to a dir, `makepkg -l n -c n <name>.txz`),
# and that file's SHA-256 is what aic8800.plg pins.
set -euo pipefail
KV=${KV:-6.12.90-Unraid}
DRV=6.4.3.0
cd /work
R=/work/pkgroot
rm -rf "$R" && mkdir -p "$R/lib/modules/$KV/extra/aic8800" "$R/lib/firmware" "$R/etc/udev/rules.d" "$R/install"
install -m 0644 out/aic_load_fw.ko out/aic8800_fdrv.ko "$R/lib/modules/$KV/extra/aic8800/"
cp -a deb/lib/firmware/aic8800D80 "$R/lib/firmware/"
find "$R/lib/firmware" -type d -exec chmod 0755 {} + ; find "$R/lib/firmware" -type f -exec chmod 0644 {} +
install -m 0644 deb/lib/udev/rules.d/aic.rules "$R/etc/udev/rules.d/99-aic8800-eject.rules"
cat > "$R/install/slack-desc" <<EOF
aic8800: aic8800 (AICSemi USB Wi-Fi 6 + Bluetooth driver)
aic8800:
aic8800: BrosTrend aic8800 $DRV built for $KV. Firmware for aic8800D80 and
aic8800: a udev rule that ejects the stick's driver CD so it switches mode.
aic8800:
aic8800:
aic8800:
aic8800:
aic8800:
aic8800:
aic8800:
EOF
OUT="/work/dist/$KV"
mkdir -p "$OUT"
NAME="aic8800-${DRV}_${KV//-/_}-x86_64-1.txz"
tar --owner=0 --group=0 --numeric-owner -C "$R" -cJf "$OUT/$NAME" .
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
tar -tJvf "$OUT/$NAME"
cat "$OUT/$NAME.sha256"
