# Jumper T15 / EdgeTX 2.12.6 compatibility fix

## Symptom

On a Jumper T15 running EdgeTX 2.12.6, the DroneHub widgets reported:

```
ERROR in create(): /SCRIPTS/DHTLM/main.lua:56: attempt to index a nil value (upvalue '_ENV')
```

The error occurred for all four widgets placed on the T15 (DH Main, DH Horizon,
DH GPS, DH Battery), so the widgets never reached their draw code.

## Cause

The EdgeTX shim in `edgetx/SCRIPTS/DHTLM/edgetx.lua` passed a table as the third
argument to `loadScript()`:

```lua
local chunk = loadScript(ROOT .. "main.lua", "bt", env)
```

EdgeTX 2.12's `luaLoadScript` records the stack index of that argument, clears
the Lua stack, and then reads the saved index again. The argument is gone by
then, so the loaded chunk gets `nil` for `_ENV`. The first global lookup in
`scripts/dhtlm/main.lua` (line 56, `DH_PLATFORM`) raises the error above.

The bug is in EdgeTX's `luaLoadScript` implementation, not in the DroneHub
telemetry/paint code. This is also why the same widget package can load in a
desktop simulator but fail on the radio.

## Change

The shim no longer passes `env` to `loadScript`. It puts the environment in a
global, `DH_ENV`, only while `main.lua` loads, and `main.lua` starts with
`local _ENV = DH_ENV or _ENV`. The first version of this fix copied the shim
names into `_G`; that replaced the global `lcd` and `model` for every other
widget on the radio, so 0.6.2 uses `DH_ENV`. The load also reports
`loadScript`'s error text if loading fails.

Changed files:

- `edgetx/SCRIPTS/DHTLM/edgetx.lua` — EdgeTX shim compatibility fixes
- `scripts/dhtlm/main.lua` — string methods, attitude signs and capacity guard
- `dhtlm-edgetx.zip` — rebuilt with both fixed Lua files

After copying updated `.lua` files to the radio, delete the cached `.luac` files
in `SCRIPTS/DHTLM` and the installed `WIDGETS/DH*` folders so EdgeTX recompiles
from the fixed source.

## Second failure after the environment fix

After the environment fix, the four widgets drew their first frame and then
disappeared one by one with:

```
ERROR in refresh(): ?:0: attempt to index a string value
```

Two more calls used Lua's colon shortcut for string methods:

- `scripts/dhtlm/main.lua`: `fm:find(...)` in `armedFromFM()` and
  `S.fm:gsub(...)` in the timer paint code
- `edgetx/SCRIPTS/DHTLM/edgetx.lua`: `name:match(...)` in `resolve()`

EdgeTX removes the Lua string metatable, so `("text"):find(...)` raises
"attempt to index a string value" on the radio even though it works in a
desktop Lua interpreter. These calls were changed to `string.find`,
`string.gsub`, and `string.match` respectively. The smoke test now also removes
the string metatable and feeds a simulated `FM = "ANGLE*"` telemetry string;
all four widget `create()` and `refresh()` calls pass.

## Third issue: horizon pitch and roll were reversed in practice

On the radio the widgets loaded, but with the aircraft nose-up the DH Horizon
showed mostly brown (ground) instead of moving the horizon down and revealing
more blue (sky). This was a flight-controller sign convention mismatch, not an
EdgeTX rendering bug:

- Betaflight stores `attitude.values.pitch` as positive = nose DOWN
  (`src/main/flight/imu.c`: "Positive angle - nose down, negative angle - nose up").
- Betaflight's CRSF attitude frame sends that raw value (`src/main/telemetry/crsf.c`).
- DroneHub's horizon paint code expects positive = nose UP, so on EdgeTX its
  displayed pitch was negated.

After fixing pitch, banking the aircraft on the T15 looked reversed too. That is
not confirmed: Betaflight sends roll with right wing down positive, which the
paint code expects, so 0.6.2 ships `ATT_PITCH_SIGN = -1` and `ATT_ROLL_SIGN = 1`
on EdgeTX. The two constants are independent; set `ATT_ROLL_SIGN = -1` if the
bank is reversed on your radio.

## Fourth issue: absurd `16777213 mAh` reading

The value was not invented by the widget: it came from the telemetry `Capa`
sensor. Betaflight's `getMAhDrawn()` returns a signed 32-bit count and
`crsfFrameBatterySensor()` casts it to uint32 and sends its low 24 bits. When
the current meter reports a small negative amperage at idle, the accumulator
can drift negative: -3 mAh becomes 0xFFFFFD, which EdgeTX presents as
`16777213` mAh. In the next capture it was -6 -> 0xFFFFFA -> `16777210`.

`scripts/dhtlm/main.lua` now passes the raw value through `validCapacity()`:
values >= 0x800000 are decoded as 24-bit two's complement, and negative
capacity is rejected (shown as `-- mAh`). This only stops the widget from
presenting the wrapped garbage as a real reading; for a trustworthy mAh value,
the flight-controller current meter must be present, correctly configured and
read about 0 A while stationary.

## Validation

Both the patched shim and `main.lua` compile with a Lua runtime. A mocked EdgeTX
environment loaded the patched shim and successfully called `create()` and
`refresh()` for DH Main, DH Horizon, DH GPS, and DH Battery. It also reproduced
EdgeTX's missing string metatable, a numeric `Ptch`/`Roll`, a real `FM` string,
and the wrapped `Capa = 16777213` value.

Hardware check: on a Jumper T15 (original F4 model) running EdgeTX 2.12.6 with
Betaflight + ExpressLRS, all four widgets loaded; pitch and roll moved in the
correct sense after the sign fixes, and the invalid negative capacity was no
longer shown as a huge mAh number.
