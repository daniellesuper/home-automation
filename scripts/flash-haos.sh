#!/usr/bin/env bash
# ============================================================
# flash-haos.sh — HAOS flashing helper for Raspberry Pi 3B+
# Usage: ./scripts/flash-haos.sh [--target /dev/diskN] [--version 12.x]
# Requires: balena-cli OR pi-imager (macOS/Linux)
# ============================================================

set -euo pipefail

# ── Config ───────────────────────────────────────────────────
PI_MODEL="rpi3"                   # 32-bit — correct for 1GB Pi 3B+
# DO NOT use rpi3-64 — wastes RAM on 1GB board
HAOS_BASE_URL="https://github.com/home-assistant/operating-system/releases"
DEFAULT_VERSION="latest"

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

log()  { echo -e "${CYAN}[HAOS]${NC} $*"; }
ok()   { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[✗]${NC} $*"; exit 1; }

# ── Parse args ────────────────────────────────────────────────
TARGET_DEVICE=""
HAOS_VERSION="$DEFAULT_VERSION"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t)
      TARGET_DEVICE="$2"; shift 2 ;;
    --version|-v)
      HAOS_VERSION="$2"; shift 2 ;;
    --help|-h)
      echo "Usage: $0 [--target /dev/diskN] [--version 12.3]"
      echo "  --target   Block device to flash (e.g. /dev/disk4 on macOS, /dev/sdb on Linux)"
      echo "  --version  HAOS version (default: latest from GitHub releases)"
      exit 0 ;;
    *)
      err "Unknown argument: $1" ;;
  esac
done

# ── Detect OS ────────────────────────────────────────────────
OS="$(uname -s)"
log "Running on: $OS"

# ── Verify dependencies ───────────────────────────────────────
check_dep() {
  command -v "$1" &>/dev/null || err "Required tool not found: $1 — install it first."
}

if command -v balena &>/dev/null; then
  FLASH_TOOL="balena"
  ok "Found balena CLI"
elif command -v dd &>/dev/null; then
  FLASH_TOOL="dd"
  warn "balena CLI not found — falling back to dd (manual, use with caution)"
else
  err "No flash tool found. Install balena CLI: https://github.com/balena-io/balena-cli"
fi

check_dep curl
check_dep xz

# ── Resolve version ───────────────────────────────────────────
if [[ "$HAOS_VERSION" == "latest" ]]; then
  log "Fetching latest HAOS version from GitHub..."
  HAOS_VERSION=$(curl -sI "${HAOS_BASE_URL}/latest" | grep -i "location:" | sed 's|.*tag/||' | tr -d '[:space:]')
  ok "Latest version: $HAOS_VERSION"
fi

IMAGE_FILENAME="haos_${PI_MODEL}-${HAOS_VERSION}.img.xz"
IMAGE_URL="${HAOS_BASE_URL}/download/${HAOS_VERSION}/${IMAGE_FILENAME}"
DOWNLOAD_DIR="${TMPDIR:-/tmp}"
IMAGE_PATH="${DOWNLOAD_DIR}/${IMAGE_FILENAME}"
EXTRACTED_PATH="${IMAGE_PATH%.xz}"

# ── Download image ────────────────────────────────────────────
if [[ -f "$EXTRACTED_PATH" ]]; then
  warn "Image already extracted at $EXTRACTED_PATH — skipping download."
elif [[ -f "$IMAGE_PATH" ]]; then
  warn "Compressed image already at $IMAGE_PATH — skipping download."
else
  log "Downloading HAOS ${HAOS_VERSION} for ${PI_MODEL}..."
  log "URL: $IMAGE_URL"
  curl -L --progress-bar -o "$IMAGE_PATH" "$IMAGE_URL" \
    || err "Download failed. Check the version and your internet connection."
  ok "Downloaded to $IMAGE_PATH"
fi

# ── Extract ────────────────────────────────────────────────────
if [[ ! -f "$EXTRACTED_PATH" ]]; then
  log "Extracting $IMAGE_FILENAME..."
  xz -dk "$IMAGE_PATH" \
    || err "Extraction failed — file may be corrupted. Delete and re-run."
  ok "Extracted to $EXTRACTED_PATH"
fi

# ── List block devices ────────────────────────────────────────
log "Available block devices:"
if [[ "$OS" == "Darwin" ]]; then
  diskutil list | grep -E "^/dev/disk|external|synthesized" || true
else
  lsblk -d -o NAME,SIZE,MODEL 2>/dev/null || ls /dev/sd* /dev/mmcblk* 2>/dev/null | head -20 || true
fi

# ── Confirm target device ─────────────────────────────────────
if [[ -z "$TARGET_DEVICE" ]]; then
  echo ""
  warn "No target device specified. Which device is your SD card / SSD?"
  read -rp "Enter device (e.g. /dev/disk4 or /dev/sdb): " TARGET_DEVICE
fi

[[ -z "$TARGET_DEVICE" ]] && err "No target device provided."
[[ ! -b "$TARGET_DEVICE" ]] && err "Device $TARGET_DEVICE not found or is not a block device."

# ── Safety: refuse to flash system disks ──────────────────────
DANGEROUS_PATTERNS=("/dev/sda" "/dev/disk0" "/dev/nvme0n1")
for dangerous in "${DANGEROUS_PATTERNS[@]}"; do
  if [[ "$TARGET_DEVICE" == "$dangerous" ]]; then
    err "REFUSED: $TARGET_DEVICE looks like a primary system disk. Aborting to prevent data loss."
  fi
done

# ── Confirm flash ─────────────────────────────────────────────
echo ""
warn "About to flash HAOS $HAOS_VERSION to: $TARGET_DEVICE"
warn "THIS WILL ERASE ALL DATA ON $TARGET_DEVICE"
echo ""
read -rp "Type YES to confirm: " CONFIRM
[[ "$CONFIRM" != "YES" ]] && err "Aborted."

# ── Unmount disk (macOS) ───────────────────────────────────────
if [[ "$OS" == "Darwin" ]]; then
  log "Unmounting $TARGET_DEVICE..."
  diskutil unmountDisk "$TARGET_DEVICE" || warn "Could not unmount — may be already unmounted."
fi

# ── Flash ─────────────────────────────────────────────────────
log "Flashing to $TARGET_DEVICE..."
if [[ "$FLASH_TOOL" == "balena" ]]; then
  balena local flash "$EXTRACTED_PATH" --drive "$TARGET_DEVICE" --yes \
    || err "Flash failed."
else
  # dd fallback — use rdisk for speed on macOS
  if [[ "$OS" == "Darwin" ]]; then
    RAW_DEVICE="${TARGET_DEVICE/disk/rdisk}"
    sudo dd if="$EXTRACTED_PATH" of="$RAW_DEVICE" bs=4m status=progress \
      || err "dd flash failed."
  else
    sudo dd if="$EXTRACTED_PATH" of="$TARGET_DEVICE" bs=4M status=progress oflag=sync \
      || err "dd flash failed."
  fi
fi

ok "Flash complete! Remove SD card, insert into Pi 3B+, and power on."
echo ""
log "Next steps:"
echo "  1. Connect Pi to Ethernet (wired strongly preferred)"
echo "  2. Wait 15-20 minutes for first boot"
echo "  3. Access HA at: http://homeassistant.local:8123"
echo "     or: http://<your-pi-static-ip>:8123"
echo "  4. DO NOT configure Nabu Casa — stay local-only"
echo ""
ok "Done."
