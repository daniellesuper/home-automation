# BUILD-STATUS.md — What Was Built

**Built by:** LeadEngineer 🔧
**Date:** 2026-04-07
**Plan source:** `/Users/dd/.openclaw/workspace/projects/home-automation/PLAN.md`
**Status:** ✅ v1 complete — all files built, git initialized, pushed to GitHub

---

## Files Delivered

### Core HA Config

| File | Status | Notes |
|------|--------|-------|
| `configuration.yaml` | ✅ | Pi 3B+ optimized: recorder limits (7 days, commit 30s), explicit component list (no default_config blob), template sensor for total home power, input_booleans for scene tracking |
| `automations.yaml` | ✅ | 10 automations: Good Night, Hallway Motion (wait_for_trigger pattern), High Energy Alert (parallel/max:5), All Off, Movie Mode on/off, Adaptive Lighting x4 (morning/afternoon/evening/night), Good Night flag clear |
| `scenes.yaml` | ✅ | 5 scenes: Good Night, Movie Mode, Morning, Evening Relax, All On — all with explicit mired values for color_temp |
| `scripts.yaml` | ✅ | 6 scripts: trigger_good_night, trigger_all_off, toggle_movie_mode, flash_light (with fields), set_room_color_temp (with fields), morning_wake_up (gradual sunrise), daily_energy_report |

### ESPHome

| File | Status | Notes |
|------|--------|-------|
| `esphome/hallway_motion.yaml` | ✅ | ESP8266/D1 Mini + HC-SR501 PIR. Native ESPHome API (not MQTT legacy). Encrypted API key, OTA, status LED, delayed_off filter (30s debounce), connectivity sensor |
| `esphome/bedroom_temp.yaml` | ✅ | ESP8266/D1 Mini + DHT22. Celsius→Fahrenheit conversion in filter lambda, sliding window moving average (3 samples), derived heat index sensor using Steadman formula |

### Lovelace Dashboards

| File | Status | Notes |
|------|--------|-------|
| `lovelace/home.yaml` | ✅ | mushroom-chips-card status bar, 2×3 room grid (mushroom-template-card), active state indicators, 4-button quick actions (All Off with confirmation, Good Night, Movie Mode, Morning) |
| `lovelace/lights.yaml` | ✅ | Per-room vertical stacks, mushroom-light-card with brightness+color_temp+color controls, scene preset buttons per room, all rooms covered |
| `lovelace/energy.yaml` | ✅ | Live power summary, mini-graph-card (1h rolling), per-plug grid cards with color-coded status, today's energy bar chart, high-draw alert template card, link to native HA Energy panel |

### Scripts

| File | Status | Notes |
|------|--------|-------|
| `scripts/flash-haos.sh` | ✅ | Full bash script: fetches latest version from GitHub, downloads+extracts .img.xz, safety checks (refuses /dev/sda /dev/disk0), supports balena-cli or dd fallback, macOS + Linux |
| `scripts/network-lockdown.sh` | ✅ | iptables + nftables backends auto-detected, --dry-run/--undo/--list-devices flags, blocks IoT→internet while preserving IoT→LAN and IoT→HA host |
| `scripts/test-connection.sh` | ✅ | Pings Pi, checks HTTP 8123, checks HA API endpoint, mDNS resolution, optional --devices flag for IoT ping sweep |

### Docs

| File | Status | Notes |
|------|--------|-------|
| `docs/device-inventory.md` | ✅ | All devices with IP reservation slots, entity IDs, local/cloud status, replace candidates tracker, DHCP reservation summary table |
| `docs/setup-checklist.md` | ✅ | 7-phase step-by-step guide: hardware prep, HAOS flash, core config, device integration, dashboard, network lockdown, final verification |
| `README.md` | ✅ | Full hardware shopping list with part numbers and Amazon links, repo structure, quick start, automation table, architecture diagram |

---

## Architecture Decisions

### Why explicit components instead of `default_config`
`default_config` pulls in ~20+ components including cloud, dhcp, ssdp, usb, zeroconf. On a Pi 3B+ with 1GB RAM, every component loaded is RAM used. Explicit list keeps footprint minimal.

### Why `wait_for_trigger` in motion automation instead of `delay`
Simple `delay` doesn't restart the timer if more motion is detected mid-countdown. `wait_for_trigger` with `mode: restart` means the light stays on as long as there's motion activity, then waits 5 minutes after it clears. Much better UX.

### Why automations fire via events (Good Night, All Off) instead of services
Dashboard button-cards fire HA events (using `action: call-service` → `event: fire_event`). Decoupling the trigger from the action means: (1) any automation or script can fire it, (2) it's testable from Developer Tools → Events, (3) no direct service call chains in the YAML.

### Why ESPHome native API instead of MQTT
ESPHome native API requires zero additional broker infrastructure, has auto-discovery in HA, supports encryption, and handles reconnection natively. MQTT would require Mosquitto add-on + broker config + topic management. Native API wins on simplicity for this setup.

### Why Celsius→Fahrenheit in ESPHome filter (not template sensor)
Converting in the device firmware means HA always receives °F — no template sensors needed, no conversion logic in automations, and the entity's `unit_of_measurement` is correct from the source.

### Recorder config rationale
- `purge_keep_days: 7` — 7 days of history is plenty; 30 days on Pi 3B+ SD card is a recipe for DB corruption
- `commit_interval: 30` — batches writes instead of writing every state change; reduces SD wear
- Excludes `automation` and `updater` domains — these generate a lot of events with zero dashboarding value

### Lovelace card choices
- **mushroom** — clean, touch-friendly, designed for mobile/tablet. Perfect for iPad kiosk.
- **button-card** — the only card that gives full control over visual state based on entity state. Used for dashboard action buttons with confirmation dialogs.
- **mini-graph-card** — lightweight compared to apexcharts; fine for the energy rollups needed here.

---

## Known Limitations / Future Work

| Item | Status | Notes |
|------|--------|-------|
| Amazon Smart Thermostat | ⚠️ HACS integration | Integrated via Alexa Media Player (HACS) by alandtse. Entity: `climate.amazon_thermostat`. Manual setup required: install HACS integration, sign in with Amazon account. Not fully local — cloud-assisted auth. |
| Govee local API | ⚠️ Model-dependent | Some Govee models cloud-only. Enable LAN Control in app and test; replace if it fails. |
| Voice processing | 🔮 v2 | Pi 3B+ can't run Whisper/Piper. Wyoming satellite plan is in PLAN.md. |
| HA Energy dashboard wiring | 🔧 Manual step | Energy entities need to be configured in Settings → Energy after EP25 plugs are added |
| `group.all_lights` | 🔧 Must create | Lovelace references this group for adaptive lighting. Create via Settings → Helpers → Group, or add to configuration.yaml |
| ESPHome secrets | 🔧 Manual step | Generate API keys: `openssl rand -base64 32` — add to /config/secrets.yaml before flashing |

---

## Git

Repository: `git@github.com:daniellesuper/home-automation.git`
Initial commit includes all files above.
