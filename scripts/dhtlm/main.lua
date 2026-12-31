--[[
  DroneHub RC Widgets — telemetry for FrSky ETHOS (X20 / X20S, 800x480)          v0.6.1
  and EdgeTX (TX16S MK1/MK2 480x272, MK3 800x480) through edgetx/SCRIPTS/DHTLM/edgetx.lua
  Stack: ExpressLRS (CRSF) + Betaflight
  Lua 5.2 compatible (EdgeTX) and Lua 5.4 (ETHOS).

  Widgets (one script, eleven registrations):
    DH Main     flight mode, timer, cell/pack voltage, LQ/RSSI, home/alt/speed/sats
    DH Battery  battery gauge, cell + pack voltage, %, mAh
    DH GPS      radar with compass, track and course; last fix on link loss
    DH Horizon  attitude indicator with roll scale, pitch ladder, speed/alt boxes
    DH Link     LQ, RSSI 1/2, SNR, TX power, antenna, 60 s LQ history
    DH Power    current, watts, mAh, 60 s V/cell history, min V/cell under load
    DH Stats    per-flight max distance/alt/speed/current, min cell/LQ, flight time
    DH Finder   lost-drone finder: bearing arrow, distance, time lost, RSSI trend
    DH Heading  compass tape with course and home marker
    DH Timer    large timer with thresholds, flight mode and arm state
    DH Sticks   both gimbals (mode 1/2) with us values, AUX CH5-CH8 bars

  Install: SD:/scripts/dhtlm/main.lua, then Model > Telemetry > Discover new
  sensors, then add the widgets to a screen.
]]

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------

--- Sensor name candidates; first existing source wins.
local SENSORS = {
  volt = { "RxBt", "Rx Batt", "VFAS", "Voltage" },
  pct  = { "Bat%", "Fuel", "Battery %" },
  capa = { "Capa", "Capacity", "Consumption" },
  rqly = { "RQly", "LQ", "Rx Quality" },
  rssi = { "1RSS", "RSSI 1", "RSSI" },
  gps  = { "GPS" },
  sats = { "Sats", "GPS Sats", "Satellites" },
  gspd = { "GSpd", "GPS Speed" },
  alt  = { "Alt", "GPS Alt", "Altitude" },
  ptch = { "Ptch", "Pitch" },
  roll = { "Roll" },
  fm   = { "FM", "Flight Mode" },
  rssi2 = { "2RSS", "RSSI 2" },
  snr  = { "RSNR", "Rx SNR", "SNR" },
  tpwr = { "TPWR", "Tx Power" },
  ant  = { "ANT", "Antenna" },
  curr = { "Curr", "Current" },
  hdg  = { "Hdg", "GPS Heading", "Heading" },
}

local CELLS          = 0     -- 0 = auto-detect at link-up; set e.g. 6 to force 6S
local CELL_WARN      = 3.50  -- V/cell, amber
local CELL_CRIT      = 3.30  -- V/cell, red
local LQ_WARN        = 70    -- %, amber below
local LQ_CRIT        = 50    -- %, red below
local HOME_MIN_SATS  = 6     -- sats required before home is locked
local TRACK_MAX      = (DH_PLATFORM == "edgetx") and 120 or 300  -- track ring buffer
local TRACK_STEP_M   = 3     -- min movement before adding a point
local TRACK_RECENT   = 40    -- newest points drawn bright
local LINK_LOST_S    = 1.5   -- seconds without LQ before "LINK LOST"
local ATT_IN_RADIANS = nil   -- nil = from sensor unit; true/false to force
-- Betaflight reports CRSF pitch with positive = nose DOWN (attitude.values.pitch;
-- see src/main/flight/imu.c "Positive angle - nose down"). The horizon paint
-- code expects positive = nose UP, so negate pitch on EdgeTX/Betaflight.
-- On the Jumper T15 the raw CRSF roll sign also has the opposite sense from
-- what horizonPaint expects (confirmed on hardware: banking looked reversed),
-- so negate roll as well. Keep the signs separate so other FC sources can be
-- calibrated independently.
local ATT_PITCH_SIGN = (DH_PLATFORM == "edgetx") and -1 or 1
local ATT_ROLL_SIGN  = (DH_PLATFORM == "edgetx") and -1 or 1
local REFRESH_S      = 0.1   -- repaint period while visible
local HIST_N         = 120   -- history samples per graph
local HIST_DT        = 0.5   -- seconds per sample (120 x 0.5 s = 60 s window)
local TIMER_WARN_S   = 180   -- DH Timer turns amber at this elapsed time
local TIMER_CRIT_S   = 240   -- DH Timer turns red at this elapsed time
local STICK_MODE     = 2     -- 2: throttle left, 1: throttle right
local STICK_RANGE    = 1024  -- ETHOS analog/channel full-scale value
local STICK_REFRESH  = 0.04  -- DH Sticks repaint period (25 Hz)
local AUX_CHANNELS   = { 5, 6, 7, 8 }

---------------------------------------------------------------------------
-- Compatibility (ETHOS constants differ between versions)
---------------------------------------------------------------------------

local CENTER = TEXT_CENTERED or CENTERED or 0
local RIGHTA = TEXT_RIGHT or RIGHT or 0

local function font(name) return _G[name] or FONT_STD end

