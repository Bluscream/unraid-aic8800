#!/bin/bash
# Build BrosTrend aic8800 6.4.3.0 for Unraid 7.2.7 (kernel 6.12.90-Unraid, gcc 15.2).
# Runs inside gcc:15.2 with /work = G:\_TEMP\t3-offload\aic8800-nas.
set -euo pipefail
KV=6.12.90
JOBS=${JOBS:-11}
cd /work
sed -i 's#http://deb.debian.org#https://deb.debian.org#g' /etc/apt/sources.list.d/*.sources 2>/dev/null || true
apt-get update -qq
apt-get install -y -qq bc bison flex libelf-dev libssl-dev cpio xz-utils kmod rsync >/dev/null

mkdir -p /build && cd /build && cp -n /work/build/linux-$KV.tar.xz . 2>/dev/null || true
if [ ! -d "linux-$KV" ]; then
  [ -f "linux-$KV.tar.xz" ] || curl -fsSLO "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$KV.tar.xz"
  tar -xf "linux-$KV.tar.xz"
fi
rm -rf unraid && mkdir unraid && tar -C unraid -xf /work/unraid-src.tar
U=unraid/linux-$KV-Unraid
cd "linux-$KV"
# Unraid ships its own md driver files plus patches; replay both.
if [ ! -f .unraid-applied ]; then
  rsync -a "../$U/drivers/" drivers/
  for p in ../$U/*.patch; do
    patch -p1 -N --batch -s < "$p" || echo "WARN: patch $(basename "$p") did not apply cleanly"
  done
  touch .unraid-applied
fi
cp "../$U/.config" .config
make olddefconfig >/dev/null
test "$(make -s kernelrelease)" = "$KV-Unraid"
make -j"$JOBS" modules_prepare >/dev/null
# Full module build so Module.symvers is real (correct depends: and no undefined symbols).
make -j"$JOBS" vmlinux modules >/dev/null 2> modules.err || { tail -n 40 modules.err; exit 1; }

S=/work/deb/usr/src/aic8800-6.4.3.0
rm -rf /build/aic && cp -a "$S" /build/aic
cd /build/aic
for p in /work/patches/*.patch; do patch -p1 --batch --binary < "$p"; done
make -j"$JOBS" KDIR="/build/linux-$KV" PWD=/build/aic KVER="$KV-Unraid" ARCH=x86_64 all

mkdir -p /work/out && rm -f /work/out/*.ko
cp aic_load_fw/aic_load_fw.ko aic8800_fdrv/aic8800_fdrv.ko /work/out/
for m in /work/out/*.ko; do
  echo "== $m"; modinfo "$m" | grep -E '^(vermagic|depends|alias):' | head -n 12
done
