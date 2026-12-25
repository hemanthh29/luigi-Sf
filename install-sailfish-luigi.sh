#!/usr/bin/env bash
set -euo pipefail

# Fully automated LVM + rootfs installer for Realme 10 Pro 5G (luigi).
# Connects to hybris-boot's pre-switch_root debug shell (192.168.2.15:23),
# which opens automatically on first boot after flashing hybris-boot.img
# when no Sailfish LVM rootfs exists yet.
#
# Usage:
#   ./install-sailfish-luigi.sh <sfe-luigi-5.1.0.11.tar.bz2> [kmods.tar]

TARBALL="${1:-}"
KMODS_TAR="${2:-}"
PHONE_IP="192.168.2.15"
PHONE_PORT="23"
HOST_IP="192.168.2.20"
HTTP_PORT="18080"
ROOT_SIZE="4096M"
KVER="5.4.280-qgki-g3c6999c6de88"

if [[ -z "$TARBALL" || ! -f "$TARBALL" ]]; then
  echo "Usage: $0 <sfe-luigi-*.tar.bz2> [kmods_${KVER}.tar]" >&2
  exit 1
fi

if [[ -n "$KMODS_TAR" && ! -f "$KMODS_TAR" ]]; then
  echo "Kernel modules tar not found: $KMODS_TAR" >&2
  exit 1
fi

echo "=== Sailfish OS LVM Installer for Realme 10 Pro 5G (luigi) ==="
echo "Rootfs : $TARBALL"
echo "Kmods  : ${KMODS_TAR:-<none>}"
echo ""
read -r -p "WARNING: This WIPES /dev/sda15 (userdata) on the phone. Continue? [y/N] " CONFIRM
if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
  echo "Aborted."
  exit 0
fi

# 1. Detect host USB RNDIS IP (auto-assign 192.168.2.20/24 if needed and possible)
detect_host_ip() {
  ip -4 -o addr show 2>/dev/null | awk '/192\.168\.2\./ { split($4, a, "/"); print a[1]; exit }'
}

if [[ -z "$(detect_host_ip || true)" ]]; then
  USB_IFACE="$(ip -o link show 2>/dev/null | awk -F': ' '/enx|usb|rndis/ { print $2; exit }')"
  if [[ -n "$USB_IFACE" ]]; then
    echo "[host] Found USB interface '$USB_IFACE' without 192.168.2.x IP."
    if [[ "$EUID" -eq 0 ]]; then
      ip addr add "${HOST_IP}/24" dev "$USB_IFACE" 2>/dev/null || true
      ip link set "$USB_IFACE" up 2>/dev/null || true
    else
      echo "[host] Waiting for 192.168.2.x IP on '$USB_IFACE' (or run: sudo ip addr add ${HOST_IP}/24 dev ${USB_IFACE} && sudo ip link set ${USB_IFACE} up)..."
    fi
  else
    echo "[host] Waiting for phone USB network interface (connect phone via USB after flashing hybris-boot.img)..."
  fi
fi

# 2. Wait for host 192.168.2.x IP and phone debug shell (192.168.2.15:23)
echo "[wait] Waiting for phone debug shell at ${PHONE_IP}:${PHONE_PORT} ..."
WAIT_SECS=0
while true; do
  FOUND_IP="$(detect_host_ip || true)"
  if [[ -n "$FOUND_IP" ]]; then
    HOST_IP="$FOUND_IP"
    if python3 - "$PHONE_IP" "$PHONE_PORT" <<'PYCHK'
import socket, sys
s = socket.socket()
s.settimeout(1.5)
try:
    s.connect((sys.argv[1], int(sys.argv[2])))
    s.close()
    sys.exit(0)
except OSError:
    sys.exit(1)
PYCHK
    then
      echo "[ok] Connected to host=${HOST_IP}, phone=${PHONE_IP}:${PHONE_PORT}"
      break
    fi
  fi
  sleep 2
  WAIT_SECS=$((WAIT_SECS + 2))
  if (( WAIT_SECS >= 180 )); then
    echo "[error] Timed out waiting for ${PHONE_IP}:${PHONE_PORT}." >&2
    echo "        Make sure hybris-boot.img is flashed, phone is booted via USB, and host has a 192.168.2.x IP." >&2
    exit 1
  fi
