# Sailfish OS Port for Realme 10 Pro 5G (`luigi`)

Hardware adaptation files, local manifest, and patches for porting **Sailfish OS** (`hybris-21.0` / LineageOS 21 base) to the **Realme 10 Pro 5G** (`RMX3660` / `RMX3661`, codename `luigi`, Qualcomm SM6375).

## Contents
- `local_manifests/luigi.xml` — Repo local manifest for `device/realme/luigi`, `device/realme/sm6375-common`, `kernel/realme/sm6375`, `hardware/oplus`, and proprietary vendor blobs (`lineage-21`).
- `patches/hybris-boot-luigi-fixup-mountpoints.patch` — UFS partition mapping for `hybris/hybris-boot/fixup-mountpoints`.
- `patches/kernel-sm6375-holi-qgki_defconfig-sailfish.patch` — Kernel defconfig updates for `holi-qgki_defconfig` passing `mer_verify_kernel_config` with zero errors.
- `env/hadk.env`, `env/mersdkubu.profile` — HADK environment configuration.

## Current Progress
- [x] Sailfish Platform SDK (`5.1.0.11`) & Ubuntu Focal HA build chroot
- [x] `hybris-21.0` + `luigi` source sync & `hybris-patches`
- [x] `hybris-boot` mountpoint mapping & kernel defconfig (`NO_KERNEL_ERRORS`)
- [x] `hybris-hal`, `droidmedia`, `hybris-boot.img`, `hybris-recovery.img`
- [ ] Sailfish OS build target & Droid HAL RPM packaging (`build-env` / `droid-hal`)
- [ ] Rootfs image (`mic`), flashing & subsystem bringup