---------------------------------------------------------------------------
-- Palette (DroneHub Georgia brand: navy #06111F, teal #2EC4B6)
---------------------------------------------------------------------------

local RGB = lcd.RGB
local C = {
  bg      = RGB(6, 17, 31),
  card    = RGB(14, 29, 48),
  card2   = RGB(21, 40, 64),
  line    = RGB(34, 56, 84),
  text    = RGB(240, 244, 248),
  sub     = RGB(132, 152, 176),
  faint   = RGB(70, 92, 120),
  accent  = RGB(46, 196, 182),
  onAcc   = RGB(6, 17, 31),
  ok      = RGB(46, 196, 120),
  warn    = RGB(246, 186, 46),
  crit    = RGB(240, 72, 60),
  critBg  = RGB(70, 20, 22),
  trail   = RGB(30, 92, 100),
  sky     = RGB(28, 96, 170),
  ground  = RGB(104, 70, 40),
  marker  = RGB(250, 200, 40),
  shadow  = RGB(0, 0, 0),
}

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
--- Two-argument arctangent on Lua 5.2 (EdgeTX) and 5.4 (ETHOS).
local atan2 = math.atan2 or math.atan

local function clamp(v, lo, hi)
  if v < lo then return lo elseif v > hi then return hi end
  return v
end

--- Safe method call on an ETHOS object; nil on any failure.
local function call(o, method, ...)
  if not o or not o[method] then return nil end
  local ok, v = pcall(o[method], o, ...)
  if ok then return v end
  return nil
end

--- Rounded integer string; avoids string.format("%d") errors on floats.
local function int(v) return string.format("%.0f", v) end

---------------------------------------------------------------------------
-- Source discovery (cached, rescanned every 2 s for missing sources)
---------------------------------------------------------------------------

local src = {}
local lastScan = -100

local function findSource(list)
  for _, name in ipairs(list) do
    local s = system.getSource(name)
    if s then return s end
  end
  return nil
end

--- GPS is a composite source; latitude/longitude are requested via options.
local function gpsMember(option)
  if not option then return nil end
  for _, name in ipairs(SENSORS.gps) do
    local ok, s = pcall(system.getSource, { name = name, options = option })
    if ok and s then return s end
  end
  return nil
end

local function scanSources(now)
  if now - lastScan < 2 then return end
  lastScan = now
  for key, list in pairs(SENSORS) do
    if not src[key] then src[key] = findSource(list) end
  end
  src.lat = src.lat or gpsMember(OPTION_LATITUDE)
  src.lon = src.lon or gpsMember(OPTION_LONGITUDE)
end

local function value(key)
  local s = src[key]
  if not s then return nil end
  if call(s, "state") == false then return nil end
  return call(s, "value")
end

--- CRSF carries consumed capacity as uint24, but Betaflight casts its signed
--- int32 mAhDrawn value to uint32 and sends the low 24 bits. If the current
--- meter drifts negative at idle (negative amperage), -3 mAh becomes
--- 0xFFFFFD = 16777213 mAh. Decode the 24-bit two's complement and reject
--- negative capacity; callers already render nil as "--".
local function validCapacity(v)
  if type(v) ~= "number" then return nil end
  if v >= 0x800000 then v = v - 0x1000000 end
  if v < 0 then return nil end
  return v
end

---------------------------------------------------------------------------
-- Shared telemetry state (one update per tick for all widgets)
---------------------------------------------------------------------------

--- Fixed-size ring buffer for history graphs.
local function ring(n) return { n = n, head = 0, len = 0 } end
local function push(r, v)
  r.head = r.head % r.n + 1
  r[r.head] = v
  r.len = min(r.len + 1, r.n)
end
--- Sample by age: 1 = oldest, r.len = newest. May be false (no data).
local function at(r, i) return r[(r.head - r.len + i - 1) % r.n + 1] end

local S = {
  t = -1, link = false, lastLinkT = -100, histT = -100, armed = nil,
  rssi2 = nil, snr = nil, tpwr = nil, ant = nil, curr = nil, hdg = nil,
  hist = { lq = ring(HIST_N), cell = ring(HIST_N), curr = ring(HIST_N), rssi = ring(HIST_N) },
  st = {},
  volt = nil, cells = 0, cellV = nil, pct = nil, capa = nil,
  rqly = nil, rssi = nil, sats = nil, gspd = nil, alt = nil,
  pitch = nil, roll = nil, fm = nil,
  lat = nil, lon = nil, home = nil,
  dist = nil, brg = nil, course = nil, maxDist = 0,
  track = {}, trackHead = 0, trackLen = 0, lastFix = nil,
}

local EARTH_R = 6371000

--- Great-circle distance (m) and initial bearing (deg) from point 1 to 2.
local function distBearing(lat1, lon1, lat2, lon2)
  local p1, p2 = math.rad(lat1), math.rad(lat2)
  local dp, dl = p2 - p1, math.rad(lon2 - lon1)
  local a = math.sin(dp / 2) ^ 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ^ 2
  local d = 2 * EARTH_R * atan2(math.sqrt(a), math.sqrt(1 - a))
  local y = math.sin(dl) * math.cos(p2)
  local x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
  return d, (math.deg(atan2(y, x)) + 360) % 360
end

--- East/north offset (m) from home; equirectangular is exact enough at FPV ranges.
local function toENU(lat, lon)
  local h = S.home
  return math.rad(lon - h.lon) * math.cos(math.rad(h.lat)) * EARTH_R,
         math.rad(lat - h.lat) * EARTH_R
end

local LIPO = {
  { 3.30, 0 }, { 3.50, 5 }, { 3.65, 15 }, { 3.72, 25 }, { 3.77, 40 },
  { 3.82, 55 }, { 3.87, 65 }, { 3.95, 75 }, { 4.05, 85 }, { 4.12, 93 }, { 4.20, 100 },
}

--- Resting LiPo state of charge from per-cell voltage (piecewise linear).
local function lipoPct(v)
  if v <= LIPO[1][1] then return 0 end
  for i = 2, #LIPO do
    local a, b = LIPO[i - 1], LIPO[i]
    if v <= b[1] then return a[2] + (v - a[1]) / (b[1] - a[1]) * (b[2] - a[2]) end
  end
  return 100
end

local function attitudeDeg(key)
  local v = value(key)
  if v == nil then return nil end
  local rad = ATT_IN_RADIANS
  if rad == nil then rad = (UNIT_RADIAN ~= nil and call(src[key], "unit") == UNIT_RADIAN) end
  local deg = rad and math.deg(v) or v
  if key == "ptch" then return deg * ATT_PITCH_SIGN end
  if key == "roll" then return deg * ATT_ROLL_SIGN end
  return deg
end

local function resetHome()
  S.home, S.track, S.trackHead, S.trackLen = nil, {}, 0, 0
  S.maxDist, S.dist, S.brg, S.course = 0, nil, nil, nil
end

--- Track point by age: 1 = oldest kept, S.trackLen = newest.
local function trackAt(i)
  return S.track[(S.trackHead - S.trackLen + i - 1) % TRACK_MAX + 1]
end

local function addTrackPoint(e, n)
  local last = S.track[S.trackHead]
  if last then
    local de, dn = e - last[1], n - last[2]
    if de * de + dn * dn < TRACK_STEP_M * TRACK_STEP_M then return end
    S.course = (math.deg(atan2(de, dn)) + 360) % 360
  end
  S.trackHead = S.trackHead % TRACK_MAX + 1
  S.track[S.trackHead] = { e, n }
  S.trackLen = min(S.trackLen + 1, TRACK_MAX)
end

local function resetStats()
  S.st = { maxDist = 0, maxAlt = nil, maxSpd = nil, minCell = nil, minLQ = nil,
           maxCurr = nil, flight = 0 }
end
resetStats()

local function smin(a, b) if b == nil then return a end; return a == nil and b or min(a, b) end
local function smax(a, b) if b == nil then return a end; return a == nil and b or max(a, b) end

--- Betaflight appends "*" to the CRSF flight mode while disarmed; nil if unknown.
local function armedFromFM(fm)
  if not fm then return nil end
  -- EdgeTX removes the Lua string metatable, so use string.find() instead
  -- of the colon-call syntax (fm:find()).
  return not (string.find(fm, "%*$") or fm == "WAIT" or string.find(fm, "ERR"))
end

local function update(now)
  if now - S.t < 0.05 then return end
  local dt = S.t > 0 and (now - S.t) or 0
  S.t = now
  scanSources(now)

  S.rqly = value("rqly")
  if S.rqly and S.rqly > 0 then S.lastLinkT = now end
  local wasLink = S.link
  S.link = (now - S.lastLinkT) < LINK_LOST_S

  S.rssi, S.capa = value("rssi"), validCapacity(value("capa"))
  S.sats, S.gspd, S.alt = value("sats"), value("gspd"), value("alt")
  -- Hold the last attitude once LQ is gone: sources go nil on link loss, and
  -- DH Horizon promises "attitude frozen at last value".
  local pitch, roll = attitudeDeg("ptch"), attitudeDeg("roll")
  local live = S.rqly ~= nil and S.rqly > 0
  if live or pitch ~= nil then S.pitch = pitch end
  if live or roll ~= nil then S.roll = roll end
  S.fm = src.fm and (call(src.fm, "stringValue") or call(src.fm, "value")) or nil
  if type(S.fm) == "number" then S.fm = nil end
  if S.fm then S.fm = tostring(S.fm) end
  S.rssi2, S.snr, S.tpwr = value("rssi2"), value("snr"), value("tpwr")
  S.ant, S.curr, S.hdg = value("ant"), value("curr"), value("hdg")

  -- Battery: cell count locks at link-up so sag cannot change it mid-flight.
  S.volt = value("volt")
  if S.link and not wasLink then S.cells = 0 end
  if S.volt and S.volt > 1 then
    if CELLS > 0 then S.cells = CELLS
    elseif S.cells == 0 then S.cells = math.ceil(S.volt / 4.35) end
    S.cellV = S.volt / S.cells
  else
    S.cellV = nil
  end
  local p = value("pct")
  S.pct = (p and p > 0) and p or (S.cellV and lipoPct(S.cellV) or nil)

  local lat, lon = value("lat"), value("lon")
  if S.link and lat and lon and (lat ~= 0 or lon ~= 0) then
    S.lat, S.lon = lat, lon
    S.lastFix = { lat = lat, lon = lon, t = now }
    if not S.home and (S.sats == nil or S.sats >= HOME_MIN_SATS) then
      S.home = { lat = lat, lon = lon }
    end
    if S.home then
      S.dist, S.brg = distBearing(S.home.lat, S.home.lon, lat, lon)
      S.maxDist = max(S.maxDist, S.dist)
      addTrackPoint(toENU(lat, lon))
    end
  end

  -- Arm transitions reset per-flight stats (Betaflight FM "*" = disarmed).
  local armed = armedFromFM(S.fm)
  if armed and S.armed == false then resetStats() end
  S.armed = armed

  if S.link and armed ~= false then
    local st = S.st
    st.flight = st.flight + dt
    st.maxDist = max(st.maxDist, S.dist or 0)
    st.maxAlt, st.maxSpd = smax(st.maxAlt, S.alt), smax(st.maxSpd, S.gspd)
    st.maxCurr = smax(st.maxCurr, S.curr)
    if S.rqly and S.rqly > 0 then st.minLQ = smin(st.minLQ, S.rqly) end
    st.minCell = smin(st.minCell, S.cellV)
  end

  if now - S.histT >= HIST_DT then
    S.histT = now
    push(S.hist.lq, S.link and (S.rqly or 0) or 0)
    push(S.hist.cell, S.cellV or false)
    push(S.hist.curr, S.curr or false)
    push(S.hist.rssi, S.link and S.rssi or false)
  end
end

---------------------------------------------------------------------------
-- Drawing primitives
---------------------------------------------------------------------------

local function rect(x, y, w, h, col)
  lcd.color(col)
  lcd.drawFilledRectangle(floor(x), floor(y), floor(w + 0.5), floor(h + 0.5))
end

local function tri(x1, y1, x2, y2, x3, y3, col)
  lcd.color(col)
  lcd.drawFilledTriangle(floor(x1), floor(y1), floor(x2), floor(y2), floor(x3), floor(y3))
end

local function line(x1, y1, x2, y2, col)
  lcd.color(col)
  lcd.drawLine(floor(x1), floor(y1), floor(x2), floor(y2))
end

--- Line with thickness t, drawn as two triangles.
local function thick(x1, y1, x2, y2, t, col)
  local dx, dy = x2 - x1, y2 - y1
  local l = math.sqrt(dx * dx + dy * dy)
  if l < 0.5 then return end
  local nx, ny = -dy / l * t / 2, dx / l * t / 2
  tri(x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, col)
  tri(x1 + nx, y1 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, col)
end

local function circle(x, y, r, col, filled)
  lcd.color(col)
  if filled then lcd.drawFilledCircle(floor(x), floor(y), floor(r))
  else lcd.drawCircle(floor(x), floor(y), floor(r)) end
end

local function tsize(s, f)
  lcd.font(font(f))
  return lcd.getTextSize(s)
end

local FIT_ORDER = { "FONT_XXL", "FONT_XL", "FONT_L", "FONT_STD", "FONT_S", "FONT_XS" }

--- Largest font, no bigger than `f`, whose rendering of `s` fits `maxW`.
local function fitFont(s, maxW, f)
  local started = false
  for _, name in ipairs(FIT_ORDER) do
    if name == f then started = true end
    if started and tsize(s, name) <= maxW then return name end
  end
  return "FONT_XS"
end

--- Small zones (e.g. EdgeTX 2x2 on a TX16S) switch widgets to compact layouts.
local function isCompact(H) return H < 160 end

local function text(x, y, s, f, col, flags)
  lcd.font(font(f))
  lcd.color(col or C.text)
  lcd.drawText(floor(x), floor(y), s, flags or 0)
end

--- Small uppercase caption.
local function label(x, y, s, flags, col) text(x, y, s, "FONT_XS", col or C.sub, flags) end

--- Pill with text; anchor is left edge, or right edge with RIGHTA. Returns w, h.
local function pill(x, y, s, f, bg, fg, flags)
  local tw, th = tsize(s, f)
  local px, py = floor(th * 0.45), floor(th * 0.12)
  local w, h = tw + 2 * px, th + 2 * py
  if flags == RIGHTA then x = x - w end
  rect(x, y, w, h, bg)
  text(x + px, y + py, s, f, fg)
  return w, h
end

--- Segmented level bar.
local function segBar(x, y, w, h, frac, col, n)
  n = n or 10
  local gap = max(2, floor(w / 120))
  local sw = (w - gap * (n - 1)) / n
  local lit = floor(clamp(frac or 0, 0, 1) * n + 0.5)
  for i = 0, n - 1 do
    rect(x + i * (sw + gap), y, sw, h, i < lit and col or C.line)
  end
end

local function card(x, y, w, h, col) rect(x, y, w, h, col or C.card) end

local function cellColor(v)
  if not v then return C.faint end
  if v <= CELL_CRIT then return C.crit end
  if v <= CELL_WARN then return C.warn end
  return C.ok
end

local function lqColor(q)
  if not q then return C.faint end
  if q < LQ_CRIT then return C.crit end
  if q < LQ_WARN then return C.warn end
  return C.ok
end

local function fmtDist(m)
  if not m then return "--" end
  if m >= 1000 then return string.format("%.2f km", m / 1000) end
  return int(m) .. " m"
end

local function fmtTime(sec)
  if not sec then return "--:--" end
  local neg = sec < 0
  sec = abs(floor(sec))
  return string.format("%s%02d:%02d", neg and "-" or "", floor(sec / 60), sec % 60)
end

local DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function compass(deg) return DIRS[floor((deg + 22.5) % 360 / 45) + 1] end

local function timerValue()
  local ok, t = pcall(model.getTimer, 0)
  if ok and t then return call(t, "value") end
  return nil
end

--- Full-width red alert strip, vertically centred on cy.
local function lostStrip(W, cy, sub)
  local _, th = tsize("LINK LOST", "FONT_L")
  local h = th * (sub and 2.1 or 1.5)
  local y = cy - h / 2
  rect(0, y, W, h, C.crit)
  text(W / 2, y + th * 0.22, "LINK LOST", "FONT_L", C.text, CENTER)
  if sub then text(W / 2, y + th * 1.2, sub, "FONT_XS", C.text, CENTER) end
end

---------------------------------------------------------------------------
-- DH Main
---------------------------------------------------------------------------

local function mainCompact(W, H)
  local p = max(4, floor(W * 0.02))
  local _, xh = tsize("A", "FONT_XS")
  -- Header: mode pill + link dot, timer right
  local fm = S.fm and tostring(S.fm) or "NO MODE"
  local pw, ph = pill(p, p, fm, "FONT_XS", S.fm and C.accent or C.card2, S.fm and C.onAcc or C.sub)
  circle(p + pw + 8, p + ph / 2, 3, S.link and C.ok or C.crit, true)
  local ts = fmtTime(timerValue())
  text(W - p, p - 2, ts, fitFont(ts, W * 0.4, "FONT_L"), C.text, RIGHTA)

  -- Middle: cell voltage and LQ, each with a sub line
  local footH = xh * 2 + 6
  local my = p + ph + 4
  local mh = H - my - footH - p
  local half = (W - 3 * p) / 2
  local vs = S.cellV and string.format("%.2fV", S.cellV) or "-.--V"
  local qs = (S.link and S.rqly) and (int(S.rqly) .. "%") or "--%"
  local f1 = fitFont(vs, half, "FONT_XL")
  local _, vh = tsize(vs, f1)
  local vy = my + (mh - vh - xh) / 2
  text(p, vy, vs, f1, cellColor(S.cellV))
  label(p, vy + vh, (S.cells > 0 and (S.cells .. "S  ") or "") ..
    (S.volt and string.format("%.1fV", S.volt) or "--") .. (S.pct and ("  " .. int(S.pct) .. "%") or ""))
  local lx = 2 * p + half
  text(lx, vy, qs, fitFont(qs, half, "FONT_XL"), lqColor(S.link and S.rqly or nil))
  label(lx, vy + vh, "LQ  " .. (S.link and S.rssi and (int(S.rssi) .. " dBm") or "--"))

  -- Footer: four compact stats
  local fy = H - p - footH
  card(p, fy, W - 2 * p, footH)
  local stats = {
    { "HOME", fmtDist(S.dist) }, { "ALT", S.alt and (int(S.alt) .. "m") or "--" },
    { "SPD", S.gspd and int(S.gspd) or "--" }, { "SATS", S.sats and int(S.sats) or "--" },
  }
  local sw = (W - 2 * p) / 4
  for i, st in ipairs(stats) do
    local sx = p + sw * (i - 1) + sw / 2
    label(sx, fy + 2, st[1], CENTER)
    label(sx, fy + 2 + xh, st[2], CENTER, C.text)
  end
  if not S.link then lostStrip(W, my + mh / 2) end
end

local function mainPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  if isCompact(H) then return mainCompact(W, H) end
  local p = max(6, floor(W * 0.022))

  -- Header: flight mode pill, link dot, timer
  local _, timerH = tsize("00:00", "FONT_XL")
  local fm = S.fm and tostring(S.fm) or "NO MODE"
  local _, ph = tsize(fm, "FONT_STD")
  local pillY = p + (timerH - ph * 1.24) / 2
  local pw = pill(p, pillY, fm, "FONT_STD", S.fm and C.accent or C.card2, S.fm and C.onAcc or C.sub)
  local dotR = max(4, floor(ph * 0.22))
  circle(p + pw + dotR * 3, pillY + ph * 0.62, dotR, S.link and C.ok or C.crit, true)
  text(W - p, p, fmtTime(timerValue()), "FONT_XL", C.text, RIGHTA)

  -- Footer geometry
  local fh = floor(H * 0.24)
  local fy = H - p - fh
  local cy = p + timerH + floor(p * 0.8)
  local ch = fy - cy - p
  local cw = (W - 3 * p) / 2

  -- Battery card
  local bx = p
  card(bx, cy, cw, ch)
  local ip = floor(p * 0.9)
  label(bx + ip, cy + ip, S.cells > 0 and ("BATTERY  " .. S.cells .. "S") or "BATTERY")
  label(bx + cw - ip, cy + ip,
    (S.volt and string.format("%.1f V", S.volt) or "-- V") .. "   " ..
    (S.pct and (int(S.pct) .. "%") or "--%"), RIGHTA, C.text)
  local _, lh = tsize("A", "FONT_XS")
  local col = cellColor(S.cellV)
  local barH = max(6, floor(ch * 0.09))
  local barY = cy + ch - ip - barH
  local vs = S.cellV and string.format("%.2f", S.cellV) or "-.--"
  local vw, vh = tsize(vs, "FONT_XXL")
  local hdrB = cy + ip + lh
  local vy = hdrB + (barY - hdrB - vh) / 2
  text(bx + ip, vy, vs, "FONT_XXL", col)
  text(bx + ip + vw + 4, vy + vh * 0.48, "V/cell", "FONT_XS", C.sub)
  segBar(bx + ip, barY, cw - 2 * ip, barH, S.pct and S.pct / 100, col, 12)

  -- Link card
  local lx = 2 * p + cw
  card(lx, cy, cw, ch)
  label(lx + ip, cy + ip, "LINK")
  label(lx + cw - ip, cy + ip, S.rssi and (int(S.rssi) .. " dBm") or "-- dBm", RIGHTA, C.text)
  local q = S.link and S.rqly or nil
  local qs = q and int(q) or "--"
  local qw = tsize(qs, "FONT_XXL")
  text(lx + ip, vy, qs, "FONT_XXL", lqColor(q))
  text(lx + ip + qw + 4, vy + vh * 0.48, "% LQ", "FONT_XS", C.sub)
  segBar(lx + ip, barY, cw - 2 * ip, barH, q and q / 100, lqColor(q), 12)

  -- Footer: four stat cells
  card(p, fy, W - 2 * p, fh)
  local stats = {
    { "HOME", fmtDist(S.dist) },
    { "ALT", S.alt and (int(S.alt) .. " m") or "--" },
    { "SPEED", S.gspd and (int(S.gspd) .. " km/h") or "--" },
    { "SATS", S.sats and int(S.sats) or "--" },
  }
  local sw = (W - 2 * p) / #stats
  local _, sh = tsize("0", "FONT_L")
  local ty = fy + (fh - lh - sh - 2) / 2
  for i, st in ipairs(stats) do
    local sx = p + sw * (i - 1)
    if i > 1 then line(sx, fy + fh * 0.2, sx, fy + fh * 0.8, C.line) end
    label(sx + sw / 2, ty, st[1], CENTER)
    text(sx + sw / 2, ty + lh + 2, st[2], "FONT_L", C.text, CENTER)
  end

  if not S.link then lostStrip(W, cy + ch / 2) end
end

---------------------------------------------------------------------------
-- DH Battery
---------------------------------------------------------------------------

local function battPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.04))
  local col = cellColor(S.cellV)
  local _, lh = tsize("A", "FONT_XS")

  label(p, p, "BATTERY")
  label(W - p, p, S.cells > 0 and (S.cells .. "S LIPO") or "", RIGHTA)

  -- Battery icon: outline, terminal, segmented fill (one segment per cell)
  local top = p + lh + p
  local iconH = floor((H - top - p) * 0.42)
  local iconW = W - 2 * p - floor(iconH * 0.14)
  local x0, y0, t = p, top, max(2, floor(iconH * 0.06))
  rect(x0, y0, iconW, t, C.line)
  rect(x0, y0 + iconH - t, iconW, t, C.line)
  rect(x0, y0, t, iconH, C.line)
  rect(x0 + iconW - t, y0, t, iconH, C.line)
  rect(x0 + iconW, y0 + iconH * 0.3, floor(iconH * 0.14), iconH * 0.4, C.line)
  local n = S.cells > 0 and S.cells or 6
  local inset = t * 2
  segBar(x0 + inset, y0 + inset, iconW - 2 * inset, iconH - 2 * inset,
    S.pct and S.pct / 100, col, n)
  if S.pct then
    local ps = int(S.pct) .. "%"
    local pw, ph = tsize(ps, "FONT_L")
    local bx, by = x0 + (iconW - pw) / 2 - 8, y0 + (iconH - ph) / 2 - 2
    rect(bx, by, pw + 16, ph + 4, C.bg)
    text(x0 + iconW / 2, by + 2, ps, "FONT_L", C.text, CENTER)
  end

  -- Readouts: big cell voltage left, pack / used stacked right
  local ry = y0 + iconH + p
  local vs = S.cellV and string.format("%.2f", S.cellV) or "-.--"
  local vw, vh = tsize(vs, "FONT_XXL")
  local vy = ry + (H - p - ry - vh) / 2
  text(p, vy, vs, "FONT_XXL", col)
  text(p + vw + 4, vy + vh * 0.48, "V/cell", "FONT_XS", C.sub)

  local _, sh = tsize("0", "FONT_STD")
  local rx = floor(W * 0.62)
  if isCompact(H) then
    local sy2 = ry + (H - p - ry - 2 * lh) / 2
    label(rx, sy2, S.volt and string.format("%.1f V", S.volt) or "-- V", 0, C.text)
    label(rx, sy2 + lh, S.capa and (int(S.capa) .. " mAh") or "-- mAh", 0, C.text)
    return
  end
  local blockH = 2 * (lh + sh) + 6
  local sy = ry + (H - p - ry - blockH) / 2
  line(rx - p, ry + 4, rx - p, H - p - 4, C.line)
  label(rx, sy, "PACK")
  text(rx, sy + lh, S.volt and string.format("%.1f V", S.volt) or "--", "FONT_STD", C.text)
  label(rx, sy + lh + sh + 6, "USED")
  text(rx, sy + 2 * lh + sh + 6, S.capa and (int(S.capa) .. " mAh") or "--", "FONT_STD", C.text)