done

python3 - "$TARBALL" "$KMODS_TAR" "$PHONE_IP" "$PHONE_PORT" "$HOST_IP" "$HTTP_PORT" "$ROOT_SIZE" "$KVER" <<'PYEOF'
import functools
import http.server
import os
import shutil
import socket
import socketserver
import sys
import tempfile
import threading
import time

tarball, kmods_tar, phone_ip, phone_port, host_ip, http_port, root_size, kver = sys.argv[1:]
phone_port = int(phone_port)
http_port = int(http_port)

serve_dir = tempfile.mkdtemp(prefix="luigi_install_")
try:
    os.symlink(os.path.abspath(tarball), os.path.join(serve_dir, "rootfs.tar.bz2"))
    has_kmods = bool(kmods_tar)
    if has_kmods:
        os.symlink(os.path.abspath(kmods_tar), os.path.join(serve_dir, "kmods.tar"))

    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=serve_dir)
    socketserver.TCPServer.allow_reuse_address = True
    httpd = socketserver.TCPServer((host_ip, http_port), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    print(f"[host] Serving files on http://{host_ip}:{http_port}/", flush=True)

    s = socket.socket()
    s.settimeout(10)
    s.connect((phone_ip, phone_port))
    time.sleep(0.8)
    try:
        s.recv(4096)
    except OSError:
        pass
    s.sendall(b"\n")
    time.sleep(0.3)
    try:
        s.recv(4096)
    except OSError:
        pass

    kmods_cmd = ""
    if has_kmods:
        kmods_cmd = (
            f"mkdir -p /target/lib/modules/{kver}; "
            f"wget -q -O - http://{host_ip}:{http_port}/kmods.tar | tar -xf - -C /target/lib/modules/{kver}; "
        )

    remote_cmd = (
        "set -e; "
        "umount /target/home 2>/dev/null || true; "
        "umount /target 2>/dev/null || true; "
        "/bin/lvm vgchange -an sailfish 2>/dev/null || true; "
        "/bin/lvm pvcreate -ff -y /dev/sda15; "
        "/bin/lvm vgcreate sailfish /dev/sda15; "
        f"/bin/lvm lvcreate -L {root_size} -n root sailfish; "
        "/bin/lvm lvcreate -l 100%FREE -n home sailfish; "
        "/bin/lvm vgchange -ay sailfish; "
        "/bin/lvm vgscan --mknodes; "
        "/bin/mke2fs -F -b 4096 -L root /dev/sailfish/root; "
        "/bin/mke2fs -F -b 4096 -L home /dev/sailfish/home; "
        "mkdir -p /target; "
        "mount -t ext4 /dev/sailfish/root /target; "
        "mkdir -p /target/home; "
        "mount -t ext4 /dev/sailfish/home /target/home; "
        "echo __EXTRACT_START__; "
        f"wget -q -O - http://{host_ip}:{http_port}/rootfs.tar.bz2 | bzcat | tar --numeric-owner -xf - -C /target; "
        + kmods_cmd
        + "rm -f /target/init_enter_debug; "
        "sync; "
        "umount /target/home /target; "
        "echo __INSTALL_OK__\n"
    )

    s.sendall(remote_cmd.encode())
    s.settimeout(300)
    buf = b""
    t0 = time.time()
    while time.time() - t0 < 600:
        chunk = s.recv(4096)
        if not chunk:
            break
        buf += chunk
        print(chunk.decode("utf-8", "replace"), end="", flush=True)
        if b"\r\n__INSTALL_OK__\r\n" in buf or b"\n__INSTALL_OK__\n" in buf:
            break

    if b"__INSTALL_OK__" in buf:
        print("\n[done] Sending reboot command...", flush=True)
        s.sendall(b"sync; reboot -f\n")
        time.sleep(1)
    else:
        print("\n[error] Did not receive __INSTALL_OK__ marker.", flush=True)
        sys.exit(1)

    s.close()
    httpd.shutdown()
finally:
    shutil.rmtree(serve_dir, ignore_errors=True)
PYEOF
