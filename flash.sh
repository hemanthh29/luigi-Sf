#!/usr/bin/env bash
set -euo pipefail

# Automated installer for Sailfish OS 5.1.0.11 on Realme 10 Pro 5G (luigi).
# Prerequisites:
#   - Unlocked bootloader
#   - Matching LineageOS 21 (Android 14 ap2a) base already installed
#   - Host tools: fastboot, python3, bzip2

BOOT_IMG="${BOOT_IMG:-hybris-boot.img}"
ROOTFS_TAR="${ROOTFS_TAR:-sfe-luigi-5.1.0.11.tar.bz2}"
KMODS_TAR="${KMODS_TAR:-kmods_g3c6999c6de88.tar}"
KMODS_VER="${KMODS_VER:-5.4.280-qgki-g3c6999c6de88}"
PHONE_IP="${PHONE_IP:-192.168.2.15}"
HOST_IP="${HOST_IP:-192.168.2.20}"
HTTP_PORT="${HTTP_PORT:-18080}"
ROOT_SIZE_MB="${ROOT_SIZE_MB:-4096}"
USERDATA_DEV="${USERDATA_DEV:-/dev/sda15}"

ROOTFS_ONLY=0
YES_WIPE=0

for arg in "$@"; do
    case "$arg" in
        --rootfs-only) ROOTFS_ONLY=1 ;;
        --yes-wipe-data) YES_WIPE=1 ;;
        -h|--help)
            echo "Usage: $0 [--rootfs-only] [--yes-wipe-data]"
            echo "Env overrides: BOOT_IMG, ROOTFS_TAR, KMODS_TAR, KMODS_VER, PHONE_IP, HOST_IP, HTTP_PORT, ROOT_SIZE_MB, USERDATA_DEV"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

[ -f "$ROOTFS_TAR" ] || { echo "Missing rootfs tarball: $ROOTFS_TAR" >&2; exit 1; }

echo "WARNING: This will WIPE $USERDATA_DEV and create LVM volumes sailfish/root (${ROOT_SIZE_MB}M) and sailfish/home (remaining)."
if [ "$YES_WIPE" -ne 1 ]; then
    read -r -p "Type YES to continue: " confirm
    if [ "$confirm" != "YES" ]; then
        echo "Aborted."
        exit 1
    fi
fi

if [ "$ROOTFS_ONLY" -eq 0 ]; then
    if [ -f "$BOOT_IMG" ]; then
        echo "[1/4] Flashing $BOOT_IMG to active boot slot..."
        fastboot flash boot "$BOOT_IMG"
        fastboot reboot
    else
        echo "[1/4] $BOOT_IMG not found — please flash hybris-boot.img manually first:"
        echo "      fastboot flash boot hybris-boot.img && fastboot reboot"
        read -r -p "Press Enter once you have flashed hybris-boot.img and entered the debug shell ($PHONE_IP:23)..." _
    fi
    echo "Waiting for phone to enter hybris-boot debug shell ($PHONE_IP:23)..."
    echo "If it boots normally, reboot to debug shell (touch /init_enter_debug && reboot) and re-run with --rootfs-only."
fi

echo "[2/4] Waiting for $PHONE_IP:23..."
python3 - "$PHONE_IP" <<'PY'
import socket, sys, time
ip = sys.argv[1]
for _ in range(90):
    s = socket.socket()
    s.settimeout(1.5)
    try:
        s.connect((ip, 23))
        s.close()
        print("Debug shell ready!")
        sys.exit(0)
    except OSError:
        s.close()
        time.sleep(1)
print("Timed out waiting for debug shell on port 23.", file=sys.stderr)
sys.exit(1)
PY

HAS_KMODS=0
[ -f "$KMODS_TAR" ] && HAS_KMODS=1