end

---------------------------------------------------------------------------
-- DH GPS
---------------------------------------------------------------------------

local RANGES = { 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000 }

local function gpsPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.02))
  local r = floor(min(W * 0.52, H) / 2) - p
  local cx, cy = p + r, H / 2

  local range = RANGES[#RANGES]
  for _, step in ipairs(RANGES) do
    if S.maxDist * 1.12 <= step then range = step; break end
  end
  local k = r / range

  -- Dial: disc, rings, compass ticks
  circle(cx, cy, r, C.card, true)
  circle(cx, cy, r, C.line)
  circle(cx, cy, r * 0.5, C.line)
  for a = 0, 345, 15 do
    local ra = math.rad(a)
    local len = (a % 90 == 0) and r * 0.12 or ((a % 45 == 0) and r * 0.07 or r * 0.04)
    local sx, sy = math.sin(ra), -math.cos(ra)
    line(cx + sx * r, cy + sy * r, cx + sx * (r - len), cy + sy * (r - len),
      (a % 90 == 0) and C.sub or C.faint)
  end
  local _, lh = tsize("N", "FONT_XS")
  label(cx, cy - r + r * 0.13, "N", CENTER, C.accent)
  label(cx + r - r * 0.13, cy - lh / 2, "E", RIGHTA)
  label(cx, cy + r - r * 0.13 - lh, "S", CENTER)
  label(cx - r + r * 0.13, cy - lh / 2, "W")
  label(cx + r * 0.36, cy - r * 0.5 + 2, fmtDist(range / 2), 0, C.faint)

  -- Track: old part dim, newest part in brand teal
  if S.home and S.trackLen > 1 then
    local split = S.trackLen - TRACK_RECENT
    local prev = trackAt(1)
    for i = 2, S.trackLen do
      local pt = trackAt(i)
      thick(cx + prev[1] * k, cy - prev[2] * k, cx + pt[1] * k, cy - pt[2] * k,
        i > split and 3 or 2, i > split and C.accent or C.trail)
      prev = pt
    end
  end

  -- Home marker
  circle(cx, cy, max(6, r * 0.05), C.text)
  rect(cx - 3, cy - 3, 6, 6, C.text)

  -- Drone: arrow along course, dot if course unknown
  if S.home and S.lat then
    local e, n = toENU(S.lat, S.lon)
    local dx, dy = cx + clamp(e * k, -r, r), cy - clamp(n * k, -r, r)
    local col = S.link and C.marker or C.crit
    if S.course then
      local a = math.rad(S.course)
      local s = max(9, r * 0.09)
      local fx, fy = math.sin(a), -math.cos(a)
      local lx, ly = -fy, fx
      tri(dx + fx * s, dy + fy * s, dx - fx * s * 0.7 + lx * s * 0.7, dy - fy * s * 0.7 + ly * s * 0.7,
        dx - fx * s * 0.35, dy - fy * s * 0.35, col)
      tri(dx + fx * s, dy + fy * s, dx - fx * s * 0.35, dy - fy * s * 0.35,
        dx - fx * s * 0.7 - lx * s * 0.7, dy - fy * s * 0.7 - ly * s * 0.7, col)
    else
      circle(dx, dy, max(5, r * 0.05), col, true)
    end
  end

  -- Info panel
  local ix = cx + r + p * 2
  local iw = W - ix - p
  local _, ph = tsize("A", "FONT_XS")
  pill(ix, p, S.home and "HOME SET" or "NO HOME", "FONT_XS",
    S.home and C.card2 or C.critBg, S.home and C.accent or C.crit)

  local y = p + ph * 1.6 + p
  local _, sh0 = tsize("0", "FONT_STD")
  local _, xl0 = tsize("0", "FONT_XL")
  -- Full layout needs: pill, distance, bearing row, position card
  local need = y + (ph + xl0 + p * 0.5) + (ph + sh0 + p) + (ph + sh0 * 2 + p * 1.6) + p
  local compact = isCompact(H) or need > H
  local df = fitFont(fmtDist(S.dist), iw, compact and "FONT_L" or "FONT_XL")
  local _, dh = tsize("0", df)
  -- Position card height; the caption is dropped where it would push the
  -- distance under the card (2x2 on a 480x272 screen).
  local cf = isCompact(H) and "FONT_XS" or "FONT_STD"
  local sh = isCompact(H) and ph or sh0
  local chh = ph + sh * 2 + p * 1.6
  local cy0 = H - p - chh
  if y + ph + dh <= cy0 then label(ix, y, "DISTANCE") else y = y - ph end
  text(ix, y + ph, fmtDist(S.dist), df, C.text)
  y = y + ph + dh + p * 0.5
  if not compact then
  label(ix, y, "BEARING")
  text(ix, y + ph, S.brg and (int(S.brg) .. " " .. compass(S.brg)) or "--", "FONT_STD", C.text)
  label(ix + iw / 2, y, "SATS")
  text(ix + iw / 2, y + ph, S.sats and int(S.sats) or "--", "FONT_STD",
    (S.sats and S.sats >= HOME_MIN_SATS) and C.text or C.warn)
  end

  -- Position card; turns red on link loss so the last fix is unmissable
  local lost = not S.link and S.lastFix ~= nil
  card(ix, cy0, iw, chh, lost and C.crit or C.card)
  label(ix + p * 0.8, cy0 + p * 0.6, lost and "LAST FIX" or "POSITION", 0, lost and C.text or C.sub)
  local fix = S.lastFix
  text(ix + p * 0.8, cy0 + p * 0.6 + ph, fix and string.format("%.6f", fix.lat) or "--", cf, C.text)
  text(ix + p * 0.8, cy0 + p * 0.6 + ph + sh, fix and string.format("%.6f", fix.lon) or "--", cf, C.text)
end

local function gpsConfigure()
  local row = form.addLine("Home / track")
  form.addTextButton(row, nil, "Reset", function() resetHome() end)
end

---------------------------------------------------------------------------
-- DH Horizon
---------------------------------------------------------------------------

local ROLL_TICKS = { -60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60 }

--- Readout box with caption, anchored left or right.
local function readout(x, y, cap, val, flags)
  local vw, vh = tsize(val, "FONT_L")
  local cw = tsize(cap, "FONT_XS")
  local _, lh = tsize("A", "FONT_XS")
  local w = max(vw, cw) + 16
  if flags == RIGHTA then x = x - w end
  rect(x, y, w, vh + lh + 6, C.bg)
  label(x + 8, y + 3, cap, 0)
  text(x + 8, y + lh + 3, val, "FONT_L", C.text)
end

local function horizonPaint()
  local W, H = lcd.getWindowSize()
  local cx, cy = W / 2, H / 2
  local unit = H / 272
  local pxDeg = 3.4 * unit
  local roll = S.roll or 0
  local pitch = clamp(S.pitch or 0, -60, 60)

  rect(0, 0, W, H, C.sky)

  -- Ground half-plane: horizon through (hx, hy), rotated by -roll.
  local rr = math.rad(-roll)
  local dx, dy = math.cos(rr), math.sin(rr)
  local nx, ny = -dy, dx
  local hx, hy = cx, cy + pitch * pxDeg
  local L = W + H
  local ax, ay, bx, by = hx - dx * L, hy - dy * L, hx + dx * L, hy + dy * L
  tri(ax, ay, bx, by, bx + nx * L, by + ny * L, C.ground)
  tri(ax, ay, bx + nx * L, by + ny * L, ax + nx * L, ay + ny * L, C.ground)
  thick(ax, ay, bx, by, 2, C.text)

  -- Pitch ladder with labels every 10 deg
  local _, lh = tsize("0", "FONT_XS")
  for i = -3, 3 do
    if i ~= 0 then
      local d = i * 10 * pxDeg
      local ox, oy = hx - nx * d, hy - ny * d
      local hw = W * 0.07
      line(ox - dx * hw, oy - dy * hw, ox + dx * hw, oy + dy * hw, C.text)
      label(ox + dx * (hw + 14), oy + dy * (hw + 14) - lh / 2, int(abs(i * 10)), CENTER, C.text)
    end
  end

  -- Roll scale (fixed) and bank pointer (rotates with roll)
  local R = H * 0.40
  for _, a in ipairs(ROLL_TICKS) do
    local ra = math.rad(a)
    local sx, sy = math.sin(ra), -math.cos(ra)
    local len = (a % 30 == 0) and 12 * unit or 7 * unit
    thick(cx + sx * R, cy + sy * R, cx + sx * (R + len), cy + sy * (R + len), 2, C.text)
  end
  tri(cx, cy - R - 1, cx - 7 * unit, cy - R - 12 * unit, cx + 7 * unit, cy - R - 12 * unit, C.text)
  local br = math.rad(-roll)
  local px, py = math.sin(br), -math.cos(br)
  local qx, qy = -py, px
  local tip = R - 2
  local base = R - 14 * unit
  tri(cx + px * tip, cy + py * tip,
    cx + px * base + qx * 7 * unit, cy + py * base + qy * 7 * unit,
    cx + px * base - qx * 7 * unit, cy + py * base - qy * 7 * unit, C.marker)

  -- Fixed aircraft symbol with dark outline
  local wing, gap, t = W * 0.16, W * 0.05, max(4, floor(5 * unit))
  for _, o in ipairs({ { C.shadow, t + 3 }, { C.marker, t } }) do
    thick(cx - gap - wing, cy, cx - gap, cy, o[2], o[1])
    thick(cx + gap, cy, cx + gap + wing, cy, o[2], o[1])
    thick(cx - gap, cy, cx - gap * 0.4, cy + gap * 0.6, o[2], o[1])
    thick(cx + gap, cy, cx + gap * 0.4, cy + gap * 0.6, o[2], o[1])
  end
  circle(cx, cy, max(3, floor(3 * unit)), C.marker, true)

  -- Readouts
  local m = max(6, floor(W * 0.02))
  readout(m, m, "SPEED", S.gspd and (int(S.gspd) .. " km/h") or "--")
  readout(W - m, m, "ALT", S.alt and (int(S.alt) .. " m") or "--", RIGHTA)
  local _, ph = tsize("A", "FONT_STD")
  local by0 = H - m - ph * 1.24
  pill(m, by0, S.cellV and string.format("%.2f V", S.cellV) or "-.-- V", "FONT_STD",
    C.bg, cellColor(S.cellV))
  pill(W - m, by0, "LQ " .. (S.link and S.rqly and int(S.rqly) or "--"), "FONT_STD",
    C.bg, lqColor(S.link and S.rqly or nil), RIGHTA)

  if not S.link then lostStrip(W, cy, "attitude frozen at last value") end
end


---------------------------------------------------------------------------
-- Shared pieces for the extra widgets
---------------------------------------------------------------------------

--- Caption + right-aligned value on one header row; returns header bottom y.
local function header(W, p, title, right, rightCol)
  label(p, p, title)
  if right then label(W - p, p, right, RIGHTA, rightCol or C.text) end
  local _, lh = tsize("A", "FONT_XS")
  return p + lh
end

--- Card with a caption and a value; value font shrinks to fit the card.
local SHORT_CAP = {
  ["CURRENT"] = "CURR", ["POWER"] = "PWR", ["MAX DIST"] = "DIST", ["MAX ALT"] = "ALT",
  ["MAX SPEED"] = "SPD", ["MIN CELL"] = "CELL", ["MIN LQ"] = "LQ", ["MAX CURR"] = "CURR",
}

local function statCell(x, y, w, h, cap, val, col, f)
  card(x, y, w, h)
  local ip = w < 90 and 4 or 10
  if tsize(cap, "FONT_XS") > w - 2 * ip and SHORT_CAP[cap] then cap = SHORT_CAP[cap] end
  f = fitFont(val, w - 2 * ip, f or "FONT_L")
  local _, lh = tsize("A", "FONT_XS")
  local _, vh = tsize("0", f)
  local ty = y + (h - lh - vh) / 2
  label(x + ip, ty, cap)
  text(x + ip, ty + lh, val, f, col or C.text)
end

--- Line graph of a ring buffer, right-aligned (newest at the right edge).
local function graph(x, y, w, h, r, lo, hi, col, ref, refCol)
  card(x, y, w, h)
  local pad = 4
  local gx0, gy0, gw, gh = x + pad, y + pad, w - 2 * pad, h - 2 * pad
  local function ypos(v) return gy0 + gh - (clamp(v, lo, hi) - lo) / (hi - lo) * gh end
  if ref then line(gx0, ypos(ref), gx0 + gw, ypos(ref), refCol or C.line) end
  local px, py
  for i = 1, r.len do
    local v = at(r, i)
    local xx = gx0 + gw - (r.len - i) / (r.n - 1) * gw
    if v then
      local yy = ypos(v)
      if px then thick(px, py, xx, yy, 2, col) end
      px, py = xx, yy
    else
      px = nil
    end
  end
end

local function fmtOr(v, pat, suffix)
  if not v then return "--" end
  return string.format(pat, v) .. (suffix or "")
end

---------------------------------------------------------------------------
-- DH Link
---------------------------------------------------------------------------

local function linkPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.03))
  local hb = header(W, p, "LINK  60 s", S.tpwr and (int(S.tpwr) .. " mW") or "-- mW")
  local q = S.link and S.rqly or nil

  local topY = hb + p * 0.6
  local topH = floor((H - topY - p) * 0.48)
  local qs = q and int(q) or "--"
  local qw, qh = tsize(qs, "FONT_XXL")
  local qy = topY + (topH - qh) / 2
  text(p, qy, qs, "FONT_XXL", lqColor(q))
  text(p + qw + 4, qy + qh * 0.48, "% LQ", "FONT_XS", C.sub)

  local gx = floor(W * 0.46)
  local gw = (W - gx - p - 6) / 2
  local gh = (topH - 6) / 2
  if gw < 60 or isCompact(H) then
    local _, lh2 = tsize("A", "FONT_XS")
    local lines = {
      "RSS " .. ((S.link and S.rssi) and int(S.rssi) or "--") .. " / " .. ((S.link and S.rssi2) and int(S.rssi2) or "--"),
      "SNR " .. ((S.link and S.snr) and int(S.snr) or "--") .. "  ANT " .. ((S.link and S.ant) and int(S.ant + 1) or "--"),
    }
    local ly = topY + (topH - lh2 * #lines) / 2
    for i, l in ipairs(lines) do label(W - p, ly + (i - 1) * lh2, l, RIGHTA, C.text) end
  else
  local cells = {
    { "RSS1", fmtOr(S.link and S.rssi, "%.0f") },
    { "RSS2", fmtOr(S.link and S.rssi2, "%.0f") },
    { "SNR", fmtOr(S.link and S.snr, "%.0f") },
    { "ANT", S.link and S.ant and int(S.ant + 1) or "--" },
  }
  for i, c in ipairs(cells) do
    local cx = gx + ((i - 1) % 2) * (gw + 6)
    local cy = topY + floor((i - 1) / 2) * (gh + 6)
    statCell(cx, cy, gw, gh, c[1], c[2], C.text, "FONT_STD")
  end
  end

  local gy = topY + topH + p * 0.6
  graph(p, gy, W - 2 * p, H - gy - p, S.hist.lq, 0, 100, lqColor(q), LQ_WARN, C.warn)
end

---------------------------------------------------------------------------
-- DH Power
---------------------------------------------------------------------------

local function powerPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.03))
  local hb = header(W, p, "POWER", S.st.minCell and ("MIN " .. string.format("%.2f V", S.st.minCell)) or nil,
    cellColor(S.st.minCell))

  local topY = hb + p * 0.6
  local _, lh = tsize("A", "FONT_XS")
  local _, vh = tsize("0", "FONT_L")
  local ch = lh + vh + 12
  local cw = (W - 2 * p - 12) / 3
  local watts = (S.curr and S.volt) and S.curr * S.volt or nil
  local cells = {
    { "CURRENT", fmtOr(S.curr, "%.1f", " A") },
    { "POWER", fmtOr(watts, "%.0f", " W") },
    { "USED", fmtOr(S.capa, "%.0f", " mAh") },
  }
  for i, c in ipairs(cells) do
    statCell(p + (i - 1) * (cw + 6), topY, cw, ch, c[1], c[2])
  end

  local gy = topY + ch + p * 0.6
  local gh = H - gy - p
  graph(p, gy, W - 2 * p, gh, S.hist.cell, 3.0, 4.3, cellColor(S.cellV), CELL_WARN, C.warn)
  label(p + 8, gy + 6, "V/CELL", 0, C.sub)
  label(W - p - 6, gy + 6, S.cellV and string.format("%.2f", S.cellV) or "--", RIGHTA, cellColor(S.cellV))
