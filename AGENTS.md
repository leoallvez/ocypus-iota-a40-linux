# Ocypus Iota A40 Linux Display Setup — Agent & Human Guide

This directory contains everything required to make the **Ocypus Iota A40** CPU air cooler's **Dot Matrix Temperature Display** work reliably and automatically on Linux (with zero external Python or compiler dependencies).

---

## 1. Hardware & Environment Summary

| Component | Details |
| :--- | :--- |
| **Cooler Model** | Ocypus Iota A40 Black (`Iota-A40-BK1NNWD00X-GL`, Dot Matrix Temperature Display, TDP 220W) |
| **Cooling Fan** | Standard 4-pin PWM (`CPU_FAN` header) — controlled by motherboard BIOS, no Linux driver needed |
| **Display Connection** | Internal USB 2.0 9-pin motherboard header |
| **USB Identity (`lsusb`)** | `ID 1a2c:434d China Resource Semico Co., Ltd USB Gaming Keyboard` (`SEMICO` / `USB Gaming Keyboard`) |
| **Verified Host OS** | Ubuntu 26.04 LTS (`x86_64`, Linux kernel 7.0) |
| **Verified CPU / Sensor** | AMD Ryzen 5 5600G — Linux kernel `k10temp` driver (`/sys/class/hwmon/hwmon*/temp1_input`, label `Tctl`) |
| **Runtime Requirement** | Python 3.9+ standard library only (no `pip`, no `hidapi`, no `psutil`, no `go`) |

### Why this is needed
Ocypus only distributes its official control application (*Ocypus Digital*) for Windows. On Linux, the cooler's screen stays dark unless a userspace daemon periodically reads the CPU temperature and writes USB HID packets to the cooler's display controller.

---

## 2. Repository Structure

```text
ocypus-iota-a40-linux/
├── AGENTS.md                        # This guide (hardware facts, protocol, install & troubleshooting)
├── install.sh                       # One-command idempotent installer (driver + systemd + udev)
├── uninstall.sh                     # Clean uninstaller
├── scripts/
│   └── ocypus-display               # Zero-dependency Python 3 daemon & CLI tool
├── systemd/
│   └── ocypus-display.service       # systemd --user service unit (auto-starts on login)
└── udev/
    └── 99-ocypus.rules              # udev rule granting non-root read/write access to hidraw
```

### Installed Locations on the Host

| Repo File | Installed System Path | Owner / Purpose |
| :--- | :--- | :--- |
| `scripts/ocypus-display` | `~/.local/bin/ocypus-display` | User executable daemon & CLI |
| `systemd/ocypus-display.service` | `~/.config/systemd/user/ocypus-display.service` | User-level auto-start daemon (no root daemon required) |
| `udev/99-ocypus.rules` | `/etc/udev/rules.d/99-ocypus.rules` | Root-owned udev rule granting hidraw access to active desktop user (`uaccess`) and `plugdev` group |

---

## 3. USB HID Protocol Reference (Verified on This Hardware)

> **Important note for AI agents:** Do not blindly copy the `main` branch of `moyunkz/ocypus-a40-digital-linux`, which sends a 65-byte `send_feature_report()` without header bytes — that does not work on this device. The working protocol below was verified directly against the device's USB HID report descriptor and matches `Dilikel/ocyd` (Wireshark-captured) and PRs #1/#3 of `moyunkz/ocypus-a40-digital-linux`.

### Device & Interface Selection
The cooler exposes **two** USB HID interfaces under `VID=0x1a2c`, `PID=0x434d`:
- **Interface 0 (`1.0`)**: Boot keyboard interface (does **not** control the display).
- **Interface 1 (`1.1`)**: Vendor-defined HID interface (`Usage Page 0xFF01`) declaring **Report ID `0x07`** with a 63-byte payload (64 bytes total including Report ID) for both Feature (`0xb1 0x02`) and Output (`0x91 0x02`) reports.

Because Linux assigns `/dev/hidrawN` numbers dynamically at boot (observed as `/dev/hidraw6` and `/dev/hidraw11` on different boots), **never hardcode a `hidraw` device number**. Always discover it by:
1. Scanning `/sys/class/hidraw/hidraw*/device/uevent` for `HID_ID=0003:00001A2C:0000434D`.
2. Reading `/sys/class/hidraw/hidraw*/device/report_descriptor` and selecting the interface whose raw descriptor contains `0x85 0x07` (`Report ID (7)`).

### 64-Byte Output Report Format
Write exactly **64 bytes** via standard `os.write()` to the matching `/dev/hidrawX` node:

| Byte Offset | Value | Meaning |
| :--- | :--- | :--- |
| `0` | `0x07` | HID Report ID |
| `1` | `0xFF` | Fixed display header byte 1 |
| `2` | `0xFF` | Fixed display header byte 2 |
| `3` | `0..9` | Hundreds digit (`temp // 100`, `0` for Celsius `< 100`) |
| `4` | `0..9` | Tens digit (`(temp % 100) // 10`) |
| `5` | `0..9` | Ones digit (`temp % 10`) |
| `6..63` | `0x00` | Zero padding |

To blank/reset the display on shutdown, send `[0x07] + [0x00] * 63`.

---

## 4. Installation (Reproducing on a Fresh Machine or OS Reinstall)

### Prerequisites Check
Verify the cooler's USB cable is connected and detected by the kernel:
```bash
lsusb -d 1a2c:434d
```
Expected output:
```text
Bus 001 Device XXX: ID 1a2c:434d China Resource Semico Co., Ltd USB Gaming Keyboard
```

