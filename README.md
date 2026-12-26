# Unofficial Sailfish OS Port for Realme 10 Pro 5G (`luigi`)

Hardware adaptation files, local manifest, and patches for porting **Sailfish OS 5.1.0.11 (Pispala)** (`hybris-21.0` / LineageOS 21 base, Android 14 `ap2a`) to the **Realme 10 Pro 5G** (`RMX3660` / `RMX3661`, codename `luigi`, Qualcomm SM6375).

## Repositories
- [`hemanthh29/luigi-Sf`](https://github.com/hemanthh29/luigi-Sf) — Top-level manifest, environment, packaging specs, image builder, and patches.
- [`hemanthh29/droid-config-luigi`](https://github.com/hemanthh29/droid-config-luigi) — Device configs, LVM partition layout, systemd overrides, and sparse overlay.
- [`hemanthh29/droid-hal-luigi`](https://github.com/hemanthh29/droid-hal-luigi) — HAL RPM packaging spec (`droid-hal-device`).
- [`hemanthh29/droid-hal-version-luigi`](https://github.com/hemanthh29/droid-hal-version-luigi) — Device adaptation version metadata.

## Contents
- `local_manifests/luigi.xml` — Repo local manifest for `device/realme/luigi`, `device/realme/sm6375-common`, `kernel/realme/sm6375`, `hardware/oplus`, and proprietary vendor blobs (`lineage-21`).
- `patches/hybris-boot-luigi-fixup-mountpoints.patch` — UFS partition mapping for `hybris/hybris-boot/fixup-mountpoints`.
- `patches/kernel-sm6375-holi-qgki_defconfig-sailfish.patch` — Kernel defconfig updates for `holi-qgki_defconfig` passing `mer_verify_kernel_config` with zero errors.
- `patches/0003-kernel-sysmon-shutdown-and-i2c-log.patch` — Reduced `sysmon-qmi` shutdown ack timeout (fast power-off/power-on) and demoted `i2c-msm-geni` log spam.
- `patches/0004-ofono-binder-plugin-1.1.25-gprs-attached.patch` — Fix for `ConnectionManager.Attached` staying `false` on `ofono-binder-plugin 1.1.25`.
- `patches/0005-hybris-boot-lvm-init-script.patch` — LVM-first boot hook and mountpoints in `hybris-boot`.
- `patches/0006-kernel-ilitek-dt2w-gesture-crc.patch` — Ignore 4-byte SPI-padded `GESTURE` CRC mismatch on `ilitek7807s` to enable double-tap-to-wake (DT2W).
- `patches/0007-hybris-boot-lvm-factory-reset.patch` — Native **Settings → System → Reset device** (`.clear-device`) handler in `hybris-boot` with in-place devicelock reset and busybox `/home` wipe.
- `packaging/luigi-kmods.spec` — Packages the 39 matching kernel modules (`5.4.280-qgki-g3c6999c6de88`) as `luigi-kmods` RPM bundled directly into the rootfs.
- `build-userdata-img.sh` — Builds fastboot-flashable sparse LVM image (`SailfishOS-5.1.0.11-Pispala-luigi-userdata.img`) and matching boot image (`SailfishOS-5.1.0.11-Pispala-luigi-boot.img`).
- `env/hadk.env`, `env/mersdkubu.profile` — HADK environment configuration.

## Quick Install (for users)
> **Warning:** This wipes all user data (`/dev/sda15`) on the phone. Back up first.

### Downloads
- **Sailfish OS release:** [v5.1.0.11-luigi](https://github.com/hemanthh29/luigi-Sf/releases/tag/v5.1.0.11-luigi)
  - [SailfishOS-5.1.0.11-Pispala-luigi-boot.img](https://github.com/hemanthh29/luigi-Sf/releases/download/v5.1.0.11-luigi/SailfishOS-5.1.0.11-Pispala-luigi-boot.img) (`48M`)
  - [SailfishOS-5.1.0.11-Pispala-luigi-userdata.img](https://github.com/hemanthh29/luigi-Sf/releases/download/v5.1.0.11-luigi/SailfishOS-5.1.0.11-Pispala-luigi-userdata.img) (`1.6G`)
- **LineageOS 21 base (mirror):** [los21-base](https://github.com/hemanthh29/luigi-Sf/releases/tag/los21-base) (also available on the [LineageOS Build Archive](https://lineage-archive.timschumi.net/))

### Prerequisites
- Unlocked bootloader on Realme 10 Pro 5G (`RMX3660` / `luigi`)
- **LineageOS 21 (Android 14 `ap2a`)** installed and booted once on the active slot:
  1. Power off the phone and enter fastboot mode (hold **Volume Up + Volume Down + Power**), then flash the LineageOS 21 recovery images and reboot to recovery:
     ```bash
     fastboot flash boot boot.img
     fastboot flash dtbo dtbo.img
     fastboot flash vendor_boot vendor_boot.img
     fastboot reboot recovery
     ```
  2. In Lineage Recovery 21: **Factory reset → Format data/factory reset** → **Apply update → Apply from ADB**.
  3. Run:
     ```bash
     adb -d sideload lineage-21.0-20241228-nightly-luigi-signed.zip
     ```
     *(Installs `system`, `vendor`, `boot`, `dtbo`, `vendor_boot`, and `vbmeta` to the inactive slot and switches the active slot automatically.)*
  4. Reboot into LineageOS 21 once (welcome screen is enough — this marks the new slot as successful).
  5. Power off and reboot into fastboot mode (hold **Volume Up + Volume Down + Power**).

### Flash Sailfish OS 5.1.0.11 (Pispala)
After rebooting into fastboot, flash the two release images:
```bash
fastboot flash boot SailfishOS-5.1.0.11-Pispala-luigi-boot.img
fastboot flash userdata SailfishOS-5.1.0.11-Pispala-luigi-userdata.img
fastboot reboot
```

## Current Progress
- [x] Sailfish Platform SDK (`5.1.0.11`) & Ubuntu Focal HA build chroot
- [x] `hybris-21.0` + `luigi` source sync & `hybris-patches`
- [x] `hybris-boot` mountpoint mapping, LVM boot hook, native factory-reset hook & kernel defconfig (`NO_KERNEL_ERRORS`)
- [x] `hybris-hal`, `droidmedia`, `hybris-boot.img`
- [x] Sailfish OS build target, Droid HAL/config RPM packaging & `luigi-kmods` RPM
- [x] Fastboot-flashable sparse release images verified end-to-end (`SailfishOS-5.1.0.11-Pispala-luigi-boot.img` + `SailfishOS-5.1.0.11-Pispala-luigi-userdata.img`, `0` failed systemd units)
- [x] Core bringup verified: 4G LTE / 5G NR data, calls, SMS, IMS, in-call earpiece volume (`luigi-call-volume.service`, 15% minimum floor), DT2W + **Settings → Gestures** toggle, display blank timer fix, Goodix `G_3956` fingerprint, Wi-Fi, Bluetooth, USB mode switching, video playback (`gstdroidcodec.conf` + `luigi-c2-restart.service`), Camera preview & photos, flashlight/torch, CSD 5G menu, native **Reset device**, auto-expanded `/home`, fast boot/shutdown
- [x] Local USB OTA repo test verified (`ssu` + `zypper`)
- [ ] Public OTA hosting via Sailfish OBS (`build.sailfishos.org` account pending approval)

## Known Upstream Limitation
- Native Sailfish Camera **video recording** fails on Android 14 (LineageOS 21) bases because `droidmedia` uses legacy Camera1 API (`kMetadataBufferTypeANWBuffer` rejected by `c2.qti.avc.encoder`). Preview and still photos work; an Android Camera2 app (e.g. Open Camera) under Waydroid/AppSupport is the current workaround.

## Credits & Disclaimer
- **LineageOS & `Vivekachooz`:** Official [LineageOS for `luigi`](https://wiki.lineageos.org/devices/luigi/) maintainer (`Vivekachooz`) and the LineageOS team for the Android 14 (`ap2a`) device, kernel, and vendor trees (`lineage-21.0`).
- **Sailfish OS / HADK & `mer-hybris`:** Built following the official [Hardware Adaptation Development Kit (HADK)](https://hadk.sailfishos.org/) guide using Sailfish OS and `mer-hybris` community tooling.
- **Disclaimer:** This is an **unofficial** community port provided as-is without warranty. It is not affiliated with, sponsored by, or endorsed by Jolla Oy or Realme.
