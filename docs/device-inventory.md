# Device Inventory — Home Automation v1

Last updated: 2026-04-07

## Legend

| Symbol | Meaning |
|--------|---------|
| ✅ | Working, local, integrated |
| ⚠️ | Working but cloud-dependent (replace candidate) |
| 🔧 | Not yet set up |
| ❌ | Cloud-locked, must replace |
| 🛒 | Need to purchase |

---

## Infrastructure

| Device | IP Reservation | MAC | Status | Notes |
|--------|---------------|-----|--------|-------|
| Raspberry Pi 3B+ | 192.168.1.50 | — | 🔧 | HAOS host. Assign static IP on router before first boot. |
| iPad 10 | 192.168.1.200 | — | 🔧 | Dashboard client. Wi-Fi only. |
| Home Router | 192.168.1.1 | — | ✅ | Gateway/DNS. Configure DHCP reservations here. |

---

## Lighting — Kasa (TP-Link)

> Integration: `tplink` (Settings → Devices & Services → TP-Link Smart Home)
> Local API: Yes (KLAP/AES after initial pairing)
> Post-setup: Block from internet at router

| Device | Entity ID | IP Reservation | Room | Status | Notes |
|--------|-----------|---------------|------|--------|-------|
| Kasa Bulb | light.living_room | 192.168.1.110 | Living Room | 🔧 | Update firmware via Kasa app first |
| Kasa Bulb | light.bedroom | 192.168.1.111 | Bedroom | 🔧 | |
| Kasa Switch | switch.kitchen | 192.168.1.112 | Kitchen | 🔧 | |
| Kasa Switch | switch.hallway_switch | 192.168.1.113 | Hallway | 🔧 | |
| Kasa Switch | switch.office | 192.168.1.114 | Office | 🔧 | |

---

## Smart Plugs

### Kasa EP25 (Replacing Alexa plugs)

> Integration: `tplink`
> Energy monitoring: Yes (sensor.NAME_current_consumption, sensor.NAME_today_energy)
> Local API: Yes
> Post-setup: Block from internet

| Device | Entity IDs | IP Reservation | Location | Status | Notes |
|--------|-----------|---------------|----------|--------|-------|
| Kasa EP25 | switch.living_room_tv_plug / sensor.living_room_tv_plug_* | 192.168.1.115 | TV | 🛒 | ~$10/ea or $24/3-pack |
| Kasa EP25 | switch.kitchen_counter_plug / sensor.kitchen_counter_plug_* | 192.168.1.116 | Kitchen counter | 🛒 | |
| Kasa EP25 | switch.office_desk_plug / sensor.office_desk_plug_* | 192.168.1.117 | Office desk | 🛒 | |
| Kasa EP25 | switch.bedroom_plug / sensor.bedroom_plug_* | 192.168.1.118 | Bedroom | 🛒 | |

### Alexa Smart Plugs (Being Replaced)

| Device | Status | Replacement |
|--------|--------|-------------|
| Alexa Smart Plug (×all) | ❌ Cloud-locked | Kasa EP25 — order now |

---

## Lighting — Govee

> Integration: `govee_light_local` (try first) or HACS Govee LAN (fallback)
> Prerequisite: Enable "LAN Control" toggle in Govee app for each device
> Note: Not all Govee models support local API — check supported list

| Device | Entity ID | IP Reservation | Room | Local? | Status |
|--------|-----------|---------------|------|--------|--------|
| Govee LED Strip | light.govee_living_room_strip | 192.168.1.120 | Living Room | ⚠️ (check model) | 🔧 |
| Govee LED Strip | light.govee_bedroom_strip | 192.168.1.121 | Bedroom | ⚠️ (check model) | 🔧 |

---

## Thermostat

> Integration: **Alexa Media Player** (HACS) by alandtse
> Install: HACS → Integrations → search "Alexa Media Player"
> GitHub: https://github.com/alandtse/alexa_media_player
> After setup, the Amazon Smart Thermostat is exposed as `climate.amazon_thermostat`
> Note: Requires Amazon account auth through the integration config flow (cloud-assisted, not fully local)

| Device | Entity ID | Status | Notes |
|--------|-----------|--------|-------|
| Amazon Smart Thermostat | climate.amazon_thermostat | ⚠️ HACS (cloud-assisted) | Integrated via Alexa Media Player HACS integration. Manual setup required — see integration notes above. |

---

## ESPHome Sensors (Arduino / ESP boards)

> Integration: ESPHome add-on → auto-discovers in HA
> Local API: Yes (native ESPHome API with encryption)

| Device | Entity IDs | IP Reservation | Location | Status | Config |
|--------|-----------|---------------|----------|--------|--------|
| ESP8266 + HC-SR501 PIR | binary_sensor.hallway_motion | 192.168.1.101 | Hallway | 🔧 | esphome/hallway_motion.yaml |
| ESP8266 + DHT22 | sensor.bedroom_temperature, sensor.bedroom_humidity | 192.168.1.102 | Bedroom | 🔧 | esphome/bedroom_temp.yaml |

---

## Voice Assistants (v2 — Not Yet Built)

| Device | Status | Notes |
|--------|--------|-------|
| Echo Dot (×3) | ❌ Cannot repurpose (locked Fire OS) | Sell or recycle |
| Pi Zero 2W + ReSpeaker (×3) | 🛒 Need to buy | Wyoming satellite. ~$32/unit. v2 only. |

---

## DHCP Reservation Summary

Configure all of these on your router before starting HA setup.
IoT devices on dynamic IPs will cause entity drift in HA.

```
192.168.1.50    Raspberry Pi 3B+ (HAOS)
192.168.1.101   ESPHome Hallway Motion
192.168.1.102   ESPHome Bedroom Temp
192.168.1.110   Kasa Living Room Bulb
192.168.1.111   Kasa Bedroom Bulb
192.168.1.112   Kasa Kitchen Switch
192.168.1.113   Kasa Hallway Switch
192.168.1.114   Kasa Office Switch
192.168.1.115   Kasa EP25 TV Plug
192.168.1.116   Kasa EP25 Kitchen Plug
192.168.1.117   Kasa EP25 Office Plug
192.168.1.118   Kasa EP25 Bedroom Plug
192.168.1.120   Govee Living Room Strip
192.168.1.121   Govee Bedroom Strip
192.168.1.200   iPad 10 Dashboard
```

---

## Replace Candidates Tracker

| Device | Why | Priority | Replacement |
|--------|-----|----------|-------------|
| Alexa smart plugs | Cloud-locked | 🔴 v1 blocker | Kasa EP25 |
| Amazon Smart Thermostat | Cloud-assisted via HACS Alexa Media Player | 🟡 optional | Replace with Ecobee Lite or Honeywell Z-Wave for 100% local |
| Echo Dots (×3) | Cannot run Wyoming | 🟢 v2 | Pi Zero 2W + ReSpeaker |
| Any Govee that fails local API | Cloud-only model | 🟡 as encountered | WLED strip or Kasa bulb |