end

---------------------------------------------------------------------------
-- DH Stats
---------------------------------------------------------------------------

local function statsPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.03))
  local st = S.st
  local status = S.armed == true and "ARMED" or (S.armed == false and "DISARMED" or nil)
  local hb = header(W, p, "FLIGHT  " .. fmtTime(st.flight), status, S.armed and C.crit or C.sub)

  local items = {
    { "MAX DIST", fmtDist(st.maxDist > 0 and st.maxDist or nil), C.text },
    { "MAX ALT", fmtOr(st.maxAlt, "%.0f", " m"), C.text },
    { "MAX SPEED", fmtOr(st.maxSpd, "%.0f", " km/h"), C.text },
    { "MIN CELL", fmtOr(st.minCell, "%.2f", " V"), cellColor(st.minCell) },
    { "MIN LQ", fmtOr(st.minLQ, "%.0f", "%"), lqColor(st.minLQ) },
    { "MAX CURR", fmtOr(st.maxCurr, "%.0f", " A"), C.text },
  }
  local top = hb + p * 0.6
  local g = 6
  local cw, ch = (W - 2 * p - 2 * g) / 3, (H - top - p - g) / 2
  for i, it in ipairs(items) do
    local col, row = (i - 1) % 3, floor((i - 1) / 3)
    statCell(p + col * (cw + g), top + row * (ch + g), cw, ch, it[1], it[2], it[3])
  end
