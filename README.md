# Sailfish OS Port for Realme 10 Pro 5G (`luigi`)

Hardware adaptation files, local manifest, and patches for porting **Sailfish OS 5.1.0.11 (Pispala)** (`hybris-21.0` / LineageOS 21 base, Android 14 `ap2a`) to the **Realme 10 Pro 5G** (`RMX3660` / `RMX3661`, codename `luigi`, Qualcomm SM6375).

## Repositories
- [`hemanthh29/luigi-Sf`](https://github.com/hemanthh29/luigi-Sf) — Top-level manifest, environment, and patches.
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
- `env/hadk.env`, `env/mersdkubu.profile` — HADK environment configuration.

## Current Progress
- [x] Sailfish Platform SDK (`5.1.0.11`) & Ubuntu Focal HA build chroot
- [x] `hybris-21.0` + `luigi` source sync & `hybris-patches`
- [x] `hybris-boot` mountpoint mapping, LVM boot hook & kernel defconfig (`NO_KERNEL_ERRORS`)
- [x] `hybris-hal`, `droidmedia`, `hybris-boot.img`, `hybris-recovery.img`
- [x] Sailfish OS build target & Droid HAL/config RPM packaging
- [x] Dedicated LVM root/home (`4G` / `99.6G`) install & boot (`0` failed systemd units)
- [x] Rootfs image (`mic`, `sfe-luigi-5.1.0.11.tar.bz2`, `518M`)
- [x] Core bringup verified: 4G LTE / 5G NR data, calls, SMS, IMS, Goodix `G_3956` fingerprint, WiFi, Bluetooth, USB mode switching, video playback (`gstdroidcodec.conf` + `luigi-c2-restart.service`), Camera preview & photos, CSD 5G menu, fast boot/shutdown (3–6s)
- [x] Local USB OTA repo test verified (`ssu` + `zypper`)
- [ ] Public OTA hosting via Sailfish OBS (`build.sailfishos.org` account pending approval)

## Known Upstream Limitation
- Native Sailfish Camera **video recording** fails on Android 14 (LineageOS 21) bases because `droidmedia` uses legacy Camera1 API (`kMetadataBufferTypeANWBuffer` rejected by `c2.qti.avc.encoder`). Preview and still photos work; an Android Camera2 app (e.g. Open Camera) under Waydroid/AppSupport is the current workaround.

## Quick Install (for users)
1. Unlock the bootloader and flash a matching **LineageOS 21 (Android 14 `ap2a`)** base (required if coming from a newer Android version such as LineageOS 24).
2. Flash `hybris-boot.img` to the active boot slot (`fastboot flash boot_b hybris-boot.img && fastboot reboot`).
3. Boot into `hybris-boot`'s pre-`switch_root` debug shell over USB (`192.168.2.15:23`), then run:
   ```bash
   ./install-sailfish-luigi.sh sfe-luigi-5.1.0.11.tar.bz2 [kmods_5.4.280-qgki-g3c6999c6de88.tar]
   ```
   The script handles LVM partitioning (`/dev/sda15` → `sailfish` VG with `4G` `root` and remaining `home`), formatting, streaming/extracting the rootfs (and optional kernel modules), cleanup, and reboot automatically.
