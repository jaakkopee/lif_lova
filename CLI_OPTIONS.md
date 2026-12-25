# CLI Options

## Overview

lif_lova supports command-line options for configuration and diagnostics before launching the GUI.

## Available Options

### `--list-devices`

Lists all available MIDI input and output devices on the system.

**Usage:**
```bash
./lif_lova --list-devices
```

**Output example:**
```
MIDI Input Devices:
  0: UMP-verkko Network MIDI 2.0 -istunto 1
  1: UMP-verkko Network MIDI 2.0 -istunto 2
  2: IAC Driver Bus 1
  3: MPD218 Port A

MIDI Output Devices:
  0: UMP-verkko Network MIDI 2.0 -istunto 1
  1: UMP-verkko Network MIDI 2.0 -istunto 2
  2: IAC Driver Bus 1
  3: MPD218 Port A
```

**Purpose:** Useful for debugging MIDI connectivity issues or determining which device index to use in configuration files.

---

## Running Without Options

```bash
./lif_lova
```

Launches the application normally with the GUI and all performance controls.