end

local function statsConfigure()
  local row = form.addLine("Flight stats")
  form.addTextButton(row, nil, "Reset", function() resetStats() end)
end

---------------------------------------------------------------------------
-- DH Finder
---------------------------------------------------------------------------

--- RSSI trend from history: mean of the newest 4 samples vs 8..12 samples ago.
local function rssiTrend()
  local r = S.hist.rssi
  if r.len < 12 then return nil end
  local function mean(a, b)
    local sum, n = 0, 0
    for i = a, b do
      local v = at(r, i)
      if v then sum, n = sum + v, n + 1 end
    end
    return n > 0 and sum / n or nil
  end
  local now, before = mean(r.len - 3, r.len), mean(r.len - 11, r.len - 8)
  if not now or not before then return nil end
  return now - before
end

local function finderPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.025))
  local fix = S.lastFix
  local d, b
  if fix and S.home then d, b = distBearing(S.home.lat, S.home.lon, fix.lat, fix.lon) end

  -- Compass dial with arrow to the last fix (north-up: face north to read it)
  local r = floor(min(W * 0.46, H) / 2) - p
  local cx, cy = p + r, H / 2
  circle(cx, cy, r, C.card, true)
  circle(cx, cy, r, C.line)
  for a = 0, 330, 30 do
    local ra = math.rad(a)
    local sx, sy = math.sin(ra), -math.cos(ra)
    local len = (a % 90 == 0) and r * 0.12 or r * 0.06
    line(cx + sx * r, cy + sy * r, cx + sx * (r - len), cy + sy * (r - len), a % 90 == 0 and C.sub or C.faint)
  end
  label(cx, cy - r + r * 0.14, "N", CENTER, C.accent)
  if b then
    local a = math.rad(b)
    local fx, fy = math.sin(a), -math.cos(a)
    local lx, ly = -fy, fx
    local tip, tail, wing = r * 0.78, r * 0.45, r * 0.22
    local col = S.link and C.accent or C.marker
    thick(cx - fx * tail, cy - fy * tail, cx + fx * (tip - wing), cy + fy * (tip - wing), max(4, r * 0.07), col)
    tri(cx + fx * tip, cy + fy * tip,
      cx + fx * (tip - wing * 1.4) + lx * wing * 0.7, cy + fy * (tip - wing * 1.4) + ly * wing * 0.7,
      cx + fx * (tip - wing * 1.4) - lx * wing * 0.7, cy + fy * (tip - wing * 1.4) - ly * wing * 0.7, col)
  end
  circle(cx, cy, max(4, r * 0.05), C.text, true)

  -- Info column
  local ix = cx + r + p * 2
  local iw = W - ix - p
  local lost = not S.link
  pill(ix, p, lost and "SEARCHING" or "LINK OK", "FONT_XS", lost and C.crit or C.card2,
    lost and C.text or C.ok)
  local _, lh = tsize("A", "FONT_XS")
  local _, xl = tsize("0", "FONT_XL")
  local y = p + lh * 1.6 + p
  local _, sh0 = tsize("0", "FONT_STD")
  local _, xl0 = tsize("0", "FONT_XL")
  local need = y + (lh + xl0 + p * 0.4) + (lh + sh0 + p) + (lh + sh0 * 2 + p * 1.2) + p
  local compact = isCompact(H) or need > H
  local dfont = fitFont(fmtDist(d), iw, compact and "FONT_L" or "FONT_XL")
  _, xl = tsize("0", dfont)
  -- As in DH GPS: drop the caption where the distance would hit the fix card.
  local cf = isCompact(H) and "FONT_XS" or "FONT_STD"
  local _, sh = tsize("0", cf)
  local by = H - p - (lh + sh * 2 + p * 1.2)
  if y + lh + xl <= by then label(ix, y, "DISTANCE") else y = y - lh end
  text(ix, y + lh, fmtDist(d), dfont, C.text)
  y = y + lh + xl + p * 0.4
  if not compact then
  label(ix, y, "BEARING")
  local bs = b and (int(b) .. " " .. compass(b)) or "--"
  text(ix, y + lh, bs, fitFont(bs, iw * 0.52, "FONT_STD"), C.text)
  -- Second column: time lost while searching, RSSI trend while linked
  local tr = rssiTrend()
  local ts, tc = "--", C.faint
  if lost then
    ts, tc = fix and fmtTime(S.t - S.lastLinkT) or "--", C.warn
  elseif tr then
    if tr > 1.5 then ts, tc = "WARMER", C.ok
    elseif tr < -1.5 then ts, tc = "COLDER", C.crit
    else ts, tc = "STEADY", C.sub end
  end
  label(ix + iw * 0.55, y, lost and "LOST FOR" or "SIGNAL")
  text(ix + iw * 0.55, y + lh, ts, fitFont(ts, iw * 0.45, "FONT_STD"), tc)
  end

  card(ix, by, iw, H - p - by, lost and C.crit or C.card)
  label(ix + p * 0.8, by + p * 0.5, "LAST FIX", 0, lost and C.text or C.sub)
  text(ix + p * 0.8, by + p * 0.5 + lh, fix and string.format("%.6f", fix.lat) or "--", cf, C.text)
  text(ix + p * 0.8, by + p * 0.5 + lh + sh, fix and string.format("%.6f", fix.lon) or "--", cf, C.text)
