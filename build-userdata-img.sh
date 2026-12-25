#!/usr/bin/env bash
set -euo pipefail

# Build fastboot-flashable sparse Sailfish OS LVM userdata image for
# Realme 10 Pro 5G (RMX3660 / luigi).
#
# Output:
#   <out_dir>/SailfishOS-<ver>-<codename>-luigi-boot.img
#   <out_dir>/SailfishOS-<ver>-<codename>-luigi-userdata.img
#
# Usage:
#   sudo ./build-userdata-img.sh <sfe-luigi-*.tar.bz2> <hybris-boot.img> [out_dir]

SF_VERSION="${SF_VERSION:-5.1.0.11}"
SF_CODENAME="${SF_CODENAME:-Pispala}"
DEVICE="${DEVICE:-luigi}"

TARBALL="${1:-}"
BOOT_IMG="${2:-}"
OUT_DIR="${3:-$(pwd)}"

IMG2SIMG="${IMG2SIMG:-/home/perry/Sailfish_OS/hadk/out/host/linux-x86/bin/img2simg}"
ROOT_SIZE_MB="${ROOT_SIZE_MB:-4096}"
HOME_SIZE_MB="${HOME_SIZE_MB:-256}"
# Extra space for LVM metadata, alignment, and PE rounding
OVERHEAD_MB="${OVERHEAD_MB:-128}"
RAW_SIZE_MB=$((ROOT_SIZE_MB + HOME_SIZE_MB + OVERHEAD_MB))

if [[ -z "$TARBALL" || ! -f "$TARBALL" || -z "$BOOT_IMG" || ! -f "$BOOT_IMG" ]]; then
  echo "Usage: sudo $0 <sfe-luigi-*.tar.bz2> <hybris-boot.img> [out_dir]" >&2
  exit 1
fi

if [[ "$EUID" -ne 0 ]]; then
  echo "Error: run with sudo (needs losetup, lvm2, and mount)." >&2
  exit 1
fi

for tool in losetup pvcreate vgcreate lvcreate vgchange mkfs.ext4 tar "$IMG2SIMG"; do
  if ! command -v "$tool" >/dev/null 2>&1 && [[ ! -x "$tool" ]]; then
    echo "Missing required tool: $tool (install with: sudo apt install -y lvm2 e2fsprogs)" >&2
    exit 1
  fi
done

mkdir -p "$OUT_DIR"
WORK="$(mktemp -d -t luigi-userdata-XXXXXX)"
RAW_IMG="$WORK/userdata-raw.img"
MNT="$WORK/mnt"
LOOP=""

cleanup() {
  set +e
  if mountpoint -q "$MNT" 2>/dev/null; then umount "$MNT"; fi
  vgchange -an sailfish >/dev/null 2>&1 || true
  if [[ -n "$LOOP" ]]; then losetup -d "$LOOP" >/dev/null 2>&1 || true; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

echo "=== Building SailfishOS-${SF_VERSION}-${SF_CODENAME}-${DEVICE} images ==="
echo "Rootfs : $TARBALL"
echo "Boot   : $BOOT_IMG"
echo "OutDir : $OUT_DIR"
echo "Raw sz : ${RAW_SIZE_MB}M (root=${ROOT_SIZE_MB}M, home=${HOME_SIZE_MB}M, overhead=${OVERHEAD_MB}M)"

# Safety check: refuse if VG 'sailfish' is already active on the host
if vgs sailfish >/dev/null 2>&1; then
  echo "Error: host already has an active LVM volume group named 'sailfish'." >&2
  exit 1
fi

truncate -s "${RAW_SIZE_MB}M" "$RAW_IMG"
LOOP="$(losetup --find --show "$RAW_IMG")"
echo "[1/5] Attached $RAW_IMG -> $LOOP"

pvcreate -ff -y "$LOOP"
vgcreate sailfish "$LOOP"
lvcreate -L "${ROOT_SIZE_MB}M" -n root sailfish
lvcreate -L "${HOME_SIZE_MB}M" -n home sailfish
echo "[2/5] Created LVM VG 'sailfish' (root=${ROOT_SIZE_MB}M, home=${HOME_SIZE_MB}M)"

mkfs.ext4 -F -b 4096 -L root /dev/sailfish/root
mkfs.ext4 -F -b 4096 -L home /dev/sailfish/home
echo "[3/5] Formatted ext4 root and home volumes"

mkdir -p "$MNT"
mount /dev/sailfish/root "$MNT"
tar --numeric-owner -xjf "$TARBALL" -C "$MNT"
sync
umount "$MNT"
echo "[4/5] Extracted rootfs into /dev/sailfish/root"

vgchange -an sailfish
losetup -d "$LOOP"
LOOP=""

OUT_USERDATA="${OUT_DIR}/SailfishOS-${SF_VERSION}-${SF_CODENAME}-${DEVICE}-userdata.img"
OUT_BOOT="${OUT_DIR}/SailfishOS-${SF_VERSION}-${SF_CODENAME}-${DEVICE}-boot.img"

"$IMG2SIMG" "$RAW_IMG" "$OUT_USERDATA"
cp -f "$BOOT_IMG" "$OUT_BOOT"
chmod 644 "$OUT_USERDATA" "$OUT_BOOT"
echo "[5/5] Created sparse image with img2simg"

ls -lh "$OUT_BOOT" "$OUT_USERDATA"
echo ""
echo "Flash commands for end users:"
echo "  fastboot flash boot_b $(basename "$OUT_BOOT")"
echo "  fastboot flash userdata $(basename "$OUT_USERDATA")"
echo "  fastboot reboot"