### Option A — Automated Install (Recommended)
Run as your normal user (it will prompt for `sudo` only to install `/etc/udev/rules.d/99-ocypus.rules`):
```bash
cd /home/leoallvez/Source/ocypus-iota-a40-linux
./install.sh
```

### Option B — Manual Step-by-Step Install (Agent-Friendly)
If an agent cannot enter a `sudo` password interactively, complete steps 1–2 directly and ask the human to run step 3 in a terminal:

1. **Install the driver script:**
   ```bash
   mkdir -p ~/.local/bin
   install -m 0755 scripts/ocypus-display ~/.local/bin/ocypus-display
   ```

2. **Install and enable the systemd user service:**
   ```bash
   mkdir -p ~/.config/systemd/user
   install -m 0644 systemd/ocypus-display.service ~/.config/systemd/user/ocypus-display.service
   systemctl --user daemon-reload
   systemctl --user enable ocypus-display.service
   ```

3. **Install the udev rule and start the service (requires `sudo`):**
   ```bash
   sudo install -m 0644 udev/99-ocypus.rules /etc/udev/rules.d/99-ocypus.rules
   sudo udevadm control --reload-rules
   sudo udevadm trigger --subsystem-match=hidraw
   systemctl --user restart ocypus-display.service
   ```

### Optional: Start at Boot Before Login (Login Screen)
By default, `systemd --user` services start as soon as the user logs in. To have the cooler display light up even **before** typing the login password (at GDM/SDDM), enable lingering once (requires the user to belong to the `plugdev` group, which `99-ocypus.rules` grants `0660` access to):
```bash
loginctl enable-linger "$USER"
```

---

## 5. Verification Checklist

Run these commands after installation or after a reboot to confirm everything is healthy:

```bash
# 1. Confirm USB device, Report ID 0x07 interface, rw permissions, and CPU sensor
~/.local/bin/ocypus-display status

# 2. Confirm systemd user service is enabled and actively running
systemctl --user is-enabled ocypus-display.service
systemctl --user status ocypus-display.service --no-pager -l

# 3. Inspect recent daemon logs
journalctl --user -u ocypus-display.service -n 20 --no-pager
```

Healthy output from `ocypus-display status` looks like:
```text
Ocypus HID devices found:
  - /dev/hidraw11 (Report ID 0x07 confirmed, rw OK)
  - /dev/hidraw8 (no Report ID 0x07, rw OK)
CPU temperature sensor: k10temp:Tctl (/sys/class/hwmon/hwmon2/temp1_input) -> 42.0°C
```

Healthy service logs show:
```text
[INFO] Using CPU sensor k10temp:Tctl (/sys/class/hwmon/hwmon2/temp1_input), unit=°C, rate=1.00s
[INFO] Connected to Ocypus display at /dev/hidraw11
```

---

## 6. CLI Usage & Customization

`~/.local/bin/ocypus-display` supports four subcommands:

| Command | Description |
| :--- | :--- |
| `ocypus-display status` | Check detected `hidraw` devices, permissions, and selected CPU sensor |
| `ocypus-display run [-u c\|f] [-r SEC] [-s SENSOR]` | Continuously stream temperature to the display (default: Celsius, 1.0s interval) |
| `ocypus-display once [--value N]` | Send a single reading (or a manual test number like `--value 88`) |
| `ocypus-display off` | Send a blank packet to turn off the display |

### Changing Defaults (e.g., Fahrenheit, Refresh Rate, or Sensor)
Edit `ExecStart` in `~/.config/systemd/user/ocypus-display.service` (and `systemd/ocypus-display.service` in this repo to keep them in sync):
```ini
ExecStart=%h/.local/bin/ocypus-display run -u c -r 1.0
```
For example, for Intel CPUs (`coretemp`) or 2-second polling:
```ini
ExecStart=%h/.local/bin/ocypus-display run -u c -r 2.0 -s coretemp
```
Then reload and restart:
```bash
systemctl --user daemon-reload && systemctl --user restart ocypus-display.service
```

Note: Sensor auto-detection already prioritizes `k10temp` (AMD), `zenpower` (AMD), `coretemp` (Intel), and `acpitz` (ACPI fallback), preferring `Tdie` / `Tctl` / `Package id 0`.

---

## 7. Troubleshooting

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| `Permission denied opening /dev/hidrawN` | `/etc/udev/rules.d/99-ocypus.rules` is missing or not triggered | Run step 3 of Section 4 (`sudo install ... && sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=hidraw`) and verify your user is in `plugdev` (`id`) |
| `No Ocypus HID device found (VID 1A2C, PID 434D)` | Internal USB 2.0 header unplugged or different hardware revision VID:PID | Check `lsusb` for Semico / unknown HID devices and check physical 9-pin USB cable on motherboard |
| `No CPU temperature sensor found in /sys/class/hwmon` | Different hwmon kernel module name | List available hwmon drivers via `for d in /sys/class/hwmon/hwmon*; do echo "$d: $(cat $d/name)"; done` and pass `-s <name>` |
| Display stops updating after suspend/resume | USB device re-enumerated under a new `/dev/hidrawN` | The daemon automatically closes, waits 2s, and re-discovers `/dev/hidraw*`. Check `journalctl --user -u ocypus-display.service` if it did not recover |
| Display stays blank even with `rw OK` and no errors | Different cooler firmware revision | Test sending a fixed value (`~/.local/bin/ocypus-display once --value 55`). Inspect `/sys/class/hidraw/hidrawN/device/report_descriptor` (`xxd`) to verify Report ID and length |

---

## 8. Uninstallation

To cleanly remove the driver, systemd user service, and udev rule:
```bash
cd /home/leoallvez/Source/ocypus-iota-a40-linux
./uninstall.sh
```