end

---------------------------------------------------------------------------
-- DH Heading
---------------------------------------------------------------------------

local CARDINAL = { [0] = "N", [90] = "E", [180] = "S", [270] = "W" }

local function headingPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.03))
  local hd = S.hdg or S.course
  local hb = header(W, p, "HEADING", S.hdg and "GPS" or (S.course and "TRACK" or "NO DATA"), C.sub)

  -- Big heading readout
  local hs = hd and string.format("%03.0f", hd % 360) or "---"
  local _, xh = tsize(hs, "FONT_XXL")
  local ry = hb + p * 0.4
  text(W / 2, ry, hs, "FONT_XXL", C.text, CENTER)

  -- Tape: +-45 deg visible
  local _, lh = tsize("A", "FONT_XS")
  local ty = ry + xh + p * 0.6
  local th = isCompact(H) and max(24, floor(H - ty - p - lh - 6)) or max(40, floor((H - ty - p) * 0.6))
  card(p, ty, W - 2 * p, th)
  local cx = W / 2
  local ppd = (W - 2 * p) / 90
  if hd then
    local start = floor((hd - 50) / 5) * 5
    for d = start, start + 100, 5 do
      local x = cx + (d - hd) * ppd
      if x > p + 2 and x < W - p - 2 then
        local nd = d % 360
        local major = nd % 30 == 0
        line(x, ty + th, x, ty + th - (major and th * 0.35 or th * 0.18), major and C.sub or C.faint)
        if major then
          local lab = CARDINAL[nd] or int(nd)
          label(x, ty + th * 0.18, lab, CENTER, CARDINAL[nd] and C.accent or C.sub)
        end
      end
    end
    -- Home marker on the tape (bearing drone -> home)
    if S.brg then
      local hb2 = (S.brg + 180) % 360
      local rel = ((hb2 - hd + 540) % 360) - 180
      local mx = cx + clamp(rel, -44, 44) * ppd
      rect(mx - 5, ty + 3, 10, 10, abs(rel) > 44 and C.warn or C.ok)
    end
  end
  tri(cx, ty + th * 0.55, cx - 8, ty + th + 2, cx + 8, ty + th + 2, C.marker)

  -- Home direction text
  local by = ty + th + p * 0.6
  if isCompact(H) then
    if hd and S.brg then
      local rel = ((((S.brg + 180) % 360) - hd + 540) % 360) - 180
      local dir = abs(rel) < 5 and "AHEAD" or (rel < 0 and ("L " .. int(-rel)) or ("R " .. int(rel)))
      label(p, H - p - lh, "HOME " .. dir, 0, C.text)
      label(W - p, H - p - lh, fmtDist(S.dist), RIGHTA, C.text)
    end
    return
  end
  if hd and S.brg then
    local rel = ((((S.brg + 180) % 360) - hd + 540) % 360) - 180
    local dir = abs(rel) < 5 and "AHEAD" or (rel < 0 and ("LEFT " .. int(-rel)) or ("RIGHT " .. int(rel)))
    label(p, by, "HOME")
    text(p, by + lh, dir, "FONT_STD", C.text)
    label(W - p, by, "DISTANCE", RIGHTA)
    text(W - p, by + lh, fmtDist(S.dist), "FONT_STD", C.text, RIGHTA)
  else
    label(p, by, "HOME  --")
  end
