# dms-lenovo-battery

A plugin for [Dank Material Shell (DMS)](https://github.com/dankinsoid/DankMaterialShell) that replaces the default battery widget with an enhanced version featuring Lenovo Conservation Mode support.

![Widget Preview](https://img.shields.io/badge/DMS-Plugin-blue) ![Version](https://img.shields.io/badge/version-1.0.0-green)

---

## Features

- 🔋 **Custom battery pill** — Shows percentage and a dynamic state icon directly inside the battery bar.
- ⚡ **Charging icon** — Shows a bolt icon when plugged in without Conservation Mode.
- 🛡️ **Shield icon** — Shows a shield icon when Conservation Mode is active.
- 🟡 **Yellow warning** — Battery bar turns yellow at ≤ 20%.
- 🔴 **Red alert** — Battery bar turns red at ≤ 10%.
- 🟢 **Green when plugged in** — Bar turns green whenever the charger is connected.
- 📊 **Live stats** — Health, capacity, and live wattage (+/- W) in the popout menu.
- 🔌 **Conservation Mode toggle** — Enable/disable Lenovo's battery conservation mode (charge limit ~80%) directly from the bar widget popout, without needing to restart anything.
- ⚡ **No password required** — With the included udev rule, the toggle works instantly with no `sudo` prompt.

---

## Requirements

- [Dank Material Shell](https://github.com/dankinsoid/DankMaterialShell) installed and running.
- A **Lenovo laptop** with the ACPI node at `/sys/bus/platform/devices/VPC2004:00/conservation_mode`.  
  *(The widget gracefully hides the Conservation Mode section on unsupported hardware.)*

---

## Installation

### 1. Copy the plugin

Copy the plugin folder to your DMS plugins directory:

```bash
cp -r dms-lenovo-battery ~/.config/DankMaterialShell/plugins/
```

### 2. (Optional but recommended) Enable passwordless toggle

To be able to toggle Conservation Mode without being asked for your password every time, run the included setup script **once**:

```bash
sudo bash dms-lenovo-battery/install_udev.sh
```

This creates a udev rule at `/etc/udev/rules.d/99-lenovo-conservation.rules` that grants write access to the Conservation Mode ACPI node at startup.

### 3. Reload DMS

Restart or reload Dank Material Shell. The plugin will appear in your bar automatically.

---

## File Structure

```
dms-lenovo-battery/
├── plugin.json         # Plugin metadata (id, name, version, etc.)
├── Widget.qml          # Full widget UI and logic (QML)
└── install_udev.sh     # One-time udev rule installer for passwordless toggle
```

---

## Battery Pill States

| State | Icon | Color |
|---|---|---|
| Discharging (normal) | *(none)* | Theme primary |
| Discharging ≤ 20% | *(none)* | 🟡 Yellow |
| Discharging ≤ 10% | *(none)* | 🔴 Red |
| Plugged in (charging) | ⚡ Bolt | 🟢 Green |
| Plugged in + Conservation Mode | 🛡️ Shield | 🟢 Green |

---

## License

MIT — feel free to use, modify, and share.
