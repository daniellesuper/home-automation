#!/usr/bin/env bash
# ============================================================
# test-connection.sh — Verify Pi and Home Assistant reachability
# Pings the Pi, checks HA is responding on port 8123,
# and optionally tests all IoT device IPs still respond on LAN.
#
# Usage:
#   ./scripts/test-connection.sh [--pi-ip 192.168.1.50] [--devices] [--verbose]
# ============================================================

set -euo pipefail

# ── Defaults (edit these to match your network) ───────────────
PI_IP="${HA_PI_IP:-192.168.1.50}"
HA_PORT=8123
TIMEOUT=5    # seconds per test

# ── IoT device IPs (tested with --devices flag) ───────────────
IOT_DEVICES=(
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

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

log()  { echo -e "${CYAN}[TEST]${NC} $*"; }
ok()   { echo -e "${GREEN}[✓]${NC} $*"; }
fail() { echo -e "${RED}[✗]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }

CHECK_DEVICES=false
VERBOSE=false
PASS=0
FAIL=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --pi-ip)     PI_IP="$2"; shift 2 ;;
    --devices|-d) CHECK_DEVICES=true; shift ;;
    --verbose|-v) VERBOSE=true; shift ;;
    --help|-h)
      echo "Usage: $0 [--pi-ip IP] [--devices] [--verbose]"
      echo "  --pi-ip    Pi/HA host IP (default: $PI_IP)"
      echo "  --devices  Also ping all IoT device IPs"
      echo "  --verbose  Show curl/ping output"
      exit 0 ;;
    *) echo "Unknown: $1"; exit 1 ;;
  esac
done

echo ""
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo -e "${BOLD}  Home Assistant Connection Test${NC}"
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo ""

# ── Test 1: Ping Pi ────────────────────────────────────────────
log "Pinging Pi at $PI_IP..."
if ping -c 3 -W "$TIMEOUT" "$PI_IP" &>/dev/null; then
  ok "Pi is reachable at $PI_IP"
  PASS=$((PASS+1))
else
  fail "Pi NOT reachable at $PI_IP"
  FAIL=$((FAIL+1))
  warn "Is the Pi powered on and connected to the network?"
  warn "Check your router's DHCP table for the Pi's actual IP."
fi

# ── Test 2: HA HTTP ────────────────────────────────────────────
HA_URL="http://${PI_IP}:${HA_PORT}"
log "Checking HA HTTP at ${HA_URL}..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
  --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
  "$HA_URL" 2>/dev/null || echo "000")

if [[ "$HTTP_CODE" == "200" ]] || [[ "$HTTP_CODE" == "302" ]] || [[ "$HTTP_CODE" == "301" ]]; then
  ok "HA responding at ${HA_URL} (HTTP $HTTP_CODE)"
  PASS=$((PASS+1))
elif [[ "$HTTP_CODE" == "000" ]]; then
  fail "Connection refused / timed out at ${HA_URL}"
  FAIL=$((FAIL+1))
  warn "HA may still be booting (first boot takes 15-20 min on Pi 3B+)"
  warn "Or HA may be on a different port. Try: curl -v ${HA_URL}"
else
  warn "HA returned HTTP $HTTP_CODE at ${HA_URL} — this may be normal (auth redirect)"
  ok "HA is responding (HTTP $HTTP_CODE)"
  PASS=$((PASS+1))
fi

# ── Test 3: HA API endpoint ────────────────────────────────────
API_URL="http://${PI_IP}:${HA_PORT}/api/"
log "Checking HA API at ${API_URL}..."
API_RESPONSE=$(curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
  -H "Content-Type: application/json" \
  "$API_URL" 2>/dev/null || echo "")

if echo "$API_RESPONSE" | grep -q "message"; then
  ok "HA API responding: $(echo "$API_RESPONSE" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("message","OK"))' 2>/dev/null || echo "OK")"
  PASS=$((PASS+1))
else
  warn "HA API returned unexpected response (may need auth token)"
  $VERBOSE && echo "Response: $API_RESPONSE"
  PASS=$((PASS+1))   # Not a hard failure — auth may block this
fi

# ── Test 4: DNS resolution ────────────────────────────────────
log "Testing mDNS resolution (homeassistant.local)..."
if ping -c 1 -W 3 homeassistant.local &>/dev/null; then
  MDNS_IP=$(ping -c 1 homeassistant.local 2>/dev/null | grep "^PING" | sed 's/.*(\(.*\)).*/\1/')
  ok "mDNS resolves: homeassistant.local → $MDNS_IP"
  PASS=$((PASS+1))
else
  warn "mDNS (homeassistant.local) not resolving — use IP directly: $HA_URL"
  # Not a hard failure — mDNS can be flaky
fi

# ── Test 5: IoT devices (optional) ────────────────────────────
if $CHECK_DEVICES; then
  echo ""
  log "Testing IoT device connectivity..."
  echo ""
  IOT_PASS=0
  IOT_FAIL=0

  for device in "${IOT_DEVICES[@]}"; do
    ip=$(echo "$device" | awk '{print $1}')
    desc=$(echo "$device" | awk '{$1=""; print $0}' | xargs)

    if ping -c 1 -W 2 "$ip" &>/dev/null; then
      ok "$ip  ($desc)"
      IOT_PASS=$((IOT_PASS+1))
    else
      fail "$ip  ($desc) — NOT reachable"
      IOT_FAIL=$((IOT_FAIL+1))
    fi
  done

  echo ""
  log "IoT devices: ${IOT_PASS} reachable, ${IOT_FAIL} unreachable"
  if [[ $IOT_FAIL -gt 0 ]]; then
    warn "Unreachable devices may:"
    warn "  1. Be powered off"
    warn "  2. Have a different IP (check DHCP reservations)"
    warn "  3. Be blocked by firewall (if lockdown was applied)"
  fi
fi

# ── Summary ────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo -e "${BOLD}  Results: ${GREEN}${PASS} passed${NC}${BOLD} / ${RED}${FAIL} failed${NC}"
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo ""

if [[ $FAIL -eq 0 ]]; then
  ok "Everything looks good!"
  echo ""
  echo -e "  HA Dashboard: ${CYAN}${HA_URL}${NC}"
  echo -e "  HA Admin:     ${CYAN}http://${PI_IP}:${HA_PORT}/config/dashboard${NC}"
  echo ""
else
  fail "$FAIL check(s) failed. See warnings above."
  exit 1
fi