end

---------------------------------------------------------------------------
-- DH Timer
---------------------------------------------------------------------------

local function timerPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.03))
  local tv = timerValue()
  local col = C.text
  if tv then
    if tv < 0 or abs(tv) >= TIMER_CRIT_S then col = C.crit
    elseif abs(tv) >= TIMER_WARN_S then col = C.warn end
  end
  header(W, p, "TIMER", nil)

  local ts = fmtTime(tv)
  local _, th = tsize(ts, "FONT_XXL")
  local _, ph = tsize("A", "FONT_STD")
  local blockH = th + p + ph * 1.3
  local y = (H - blockH) / 2
  text(W / 2, y, ts, "FONT_XXL", col, CENTER)

  -- Mode and arm state pills, centred as a pair
  -- EdgeTX has no string methods; see the note in armedFromFM().
  local fm = S.fm and string.gsub(S.fm, "%*$", "") or "NO MODE"
  local arm = S.armed == true and "ARMED" or (S.armed == false and "SAFE" or "--")
  local w1 = tsize(fm, "FONT_STD") + ph * 0.9
  local w2 = tsize(arm, "FONT_STD") + ph * 0.9
  local px = (W - w1 - w2 - 8) / 2
  local py = y + th + p
  pill(px, py, fm, "FONT_STD", S.fm and C.accent or C.card2, S.fm and C.onAcc or C.sub)
  pill(px + w1 + 8, py, arm, "FONT_STD", S.armed and C.crit or C.card2, S.armed and C.text or C.sub)

  -- Progress toward the red threshold
  local bh = max(4, floor(H * 0.03))
  segBar(p, H - p - bh, W - 2 * p, bh, tv and abs(tv) / TIMER_CRIT_S or 0, col, 24)
