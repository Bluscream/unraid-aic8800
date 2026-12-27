#!/bin/bash
# Builds only the driver, without a full kernel build. Runs in gcc:<Unraid gcc version> with /work containing
# linux-$KV.tar.xz (kernel.org), unraid-src.tar (/usr/src/linux-$KV-Unraid), patches/, deb/ (unpacked BrosTrend
# package) and kmods/ with cfg80211.ko.xz and rfkill.ko.xz from the server.
# CONFIG_MODVERSIONS is off, so Module.symvers only needs the exported names. They come from Unraid's own
# System.map and modules.
set -euo pipefail
KV=${KV:?kernel version, for example 6.12.98}; cd /work
apt-get update -qq; apt-get install -y -qq bc bison flex libelf-dev libssl-dev cpio xz-utils kmod rsync >/dev/null
gcc --version | head -1
mkdir -p /build && cd /build && tar -xf /work/linux-$KV.tar.xz && mkdir unraid && tar -C unraid -xf /work/unraid-src.tar
U=unraid/linux-$KV-Unraid; cd linux-$KV
rsync -a ../$U/drivers/ drivers/
for p in ../$U/*.patch; do patch -p1 -N --batch -s < "$p" || echo "WARN: $(basename "$p") did not apply cleanly"; done
cp ../$U/.config .config; make olddefconfig >/dev/null
echo "config differences:"; diff <(grep -v '^#' ../$U/.config | sort) <(grep -v '^#' .config | sort) || true
test "$(make -s kernelrelease)" = "$KV-Unraid"
make -j3 modules_prepare >/dev/null
{ awk '$3=="__start___ksymtab_gpl"{g=1} $3=="__stop___ksymtab_gpl"{g=0} $3 ~ /^__ksymtab_/{s=$3; sub(/^__ksymtab_/,"",s); print "0x00000000\t" s "\tvmlinux\t" (g?"EXPORT_SYMBOL_GPL":"EXPORT_SYMBOL") "\t"}' ../$U/System.map
  for m in cfg80211 rfkill; do unxz -kc /work/kmods/$m.ko.xz > /tmp/$m.ko 2>/dev/null || cp /work/kmods/$m.ko /tmp/$m.ko
    nm /tmp/$m.ko | awk -v m=$m '$3 ~ /^__ksymtab_/{s=$3; sub(/^__ksymtab_/,"",s); print "0x00000000\t" s "\tnet/" m "\tEXPORT_SYMBOL_GPL\t"}'; done; } | sort -u -k2,2 > Module.symvers
wc -l Module.symvers
cp -a /work/deb/usr/src/aic8800-6.4.3.0 /build/aic; cd /build/aic
for p in /work/patches/*.patch; do patch -p1 --batch --binary < "$p"; done
make -j3 KDIR=/build/linux-$KV PWD=/build/aic KVER=$KV-Unraid ARCH=x86_64 all 2>&1 | tee /work/driver.log
rm -f /work/out/*.ko; cp aic_load_fw/aic_load_fw.ko aic8800_fdrv/aic8800_fdrv.ko /work/out/
for m in /work/out/*.ko; do echo "== $m"; modinfo "$m" | grep -E '^(vermagic|depends|retpoline)'; 
  nm -u "$m" | awk '{print $2}' | sort -u > /tmp/u; awk '{print $2}' /build/linux-$KV/Module.symvers | cat - <(nm --defined-only /work/out/aic_load_fw.ko | awk '$3 ~ /^__ksymtab_/{sub(/^__ksymtab_/,"",$3); print $3}') | sort -u > /tmp/e; echo "unresolved: $(comm -23 /tmp/u /tmp/e | tr '\n' ' ')"; done
modinfo /tmp/cfg80211.ko | grep vermagic
