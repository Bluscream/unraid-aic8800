# unraid-aic8800

Unraid plugin for AICSemi **aic8800** USB Wi-Fi 6 + Bluetooth 5.4 sticks (e.g. BrosTrend WB1/WB2P,
many no-name "AX900 Wi-Fi + Bluetooth" dongles). USB IDs: `a69c:5721` (driver CD) → `a69c:8d80`
(firmware load) → `368b:8d81` (Wi-Fi + Bluetooth).

- Driver: BrosTrend's packaging of the AICSemi aic8800 driver **6.4.3.0** (GPL-2.0), with the
  fixes in [`build/patches`](build/patches).
- Firmware: `aic8800D80` blobs from the same package.
- Bluetooth: stock `btusb` (the stick exposes a standard HCI interface after firmware load).
- Wi-Fi: shows up as `wlan0`; configure it in **Settings → Network Settings → Wireless**.

## Install

Plugins → Install Plugin:

```
https://raw.githubusercontent.com/Bluscream/unraid-aic8800/main/aic8800.plg
```

No reboot needed. The plugin installs the package for the running kernel, loads the driver and ejects
the stick's driver CD if it is plugged in. Status and an opt-in module blacklist live under
**Settings → User Utilities → AIC8800 Wi-Fi + Bluetooth**.

## Fixes on top of the vendor driver

- `0001`: the vendor's wireless statistics handler treats every interface as a station. With an access
  point interface present, reading `/proc/net/wireless` crashed the kernel.
- `0002`: leaves wireless extensions to cfg80211, and fixes locking, use-after-free, missing NULL and
  length checks, and command timeouts.
- `0003`: when the module is loaded again while the stick stays powered, the first firmware command
  sometimes times out (about one in five loads with the vendor driver) and no `wlan` interface appeared.
  The driver now resets the stick once and tries again. A stick that has stopped answering for good still
  needs a replug.

The stick has one radio. As a client and an access point at the same time it only performs well when both use the
same channel: measured with a phone, 2-10 Mbit/s and failed joins on two channels, 30-48 Mbit/s on one.

## Kernels

Packages are built per Unraid kernel and published as releases tagged with `uname -r`
(e.g. `6.12.90-Unraid`). The plugin uses a package on the flash drive
(`/boot/config/plugins/aic8800/packages/<kernel>/`) if present, otherwise downloads the release and
checks its SHA-256 against the hash pinned in `aic8800.plg`.

**After an Unraid update the driver stays off until a package for the new kernel exists**; the plugin
posts a notification when that happens. CI does not run on this account, so builds are made by hand:

```
build/build.sh    # in gcc:<unraid gcc version> with /work containing unraid-src.tar, patches/ + the BrosTrend deb
build/build-driver.sh  # alternative: only the driver, minutes instead of hours
build/package.sh  # tree -> intermediate .txz; re-make with Unraid's makepkg, then pin its sha256
```

`unraid-src.tar` is `/usr/src/linux-<ver>-Unraid` from the target server (Unraid's kernel config and
patches); the build applies it to the matching kernel.org source.

## Licence

Driver and build scripts: GPL-2.0. Firmware: AICSemi, redistributed as shipped by BrosTrend.
