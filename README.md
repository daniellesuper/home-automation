# Home Automation — 100% Local, Zero Cloud

Fully local Home Assistant setup running on a Raspberry Pi 3B+.
No Amazon, no Google, no Nabu Casa. Every device communicates over LAN.

iPad 10 as wall-mounted kiosk dashboard. Kasa bulbs, Govee LED strips,
Kasa EP25 smart plugs with energy monitoring — all local.

---

## Primary Interface — HA Companion App

The **official Home Assistant Companion app** is the primary mobile interface for this setup.

| Platform | Link |
|----------|------|
| iOS | https://apps.apple.com/app/home-assistant/id1099568401 |
| Android | https://play.google.com/store/apps/details?id=io.homeassistant.companion.android |

Install the app, point it to `http://homeassistant.local:8123`, and log in with your HA credentials.

The custom Lovelace dashboards in the `lovelace/` folder are optional supplements — useful for the iPad kiosk display but not required for day-to-day mobile control.

---

## Architecture

```
[iPad 10 Dashboard] ←── Lovelace ───→ [Home Assistant OS @ Pi 3B+]
                                              │
                         ┌────────────────────┼───────────────────┐
                         │                    │                   │
                   [Kasa Devices]       [Govee Strips]    [ESPHome Sensors]
                   (TP-Link LAN)        (local UDP)        (native API)
                         │
                   [EP25 Plugs]
                   (energy monitor)
```

**Core principle:** If a device requires cloud to function, it gets replaced.

---

## Hardware Shopping List

### You Need (v1)