echo "[3/4] Partitioning LVM, formatting, and streaming rootfs..."
python3 -u - "$PHONE_IP" "$HOST_IP" "$HTTP_PORT" "$ROOTFS_TAR" "$KMODS_TAR" "$KMODS_VER" "$ROOT_SIZE_MB" "$USERDATA_DEV" "$HAS_KMODS" <<'PY'
import functools, http.server, os, socket, socketserver, sys, threading, time

phone_ip, host_ip, port_s, rootfs_path, kmods_path, kmods_ver, root_mb, udev, has_kmods = sys.argv[1:]
port = int(port_s)
has_kmods = (has_kmods == "1")

serve_dir = os.path.dirname(os.path.abspath(rootfs_path)) or "."
rootfs_name = os.path.basename(rootfs_path)
kmods_name = os.path.basename(kmods_path)

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=serve_dir)
socketserver.TCPServer.allow_reuse_address = True
httpd = socketserver.TCPServer((host_ip, port), handler)
t = threading.Thread(target=httpd.serve_forever, daemon=True)
t.start()
print(f"Serving {serve_dir} on http://{host_ip}:{port}/")

s = socket.socket()
s.settimeout(5)
s.connect((phone_ip, 23))
time.sleep(0.8)
try: s.recv(4096)
except OSError: pass
s.sendall(b"\n")
time.sleep(0.3)
try: s.recv(4096)
except OSError: pass

kmods_cmd = ""
if has_kmods:
    kmods_cmd = (
        f"mkdir -p /target/lib/modules/{kmods_ver}; "
        f"wget -q -O - http://{host_ip}:{port}/{kmods_name} | tar -xf - -C /target/lib/modules/{kmods_ver}; "
    )

cmd = (
    "set -e; "
    "umount /target/home 2>/dev/null || true; "
    "umount /target 2>/dev/null || true; "
    "/bin/lvm vgchange -an sailfish 2>/dev/null || true; "
    f"/bin/lvm pvcreate -ff -y {udev}; "
    f"/bin/lvm vgcreate sailfish {udev}; "
    f"/bin/lvm lvcreate -L {root_mb}M -n root sailfish; "
    "/bin/lvm lvcreate -l 100%FREE -n home sailfish; "
    "/bin/lvm vgchange -ay sailfish; "
    "/bin/lvm vgscan --mknodes; "
    "/bin/mke2fs -F -b 4096 -L root /dev/sailfish/root; "
    "/bin/mke2fs -F -b 4096 -L home /dev/sailfish/home; "
    "mkdir -p /target; "
    "mount -t ext4 /dev/sailfish/root /target; "
    "mkdir -p /target/home; "
    "mount -t ext4 /dev/sailfish/home /target/home; "
    f"wget -q -O - http://{host_ip}:{port}/{rootfs_name} | bzcat | tar --numeric-owner -xf - -C /target; "
    f"{kmods_cmd}"
    "rm -f /target/init_enter_debug; "
    "sync; "
    "umount /target/home; "
    "umount /target; "
    "echo __LUIGI_INSTALL_OK__\n"
)

s.sendall(cmd.encode())
s.settimeout(300)
buf = b""
t0 = time.time()
ok = False
while time.time() - t0 < 360:
    try:
        chunk = s.recv(4096)
        if not chunk:
            break
        buf += chunk
        print(chunk.decode("utf-8", "replace"), end="", flush=True)
        if b"\n__LUIGI_INSTALL_OK__" in buf or buf.rstrip().endswith(b"__LUIGI_INSTALL_OK__"):
            ok = True
            break
    except socket.timeout:
        break

httpd.shutdown()
if not ok:
    s.close()
    print("\nERROR: install did not report __LUIGI_INSTALL_OK__", file=sys.stderr)
    sys.exit(1)

print("\n[4/4] Rebooting phone into Sailfish OS...")
s.sendall(b"reboot -f\n")
time.sleep(1)
s.close()
PY

echo "Done! Your phone is rebooting into Sailfish OS."
