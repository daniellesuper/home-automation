#!/usr/bin/env bash
# ============================================================
# network-lockdown.sh — Block smart home devices from internet
# Adds iptables/nftables rules to prevent IoT devices from
# reaching the internet while allowing LAN-only operation.
#
# PREREQUISITES:
#   - Linux router/firewall (OpenWrt, Pi-hole host, iptables host)
#   - OR: run on Pi itself to block outbound from HA's network
#   - Root/sudo access
#
# Usage:
#   ./scripts/network-lockdown.sh [--dry-run] [--undo]
#   ./scripts/network-lockdown.sh --list-devices
#
# IMPORTANT: Run --dry-run first, then verify devices still
# respond to HA before removing --dry-run.
# ============================================================

set -euo pipefail

# ── Device IPs to block (EDIT THESE to match your network) ───
# Format: "IP description"
BLOCKED_DEVICES=(
  "192.168.1.110  kasa-living-room-bulb"
  "192.168.1.111  kasa-bedroom-bulb"
  "192.168.1.112  kasa-kitchen-switch"
  "192.168.1.113  kasa-ep25-tv-plug"
  "192.168.1.114  kasa-ep25-kitchen-plug"
  "192.168.1.115  kasa-ep25-office-plug"
  "192.168.1.116  kasa-ep25-bedroom-plug"
  "192.168.1.120  govee-living-room-strip"
  "192.168.1.121  govee-bedroom-strip"
  "192.168.1.101  esphome-hallway-motion"
  "192.168.1.102  esphome-bedroom-temp"
)

# ── LAN subnet (traffic within this subnet is ALLOWED) ───────
LAN_SUBNET="192.168.1.0/24"

# ── Pi/HA host IP (never block) ───────────────────────────────
HA_HOST_IP="192.168.1.50"

# ── DNS servers (allow for initial name resolution) ───────────
# After lockdown, devices shouldn't need DNS — but this prevents
# false-positive failures on initial bring-up.
LOCAL_DNS="192.168.1.1"

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; NC='\033[0m'

log()  { echo -e "${CYAN}[LOCKDOWN]${NC} $*"; }
ok()   { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[✗]${NC} $*"; exit 1; }

DRY_RUN=false
UNDO=false
LIST=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run|-n) DRY_RUN=true; shift ;;
    --undo|-u)    UNDO=true; shift ;;
    --list-devices) LIST=true; shift ;;
    --help|-h)
      echo "Usage: $0 [--dry-run] [--undo] [--list-devices]"
      echo "  --dry-run   Print rules without applying"
      echo "  --undo      Remove all lockdown rules"
      echo "  --list-devices  Show configured device list"
      exit 0 ;;
    *) err "Unknown argument: $1" ;;
  esac
done

# ── List mode ─────────────────────────────────────────────────
if $LIST; then
  echo "Configured IoT devices for lockdown:"
  for device in "${BLOCKED_DEVICES[@]}"; do
    ip=$(echo "$device" | awk '{print $1}')
    desc=$(echo "$device" | awk '{$1=""; print $0}' | xargs)
    echo "  $ip  — $desc"
  done
  exit 0
fi

# ── Check for root ────────────────────────────────────────────
if [[ "$(id -u)" -ne 0 ]] && ! $DRY_RUN; then
  err "Must run as root (or with sudo) to modify firewall rules. Use --dry-run to preview."
fi

# ── Detect iptables vs nftables ───────────────────────────────
if command -v nft &>/dev/null; then
  FIREWALL="nftables"
elif command -v iptables &>/dev/null; then
  FIREWALL="iptables"
else
  err "Neither nftables nor iptables found. Install one first."
fi

log "Firewall backend: $FIREWALL"
$DRY_RUN && warn "DRY RUN — no changes will be made"

# ── Execute or print command ──────────────────────────────────
run() {
  if $DRY_RUN; then
    echo "  [DRY RUN] $*"
  else
    eval "$@"
  fi
}

# ── IPTABLES RULES ────────────────────────────────────────────
apply_iptables() {
  local action="$1"  # -A (add) or -D (delete)

  for device in "${BLOCKED_DEVICES[@]}"; do
    ip=$(echo "$device" | awk '{print $1}')
    desc=$(echo "$device" | awk '{$1=""; print $0}' | xargs)

    log "$([[ $action == "-A" ]] && echo "Blocking" || echo "Unblocking") $ip ($desc)"

    # Block all outbound internet traffic from this device
    # Allow: LAN subnet (192.168.1.0/24), HA host, local DNS
    run "iptables $action FORWARD -s $ip ! -d $LAN_SUBNET -j DROP"

    if [[ $action == "-A" ]]; then
      ok "  Blocked: $ip ($desc) — LAN still works"
    else
      ok "  Unblocked: $ip ($desc)"
    fi
  done
}

# ── NFTABLES RULES ────────────────────────────────────────────
apply_nftables() {
  if $UNDO; then
    log "Removing nftables IoT lockdown table..."
    run "nft delete table inet iot_lockdown 2>/dev/null || true"
    ok "nftables IoT lockdown table removed."
    return
  fi

  log "Applying nftables IoT lockdown rules..."

  # Build IP set string
  local ip_set=""
  for device in "${BLOCKED_DEVICES[@]}"; do
    ip=$(echo "$device" | awk '{print $1}')
    ip_set="${ip_set}${ip}, "
  done
  ip_set="${ip_set%, }"  # trim trailing comma

  local nft_script="
table inet iot_lockdown {
  set iot_devices {
    type ipv4_addr
    flags interval
    elements = { ${ip_set} }
  }

  chain forward {
    type filter hook forward priority 0; policy accept;

    # Block IoT devices from reaching internet (non-LAN destinations)
    ip saddr @iot_devices ip daddr != ${LAN_SUBNET} counter drop comment \"IoT internet lockdown\"

    # Allow IoT -> HA host explicitly
    ip saddr @iot_devices ip daddr ${HA_HOST_IP} accept comment \"Allow IoT -> HA\"

    # Allow IoT -> local DNS
    ip saddr @iot_devices ip daddr ${LOCAL_DNS} udp dport 53 accept comment \"Allow IoT -> local DNS\"
    ip saddr @iot_devices ip daddr ${LOCAL_DNS} tcp dport 53 accept comment \"Allow IoT -> local DNS TCP\"
  }
}
"

  if $DRY_RUN; then
    echo ""
    echo "=== nftables rules (DRY RUN) ==="
    echo "$nft_script"
    echo "================================"
  else
    echo "$nft_script" | nft -f -
    ok "nftables rules applied."
  fi
}

# ── Main ──────────────────────────────────────────────────────
if $UNDO; then
  log "Removing lockdown rules..."
  if [[ "$FIREWALL" == "iptables" ]]; then
    apply_iptables "-D"
  else
    apply_nftables
  fi
  ok "Lockdown removed. Devices can reach internet again."
else
  log "Applying internet lockdown for ${#BLOCKED_DEVICES[@]} IoT devices..."
  if [[ "$FIREWALL" == "iptables" ]]; then
    apply_iptables "-A"
  else
    apply_nftables
  fi

  echo ""
  ok "Lockdown applied."
  echo ""
  log "Next: verify devices still respond to Home Assistant:"
  echo "  ./scripts/test-connection.sh"
  echo ""
  warn "IMPORTANT: These rules are NOT persistent across reboots."
  warn "To persist iptables: install iptables-persistent and run: netfilter-persistent save"
  warn "To persist nftables: save to /etc/nftables.conf and enable nftables.service"
  echo ""
  log "Devices that FAIL after lockdown → add to replace list (they need cloud)."
fi
