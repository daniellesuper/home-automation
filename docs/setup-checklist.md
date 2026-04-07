# Setup Checklist — Home Automation v1

Step-by-step guide for getting your fully local smart home running.
Work through this in order — some steps depend on prior ones.

---

## Before You Start

- [ ] You have a Raspberry Pi 3B+
- [ ] You have a 64GB+ microSD card (Samsung EVO or SanDisk High Endurance) **OR** a USB SSD (128GB+) + USB-to-SATA adapter
- [ ] Your router lets you assign DHCP reservations (most do)
- [ ] You have an Ethernet cable to plug the Pi into your router

---

## Phase 1 — Hardware Prep

### 1.1 Assign Static IPs on Your Router

Before anything else, assign DHCP reservations for every device.
Find your router admin panel (usually http://192.168.1.1 or http://192.168.0.1) and look for "DHCP Reservations" or "Static Leases."

Reserve the following (match to your actual device MACs):

```
192.168.1.50    → Pi 3B+ (HAOS)
192.168.1.101   → ESPHome Hallway Motion
192.168.1.102   → ESPHome Bedroom Temp
192.168.1.110   → Kasa Living Room Bulb
192.168.1.111   → Kasa Bedroom Bulb
192.168.1.112   → Kasa Kitchen Switch
(etc. — see docs/device-inventory.md for full list)
```

- [ ] DHCP reservations set for Pi and all IoT devices

### 1.2 Kasa App — Do This Now While You Still Have Cloud

The Kasa app requires internet to update firmware. Do this **before** blocking devices from the internet.

- [ ] Open the Kasa app on your phone
- [ ] For each Kasa device → Settings → Firmware Update → Update if available
- [ ] Verify each device shows as online
- [ ] Note the MAC address of each Kasa device (for DHCP reservations)

### 1.3 Govee App — Enable LAN Control

The Govee local API requires a toggle in the app.

- [ ] Open the Govee app
- [ ] For each LED strip: go to device Settings → LAN Control → Enable
- [ ] Note the MAC address of each Govee device

### 1.4 Order Kasa EP25 Plugs

Replace every Alexa plug with an EP25 (count your Alexa plugs first).

- [ ] Count Alexa plugs: ___
- [ ] Order EP25 plugs: https://www.amazon.com/Kasa-Smart-Plug-Matter-EP25/dp/B09B3LHSXZ
  - 3-pack (EP25P3): https://www.amazon.com/dp/B0C3FSGZCH
- [ ] Plugs ordered ✓

---

## Phase 2 — Flash HAOS

### 2.1 Download and Flash

```bash
# Option 1: Use the flash script (recommended)
./scripts/flash-haos.sh --target /dev/diskN

# Option 2: Manual
# Download: https://github.com/home-assistant/operating-system/releases
# File: haos_rpi3-<version>.img.xz  ← 32-bit, correct for Pi 3B+
# Flash with Balena Etcher or Raspberry Pi Imager
```

**⚠️ Use `haos_rpi3` (32-bit), NOT `haos_rpi3-64` — 64-bit wastes RAM on a 1GB board.**

- [ ] HAOS image downloaded
- [ ] Flashed to SD card / USB SSD
- [ ] Media inserted into Pi

### 2.2 First Boot

- [ ] Connect Pi to Ethernet (wired, not Wi-Fi — more stable)
- [ ] Power on Pi
- [ ] Wait **15-20 minutes** — Pi 3B+ is slow on first boot, this is normal
- [ ] Access onboarding: http://homeassistant.local:8123
  - If that doesn't work: http://192.168.1.50:8123 (your Pi's reserved IP)
- [ ] Create admin account
- [ ] Set location, time zone, unit system (imperial / Eastern)
- [ ] **Skip** any Nabu Casa / cloud setup — click "Skip" everywhere

---

## Phase 3 — Core Configuration

### 3.1 Install Add-ons

Go to: Settings → Add-ons → Add-on Store

- [ ] Install **File Editor** — lets you edit YAML files from the browser
- [ ] Install **ESPHome** — for your Arduino/ESP sensors
- [ ] Install **Mosquitto Broker** — only needed if using MQTT; skip if ESPHome only

### 3.2 Upload Config Files

Using File Editor (or SSH if you prefer):

- [ ] Upload `configuration.yaml` → `/config/configuration.yaml`
- [ ] Upload `automations.yaml` → `/config/automations.yaml`
- [ ] Upload `scenes.yaml` → `/config/scenes.yaml`
- [ ] Upload `scripts.yaml` → `/config/scripts.yaml`
- [ ] Create `/config/secrets.yaml` with your actual values:

```yaml
# /config/secrets.yaml
home_latitude: 40.7128       # ← your actual lat
home_longitude: -74.0060     # ← your actual lon
home_elevation: 10           # ← meters above sea level
wifi_ssid: "YourNetworkName"
wifi_password: "YourWiFiPassword"
ap_fallback_password: "changeme123"
hallway_motion_api_key: ""   # ← generate with: openssl rand -base64 32
bedroom_temp_api_key: ""     # ← generate with: openssl rand -base64 32
ota_password: "changeme456"  # ← choose a strong password
```

- [ ] secrets.yaml created with real values
- [ ] Restart HA: Settings → System → Restart

### 3.3 Install HACS (for dashboard cards)

HACS = Home Assistant Community Store. Needed for mushroom + button-card.