end


---------------------------------------------------------------------------
-- DH Sticks
---------------------------------------------------------------------------

local STICK_NAMES = {
  ail = { "Aileron", "Ail", "AIL" },
  ele = { "Elevator", "Ele", "ELE" },
  thr = { "Throttle", "Thr", "THR" },
  rud = { "Rudder", "Rud", "RUD" },
}
local stickSrc, auxSrc, stickScan = {}, {}, -100

local function scanSticks(now)
  if now - stickScan < 2 then return end
  stickScan = now
  for k, list in pairs(STICK_NAMES) do
    if not stickSrc[k] then stickSrc[k] = findSource(list) end
  end
  for i, ch in ipairs(AUX_CHANNELS) do
    if not auxSrc[i] then auxSrc[i] = findSource({ "CH" .. ch, "CH " .. ch, "Channel " .. ch }) end
  end
end

--- Normalised stick position in -1..1, or nil.
local function stickNorm(s)
  local v = call(s, "value")
  if v == nil then return nil end
  return clamp(v / STICK_RANGE, -1, 1)
end

--- Betaflight-style pulse width (1000..2000 us) from -1..1.
local function toUs(n) return n and floor(1500 + n * 500 + 0.5) or nil end

--- One gimbal box: grid, crosshair, travel line and knob.
local function gimbal(x, y, size, nx, ny, capX, capY)
  card(x, y, size, size)
  local c = size / 2
  local cx, cy = x + c, y + c
  for i = 1, 3 do
    local o = size * i / 4
    line(x + o, y + 4, x + o, y + size - 4, i == 2 and C.line or C.card2)
    line(x + 4, y + o, x + size - 4, y + o, i == 2 and C.line or C.card2)
  end
  local m = size * 0.08
  local kx = cx + (nx or 0) * (c - m)
  local ky = cy - (ny or 0) * (c - m)
  if nx and ny then
    thick(cx, cy, kx, ky, 2, C.trail)
    local kr = max(5, size * 0.045)
    circle(kx, ky, kr, C.accent, true)
    circle(kx, ky, kr + 3, C.accent)
  else
    label(cx, cy - 7, "NO SOURCE", CENTER, C.faint)
  end
  local _, lh = tsize("A", "FONT_XS")
  label(x + 6, y + size - lh - 4, capX, 0, C.faint)
  label(x + size - 6, y + 4, capY, RIGHTA, C.faint)
end

local function sticksPaint()
  local W, H = lcd.getWindowSize()
  rect(0, 0, W, H, C.bg)
  local p = max(6, floor(W * 0.025))
  local _, lh = tsize("A", "FONT_XS")
  local _, sh = tsize("0", "FONT_STD")
  header(W, p, "STICKS  MODE " .. STICK_MODE, S.armed == true and "ARMED" or nil, C.crit)

  local n = {}
  for k, s in pairs(stickSrc) do n[k] = stickNorm(s) end
  local lx, ly, rx, ry, lxc, lyc, rxc, ryc
  if STICK_MODE == 1 then
    lx, ly, rx, ry = n.rud, n.ele, n.ail, n.thr
    lxc, lyc, rxc, ryc = "YAW", "PITCH", "ROLL", "THR"
  else
    lx, ly, rx, ry = n.rud, n.thr, n.ail, n.ele
    lxc, lyc, rxc, ryc = "YAW", "THR", "ROLL", "PITCH"
  end

  -- Layout: two gimbals side by side, readouts under each, AUX bars at bottom
  local top = p + lh + p * 0.6
  local readH = lh + sh + 4
  -- AUX: two rows when there is room, otherwise one compact row (always shown)
  local nAux = #AUX_CHANNELS
  local auxRows = 2
  local auxH = nAux > 0 and (lh + 10) * 2 or 0
  if nAux > 0 and (H - top - readH - auxH - 2 * p) < H * 0.45 then
    auxRows, auxH = 1, lh + 10
  end
  local showAux = nAux > 0
  local colW = (W - 3 * p) / 2
  local size = floor(min(H - top - readH - auxH - 2 * p, colW))
  local cx1, cx2 = p, 2 * p + colW
  gimbal(cx1 + (colW - size) / 2, top, size, lx, ly, lxc, lyc)
  gimbal(cx2 + (colW - size) / 2, top, size, rx, ry, rxc, ryc)

  -- Readouts span the whole column so values never collide
  local function readout(x, capA, a, capB, b)
    local y = top + size + 4
    local x0 = x + (colW - size) / 2
    local w = max(size, min(colW, 150))
    x0 = x + (colW - w) / 2
    label(x0, y, capA)
    text(x0, y + lh, a and int(a) or "--", "FONT_STD", C.text)
    label(x0 + w, y, capB, RIGHTA)
    text(x0 + w, y + lh, b and int(b) or "--", "FONT_STD", C.text, RIGHTA)
  end
  readout(cx1, lyc, toUs(ly), lxc, toUs(lx))
  readout(cx2, ryc, toUs(ry), rxc, toUs(rx))

  -- AUX channels as compact bars, two per row
  if showAux then
    local ay = H - p - auxH
    local cols = auxRows == 1 and nAux or 2
    local cw = (W - 2 * p - 8 * (cols - 1)) / cols
    for i, ch in ipairs(AUX_CHANNELS) do
      local col, row = (i - 1) % cols, floor((i - 1) / cols)
      local x = p + col * (cw + 8)
      local y = ay + row * (lh + 10)
      local v = stickNorm(auxSrc[i])
      local us = toUs(v)
      local compact = auxRows == 1
      label(x, y, compact and tostring(ch) or ("CH" .. ch))
      if not compact then label(x + cw, y, us and int(us) or "--", RIGHTA, C.text) end
      local lw = compact and (tsize(tostring(ch), "FONT_XS") + 6) or 36
      local bx = x + lw
      local bw = cw - lw - (compact and 0 or 44)
      rect(bx, y + lh * 0.35, bw, 6, C.line)
      if v then
        local hi = v > 0.33
        local mid = v > -0.33 and not hi
        rect(bx, y + lh * 0.35, bw * (v + 1) / 2, 6, hi and C.accent or (mid and C.warn or C.faint))
      end
    end
  end
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------

local function wakeup(w)
  local now = os.clock()
  update(now)
  if w.sticks then scanSticks(now) end
  if now - w.lastPaint >= w.period then
    w.lastPaint = now
    lcd.invalidate()
  end
end

local function init()
  local defs = {
    { key = "dhmain", name = "DH Main",    paint = mainPaint },
    { key = "dhbatt", name = "DH Battery", paint = battPaint },
    { key = "dhgps",  name = "DH GPS",     paint = gpsPaint, configure = gpsConfigure },
    { key = "dhhor",  name = "DH Horizon", paint = horizonPaint },
    { key = "dhlink", name = "DH Link",    paint = linkPaint },
    { key = "dhpwr",  name = "DH Power",   paint = powerPaint },
    { key = "dhstat", name = "DH Stats",   paint = statsPaint, configure = statsConfigure },
    { key = "dhfind", name = "DH Finder",  paint = finderPaint },
    { key = "dhhdg",  name = "DH Heading", paint = headingPaint },
    { key = "dhtmr",  name = "DH Timer",   paint = timerPaint },
    { key = "dhstk",  name = "DH Sticks",  paint = sticksPaint, refresh = STICK_REFRESH, sticks = true },
  }
  for _, d in ipairs(defs) do
    local period, sticks = d.refresh or REFRESH_S, d.sticks or false
    system.registerWidget({
      key = d.key, name = d.name, wakeup = wakeup,
      create = function() return { lastPaint = -1, period = period, sticks = sticks } end,
      paint = d.paint, configure = d.configure, title = false,
    })
  end
end

return { init = init }
