# Changelog

All notable changes to DroneHub RC Widgets are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.6.2] - 2026-12-31

### Fixed
- EdgeTX colour widgets load on EdgeTX 2.12: its `loadScript()` drops the environment argument, so every widget stopped in `create()` with a nil `_ENV` error. Found and fixed by [RonaldinhoL](https://github.com/RonaldinhoL) on a Jumper T15 (#3).
- EdgeTX, colour and 128×64: no more "attempt to index a string value" once the flight mode arrives. EdgeTX has no string methods, so the code calls the `string` library.
- DH Horizon on EdgeTX, colour and 128×64: pitch moves the right way with Betaflight and INAV.
- A negative mAh count from Betaflight is shown as `--` instead of 16777213 mAh.

### Added
- `ATT_PITCH_SIGN` and `ATT_ROLL_SIGN` settings for the horizon direction, for other flight controllers.

## [0.6.1] - 2026-12-26

### Fixed
- DH Horizon on EdgeTX: the horizon keeps the last attitude on link loss instead of jumping to level.
- DH GPS and DH Finder: the distance is no longer hidden under the coordinates in small zones (TX16S MK1 / MK2).
- 128×64: the LINK LOST text fits its box.

### Changed
- TX16S and 128×64 versions are marked as beta until a test on a real radio is confirmed.
- `dhtlm-bw.zip` includes the license.

## [0.6.0] - 2026-12-15

### Added
- Telemetry script with six pages for 128×64 EdgeTX radios (RadioMaster Pocket, Zorro, Boxer, TX12).
- Low voltage, low LQ and LINK LOST blink on 128×64 screens.

### Changed
- The project is now called DroneHub RC Widgets.

## [0.5.0] - 2026-12-15

### Added
- RadioMaster TX16S: MK1 / MK2 (480×272, EdgeTX 2.9+) and MK3 (800×480, EdgeTX 3.0+).
- Compact layouts for small zones.

### Changed
- DH Sticks always shows channels 5 to 8.

## [0.4.1] - 2026-12-15

### Added
- First public version: 11 widgets for FrSky X20 / X20S (ETHOS).