1. Go to: https://hacs.xyz/docs/use/download/download/
2. Follow the installation instructions (involves pasting a command in the terminal add-on)

- [ ] HACS installed
- [ ] Restart HA

### 3.4 Install Frontend Cards via HACS

HACS → Frontend → + Explore & Download

- [ ] Install **mushroom** (mushroom cards)
- [ ] Install **button-card**
- [ ] Install **mini-graph-card**
- [ ] Install **apexcharts-card** (optional, for detailed charts)
- [ ] Hard refresh browser after installing (Cmd+Shift+R / Ctrl+Shift+R)

---

## Phase 4 — Integrate Devices

### 4.1 Kasa / TP-Link

Settings → Devices & Services → Add Integration → "TP-Link Smart Home"

- [ ] Integration added
- [ ] Devices auto-discovered (if not, add manually by IP)
- [ ] Rename entities to match the scheme in device-inventory.md:
  - light.living_room, light.bedroom, light.kitchen, etc.
- [ ] Verify all Kasa devices respond to on/off from HA

### 4.2 Govee

Settings → Devices & Services → Add Integration → "Govee Light Local"

- [ ] Try native integration first
- [ ] If your model isn't supported: install "Govee LAN" via HACS and use that
- [ ] Rename entities: light.govee_living_room_strip, light.govee_bedroom_strip
- [ ] Verify color and brightness control works

### 4.3 ESPHome Sensors

1. Flash sensors using ESPHome add-on:
   - Open ESPHome add-on dashboard
   - Create new device, paste in hallway_motion.yaml / bedroom_temp.yaml contents
   - Click "Install" → "Plug into this computer" for first flash (OTA thereafter)

- [ ] hallway_motion sensor flashed and online
- [ ] bedroom_temp sensor flashed and online
- [ ] Sensors appear in Settings → Devices & Services → ESPHome

### 4.4 EP25 Plugs (when they arrive)

- [ ] Plug in each EP25 and connect via Kasa app (first time only)
- [ ] It will auto-discover in HA → TP-Link integration
- [ ] Verify energy monitoring sensors appear (sensor.NAME_current_consumption)

---

## Phase 5 — Dashboard

### 5.1 Create Lovelace Dashboard

Settings → Dashboards → Add Dashboard → Name: "Home"

- [ ] Dashboard created
- [ ] Click Edit → Raw config editor
- [ ] Paste contents of `lovelace/home.yaml`
- [ ] Save, verify layout looks right

### 5.2 Create Lights and Energy Views

In the same dashboard, add additional views:

- [ ] Add view → paste `lovelace/lights.yaml` (as a separate view)
- [ ] Add view → paste `lovelace/energy.yaml` (as a separate view)

### 5.3 iPad Setup

- [ ] Install Home Assistant Companion App from App Store
- [ ] Open app → connect to: http://192.168.1.50:8123
- [ ] Log in with your HA credentials
- [ ] Set the "Home" dashboard as default
- [ ] Enable Guided Access (Settings → Accessibility → Guided Access) to lock into kiosk mode:
  1. Triple-click the side button to enable
  2. Circle any areas to disable (volume buttons, etc.)
  3. Set a passcode

---

## Phase 6 — Network Lockdown

**Only do this AFTER verifying all devices work in HA.**

```bash
# Preview what will be blocked (no changes yet)
./scripts/network-lockdown.sh --dry-run

# Apply (run on your router or Linux firewall host)
sudo ./scripts/network-lockdown.sh

# Verify devices still respond
./scripts/test-connection.sh --devices
```

- [ ] Dry run reviewed
- [ ] Lockdown applied
- [ ] All HA-controlled devices still respond after lockdown
- [ ] Any device that BREAKS after lockdown → add to replace list

---

## Phase 7 — Verify Everything

Run the connection test:

```bash
./scripts/test-connection.sh --devices --verbose
```

### Final v1 Checklist

- [ ] HAOS running on Pi 3B+ with stable uptime (check Settings → System → System Health)
- [ ] All Kasa devices controllable from HA (no Kasa app needed)
- [ ] Govee lights controllable from HA
- [ ] All Alexa plugs replaced with Kasa EP25
- [ ] iPad showing Lovelace dashboard in kiosk mode
- [ ] "Good Night" automation triggers at 11 PM
- [ ] Hallway motion light automation works after sunset
- [ ] "All Off" button on dashboard works
- [ ] Energy monitoring showing watt readings from EP25 plugs
- [ ] All IoT devices blocked from internet — still functional
- [ ] Amazon thermostat replacement ordered

---

## Troubleshooting

### HA won't load after config change
```
# Check config validity before restarting:
# Developer Tools → YAML → Check Configuration
# Or via CLI: ha core check
```

### Kasa device not discovered
- Check the device IP matches your DHCP reservation
- Try adding manually: TP-Link integration → Add Entry → Enter IP

### ESPHome device offline
- Check the API key in secrets.yaml matches the device config
- Try OTA update or re-flash

### Dashboard cards show as errors
- Hard refresh browser (Cmd+Shift+R)
- Verify mushroom and button-card are installed via HACS
- Check HA logs: Settings → System → Logs

### Pi is very slow / restarts take 10+ minutes
- This is normal on SD card — upgrade to USB SSD boot
- Check recorder settings are applied (purge_keep_days: 7)
- Reduce add-ons — remove any you don't use