| Item | Where to Buy | Part # / Link | Est. Cost |
|------|-------------|---------------|-----------|
| Raspberry Pi 3B+ | Adafruit / Amazon | [Adafruit #3055](https://www.adafruit.com/product/3055) | ~$35 |
| 64GB Samsung EVO microSD | Amazon | [MB-ME64KA](https://www.amazon.com/dp/B09B1HMB9V) | ~$12 |
| **OR** USB SSD (128GB+) | Amazon | Samsung T7 [MU-PC500H](https://www.amazon.com/dp/B0874XN4D8) | ~$55 |
| **OR** USB SSD adapter | Amazon | Sabrent EC-UASP (with your own SSD) | ~$10 |
| Kasa EP25 smart plugs | Amazon | [EP25](https://www.amazon.com/dp/B09B3LHSXZ) | ~$10/ea |
| Kasa EP25 3-pack | Amazon | [EP25P3](https://www.amazon.com/dp/B0C3FSGZCH) | ~$24 |
| Micro USB power supply (3A) | Amazon | CanaKit 3.5A [CK-PI-PSU](https://www.amazon.com/dp/B07TYQRXTK) | ~$10 |
| Ethernet cable | Any | Cat5e or better | ~$5 |

**Total v1 hardware estimate: ~$60–120** (depending on SD vs SSD, plug count)

### Thermostat Replacement (v1.5)

| Option | Where | Part # | Cost |
|--------|-------|--------|------|
| Ecobee Lite (recommended) | Amazon / Best Buy | [EB-STATE6-01](https://www.amazon.com/dp/B09XXTQPXC) | ~$150 |
| Honeywell T6 Pro Z-Wave | Amazon | [TH6320ZW2003](https://www.amazon.com/dp/B01M24FZFM) | ~$120 |
| Z-Wave USB stick (if Honeywell) | Amazon | [Zooz ZST39](https://www.amazon.com/dp/B0BW17X9S6) | ~$35 |

### Voice Satellites (v2 — future)

| Item | Qty | Where | Cost |
|------|-----|-------|------|
| Raspberry Pi Zero 2W | 3 | [Adafruit #5291](https://www.adafruit.com/product/5291) | ~$15 ea |
| ReSpeaker 2-Mic HAT | 3 | [Seeed Studio](https://www.seeedstudio.com/ReSpeaker-2-Mics-Pi-HAT.html) | ~$12 ea |
| 3W mini speaker | 3 | Amazon — search "3W 4ohm speaker" | ~$5 ea |
| 16GB microSD | 3 | Samsung or SanDisk | ~$6 ea |
| **ESP32-S3-BOX-3 (alternative)** | per room | [Adafruit #5985](https://www.adafruit.com/product/5985) | ~$45 ea |

---

## Repository Structure

```
home-automation/
├── README.md                  ← you are here
├── BUILD-STATUS.md            ← what was built and decisions made
├── configuration.yaml         ← HA core config (Pi 3B+ optimized)
├── automations.yaml           ← all automations (YAML only, no UI)
├── scenes.yaml                ← Good Night, Movie Mode, Morning, etc.
├── scripts.yaml               ← reusable HA scripts
├── esphome/
│   ├── hallway_motion.yaml    ← HC-SR501 PIR sensor (D1 Mini)
│   └── bedroom_temp.yaml      ← DHT22 temp+humidity (D1 Mini)
├── lovelace/
│   ├── home.yaml              ← main dashboard (quick-action buttons, room grid)
│   ├── lights.yaml            ← full lighting control per room
│   └── energy.yaml            ← EP25 power monitoring + charts
├── scripts/
│   ├── flash-haos.sh          ← HAOS flashing helper
│   ├── network-lockdown.sh    ← block IoT devices from internet
│   └── test-connection.sh     ← verify Pi + HA + devices reachable
└── docs/
    ├── device-inventory.md    ← all devices, IPs, integration status
    └── setup-checklist.md     ← step-by-step setup guide
```

---

## Quick Start

### 1. Flash HAOS

```bash
# Download and flash in one step
./scripts/flash-haos.sh --target /dev/diskN

# Or download manually:
# https://github.com/home-assistant/operating-system/releases
# Use haos_rpi3-<version>.img.xz  ← 32-bit, NOT rpi3-64
```

### 2. First Boot

1. Insert SD card, connect Pi to Ethernet, power on
2. Wait 15–20 minutes (Pi 3B+ is slow on first boot)
3. Open http://homeassistant.local:8123
4. Create account, set location — **skip all cloud setup**

### 3. Upload Config

Copy the YAML files to `/config/` on your Pi using:
- HA File Editor add-on (Settings → Add-ons → File Editor)
- Or SSH/SCP if you have the Terminal add-on

Then create `/config/secrets.yaml` with your real values:

```yaml
home_latitude: 40.7128
home_longitude: -74.0060
home_elevation: 10
wifi_ssid: "YourNetwork"
wifi_password: "YourPassword"
ap_fallback_password: "changeme"
hallway_motion_api_key: ""   # openssl rand -base64 32
bedroom_temp_api_key: ""     # openssl rand -base64 32
ota_password: "changeme456"
```

### 4. Install HACS + Dashboard Cards

1. Install HACS: https://hacs.xyz/docs/use/download/download/
2. HACS → Frontend: install `mushroom`, `button-card`, `mini-graph-card`
3. Create dashboard: Settings → Dashboards → Add → paste from `lovelace/home.yaml`

### 5. Verify Everything

```bash
./scripts/test-connection.sh --devices
```

### 6. Network Lockdown (last step)

```bash
# Preview (no changes)
./scripts/network-lockdown.sh --dry-run

# Apply (on router or firewall host)
sudo ./scripts/network-lockdown.sh
```

---

## Full Setup Guide

→ See `docs/setup-checklist.md` for the complete step-by-step walkthrough.

---

## Automations Included

| Automation | Trigger | Action |
|-----------|---------|--------|
| Good Night | 11 PM daily OR dashboard button | All lights off, switches off |
| Hallway Motion Light | PIR sensor, after sunset | Hallway on 50%, auto-off after 5 min |
| High Energy Alert | Any EP25 > 1500W for 1 min | Persistent notification |
| All Off | Dashboard button | Kills everything |
| Movie Mode | Toggle via dashboard | Dim living room, Govee strip to ambient blue |
| Adaptive Lighting | Time/sun events | Shift color temp throughout the day |

---

## What's NOT Included (by design)

- ❌ Nabu Casa / cloud
- ❌ Google Home / Nest
- ❌ Alexa / Amazon cloud
- ❌ InfluxDB / Grafana (too heavy for Pi 3B+)
- ❌ VS Code add-on (too heavy for Pi 3B+)
- ❌ Voice processing (v2 — Pi 3B+ can't handle Whisper/Piper)

---

## Contributing / Updating

All config changes should go through git:

```bash
git add -A
git commit -m "feat: describe what changed"
git push
```

The Pi itself doesn't pull from git automatically — apply changes by uploading via File Editor or SSH.
