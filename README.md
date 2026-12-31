<p align="center">
  <img src="docs/images/social-preview.jpg" alt="DroneHub RC Widgets on a FrSky X20" width="860">
</p>

<p align="center">
  <a href="https://github.com/demna63/dronehub-rc-widgets/releases/latest"><img src="https://img.shields.io/github/v/release/demna63/dronehub-rc-widgets?label=download&color=0F7F79" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
</p>

<p align="center"><b>English</b> · <a href="README.ka.md">ქართული</a></p>

# DroneHub RC Widgets

Telemetry screens for **FrSky ETHOS** and **RadioMaster EdgeTX** radios, for drones with ExpressLRS and Betaflight.
Free and open source, made by [DroneHub Georgia](https://dronehub.ge).

**[Download the latest version](https://github.com/demna63/dronehub-rc-widgets/releases/latest)** · [What changed](CHANGELOG.md) · [Report a problem](https://github.com/demna63/dronehub-rc-widgets/issues/new/choose)

## What it shows

**Flying**
- **DH Main**: flight mode, timer, cell and pack voltage, LQ, RSSI, home distance, altitude, speed, satellites.
- **DH Horizon**: artificial horizon with roll scale, pitch ladder, speed and altitude.
- **DH Heading**: compass tape with your course and the direction home.
- **DH Timer**: large timer that changes colour, flight mode, ARMED / SAFE.

**Battery and link**
- **DH Battery**: gauge with one segment per cell, voltage, used mAh.
- **DH Power**: current, watts, a 60 s graph of the cell voltage and its minimum.
- **DH Link**: LQ, both RSSI values, SNR, TX power, antenna and a 60 s LQ graph.

**Position**
- **DH GPS**: radar with the flown track. On link loss it keeps the last coordinates in red.
- **DH Finder**: arrow and distance to the last fix, time since the loss, signal trend.

**After the flight and on the bench**
- **DH Stats**: maximum distance, altitude, speed and current, minimum cell voltage and LQ. Resets when you arm.
- **DH Sticks**: both gimbals in mode 1 or 2, values in µs, channels 5 to 8.

Every widget fits itself to its zone, from full screen down to a 3×2 layout. 128×64 radios have no widgets, so they get one
script with six pages: MAIN, HORIZON, GPS, LINK, STATS, STICKS.

## Screenshots

| FrSky X20: link, power, stats, finder, heading, timer | FrSky X20: sticks |
|---|---|
| ![Six widgets on one screen](preview/screen_extra.png) | ![Sticks and AUX channels](preview/screen_sticks.png) |

| TX16S MK3: full-screen GPS | Link lost |
|---|---|
| ![GPS radar with the flown track](preview/tx16s_mk3_full_gps.png) | ![Four widgets after the link is lost](preview/screen_linklost.png) |

<details>
<summary>TX16S MK1 / MK2 and RadioMaster Pocket</summary>

| TX16S, 2×2 | TX16S, 3×2 |
|---|---|
| ![TX16S, four widgets](preview/tx16s_grid.png) | ![TX16S, six widgets](preview/tx16s_extra.png) |

![RadioMaster Pocket, all pages](preview/bw_all.png)

</details>

<sub>Rendered in a simulator from the same Lua code. Fonts on the radio differ slightly.</sub>

## Install

| Radio | File | Copy to the SD card |
|---|---|---|
| FrSky X20 / X20S, ETHOS | [`dhtlm.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm.zip) | The `dhtlm` folder into `scripts/` |
| RadioMaster TX16S MK1 / MK2 (EdgeTX 2.9+), MK3 (EdgeTX 3.0+) | [`dhtlm-edgetx.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm-edgetx.zip) | `SCRIPTS` and `WIDGETS` into the root |
| RadioMaster Pocket, Zorro, Boxer, TX12 (128×64) | [`dhtlm-bw.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm-bw.zip) | `SCRIPTS` into the root |

1. Connect the radio by USB (**Ethos Suite** mode on FrSky, **USB Storage** on RadioMaster), copy the files, eject, restart the radio.
2. Power the drone, then **Model → Telemetry → Discover new sensors**.
3. Add the screens:
   - **X20 / TX16S**: edit a screen, choose a layout, add the `DH …` widgets.
   - **128×64**: **Model → Display → Screen 1 → Script → dhub**. TELE opens it, the scroll wheel changes the page,
     a long ENTER on GPS or STATS resets home or the statistics.

## Settings

Settings are at the top of the Lua file. Edit it as text and restart the radio.

| Radio | File on the SD card |
|---|---|
| X20 / X20S | `scripts/dhtlm/main.lua` |
| TX16S | `SCRIPTS/DHTLM/main.lua` |
| 128×64 | `SCRIPTS/TELEMETRY/dhub.lua` (only the settings with *) |

| Setting | Default | Meaning |
|---|---|---|
| `CELLS` * | `0` | 0 detects the cell count, or set it, for example `6` |
| `CELL_WARN` * / `CELL_CRIT` | `3.50` / `3.30` | Warning limits, V per cell |
| `LQ_WARN` * / `LQ_CRIT` | `70` / `50` | Warning limits, LQ in % |
| `STICK_MODE` * | `2` | `2`: throttle on the left, `1`: on the right |
| `AUX_CHANNELS` | `{ 5, 6, 7, 8 }` | Channels in DH Sticks |
| `TIMER_WARN_S` / `TIMER_CRIT_S` | `180` / `240` | Colour limits of DH Timer, seconds |
| `ATT_IN_RADIANS` | `nil` | `true` or `false` if the horizon turns wrongly |
| `ATT_PITCH_SIGN` * / `ATT_ROLL_SIGN` * | `-1` / `1` on EdgeTX | Horizon direction. ArduPilot: set pitch to `1` |
| `SENSORS` | ELRS / CRSF names | Sensor names, if your radio uses others |

## If something does not work

- **Only `--` everywhere**: the drone must be powered and the sensors discovered.
- **`NO HOME`**: home is set at the first fix with at least 6 satellites.
- **Wrong cell count**: set `CELLS`. Detection expects a charged battery.
- **Reset home**: DH GPS → configure → Reset on ETHOS, restart the radio on TX16S.

## Status

The ETHOS version is tested on a FrSky X20 (0.6.1). The **TX16S** and **128×64** versions are **beta**: 0.6.2 fixes loading on
EdgeTX 2.12, found on a Jumper T15, but the final 0.6.2 files ran only in EdgeTX's own Lua interpreter, not on a radio. If you try one, [tell us how it went](https://github.com/demna63/dronehub-rc-widgets/issues/new/choose).

- The last coordinates are only in memory. **Do not switch the radio off while you look for a lost drone.**
- DH Finder measures from the home point, not from where you stand. Its arrow is north-up.
- The widgets only display telemetry. Keep the radio's own voice alarms for battery and LQ on.

## Build and contribute

The colour radios share one source, `scripts/dhtlm/main.lua`; `edgetx/SCRIPTS/DHTLM/edgetx.lua` translates the ETHOS API to
EdgeTX. The 128×64 script is `edgetx-bw/SCRIPTS/TELEMETRY/dhub.lua`.

```sh
pip install lupa cairocffi pillow
python3 tools/render_preview.py scripts/dhtlm/main.lua preview   # ETHOS, Lua 5.4
python3 tools/render_edgetx.py . preview                         # TX16S MK1/MK2, Lua 5.2
python3 tools/render_edgetx.py . preview mk3                     # TX16S MK3
python3 tools/render_bw.py . preview                             # 128x64
./tools/build_dist.sh                                            # the three ZIP files
```

The download links point to the latest release, so attach the three ZIP files to every new release under the same names.

## License

[MIT](LICENSE). This is an independent project, not affiliated with FrSky, RadioMaster, EdgeTX, ExpressLRS or Betaflight.
