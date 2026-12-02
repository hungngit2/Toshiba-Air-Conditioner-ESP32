# Toshiba AC controller (ESPHome)

ESPHome firmware that connects a Toshiba air conditioner to Home Assistant, using the
community component [pedobry/esphome_toshiba_suzumi](https://github.com/pedobry/esphome_toshiba_suzumi).

## Tested unit

| | |
|---|---|
| Indoor unit | **RAS-H10D1KCVE2** (board data no. `NO.020402`, shown as "serial" in Home Assistant but the same on every unit of this model) |
| Also works on | **RAS-13NKVRG**, the newer design of the same unit (same behaviour and the same config) |
| Indoor board | WP-050-01 |
| Connector | CN22, 4 pin |
| Protocol profile | 2 (the unit pushes its own diagnostics) |
| Type | Cooling only (no Heat mode) |

Remote buttons: Mode (Auto, Cool, Dry, Fan), Power, Temp up/down, Fix, Swing, Fan, Off timer, Hi POWER, ECO.

## What works (verified on this unit)

- Power, mode (Off, Auto, Cool, Dry, Fan only), target temperature, fan speed
- Swing on/off (vertical)
- ECO and Hi POWER presets, plus an `Active Preset` text sensor for history
- Changes made on the physical remote show up in Home Assistant, and the reverse
- Outdoor temperature, error code, off-timer state (read only)

Not supported by this unit: **Fix** (fixed louver positions) is ignored when sent from the ESP. Use the remote.
Energy, power, compressor load and fan RPM are not offered, because this unit never reports them.

## Files

| File | Purpose |
|---|---|
| `common.yaml` | Everything shared by all boards |
| `toshiba-ac-s3.yaml` | ESP32-S3 Super Mini (flashed and tested) |
| `toshiba-ac-nodemcu.yaml` | LoLin NodeMCU V3, ESP8266 (flashed, talking to a second AC) |
| `secrets.yaml` | Your secrets, **not committed** |

Pins, device names and the setup Wi-Fi name are substitutions at the top of `common.yaml` and each board file.

| Board | ESP TX | ESP RX |
|---|---|---|
| ESP32-S3 Super Mini | GPIO12 | GPIO13 |
| NodeMCU V3 | GPIO12 | GPIO13 |

## Wiring

The AC logic is 5 V and the ESP is 3.3 V, so use a bidirectional level shifter.
Wire with the AC unplugged from mains. CN22 on this board has 4 pins:

| CN22 pin | Role | Connect to |
|---|---|---|
| 1 | AC RX | ESP TX, through the shifter |
| 2 | GND | Shifter GND and ESP GND |
| 3 | +5 V | Shifter HV and ESP 5V pin |
| 4 | AC TX | ESP RX, through the shifter |

The shifter's LV pin goes to the ESP 3V3 pin. Do not feed 5 V into any GPIO.
Confirm the pin positions with a multimeter before connecting, because boards vary.
Do not connect USB while the ESP is powered from the AC.

## Secrets

Create `secrets.yaml`:

```yaml
api_encryption_key: "<base64, 32 bytes>"   # openssl rand -base64 32
ota_password: "<password>"
fallback_ap_password: "<8+ characters>"    # password of the setup Wi-Fi network
```

## Build and flash

```bash
python3 -m venv .venv && .venv/bin/pip install esphome   # needs ESPHome 2026.11 or newer
.venv/bin/esphome run toshiba-ac-s3.yaml --device /dev/cu.usbmodem*
```

First flash over USB-C. If no port appears, hold **BOOT**, plug in, then release BOOT.
After that, updates work over Wi-Fi: `esphome run toshiba-ac-s3.yaml --device <ip>`.

## Wi-Fi setup

With no saved Wi-Fi, the device starts an access point called **Toshiba AC Setup**.
Join it, open `192.168.4.1` if the page doesn't appear, pick your network and enter its password.
The credentials are stored in flash. The access point returns if the network can't be reached.

## Home Assistant

The device is discovered as **Toshiba Air Conditioner** (hostname `toshiba-air-conditioner`).
Add it and enter `api_encryption_key` when asked. The ESP restarts once after first detecting the unit.

## GitHub Actions

`.github/workflows/build.yml` builds all three boards and uploads the firmware as artifacts.
Run it from the Actions tab (**Run workflow**), or push a `v*` tag to also attach the files to a release.
Add repository secrets `API_ENCRYPTION_KEY`, `OTA_PASSWORD` and `FALLBACK_AP_PASSWORD`,
using the same values as `secrets.yaml`, or Home Assistant will reject the build.
Use `firmware.factory.bin` for the first flash and `firmware.ota.bin` for Wi-Fi updates.

## Notes

- Build output is in `.esphome/build/<device_name>/build/`.
- The `Active Preset` sensor maps ECO, Hi POWER and everything else (Standard) from the climate preset.
- Each state change is logged with the tag `ac_trace` (mode, preset, target and room temperature).
