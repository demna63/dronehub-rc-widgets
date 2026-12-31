--[[
  DroneHub RC Widgets: telemetry screens for EdgeTX 128x64 monochrome radios
  (RadioMaster Pocket, Zorro, Boxer, TX12, Jumper T-Lite ...)
  Stack: ExpressLRS (CRSF) + Betaflight                               v0.6.2

  Monochrome radios have no widgets, so this is one telemetry script with
  six pages. Same data and thresholds as the colour widgets, redrawn for
  1-bit 128x64.

  Install: SD:/SCRIPTS/TELEMETRY/dhub.lua
           Model > Display > Screen 1 > Script > dhub
  Use:     TELE opens it. Scroll wheel / +- switch pages.
           Long ENTER on GPS or STATS resets home / stats.

  Pages: 1 MAIN  2 HORIZON  3 GPS  4 LINK  5 STATS  6 STICKS
]]

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------

local CELLS         = 0     -- 0 = auto-detect at link-up
local CELL_WARN     = 3.50  -- V/cell: value blinks below this
local CELL_CRIT     = 3.30
local LQ_WARN       = 70
local HOME_MIN_SATS = 6
local LINK_LOST_S   = 1.5
local STICK_MODE    = 2     -- 2: throttle left, 1: throttle right
local TRACK_MAX     = 60    -- small: monochrome radios have little Lua RAM
local TRACK_STEP_M  = 5
local HIST_N        = 60    -- LQ history samples
local HIST_DT       = 1.0   -- seconds per sample (60 s window)
-- Betaflight and INAV send CRSF pitch with nose DOWN positive and roll with
-- right wing down positive. The horizon wants nose UP positive, so only pitch
-- is flipped. ArduPilot sends nose UP positive: set ATT_PITCH_SIGN = 1 there.
local ATT_PITCH_SIGN = -1
local ATT_ROLL_SIGN  = 1

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local W, H = 128, 64
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local atan2 = math.atan2 or math.atan
local CW = { [SMLSIZE] = 4, [0] = 6, [MIDSIZE] = 8, [DBLSIZE] = 10 }

local function clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end
local function int(v) return string.format("%.0f", v) end
local function now() return getTime() / 100 end

local function textW(s, f) return #s * (CW[f or 0] or 6) end
local function center(x, y, s, f) lcd.drawText(floor(x - textW(s, f) / 2), y, s, f or 0) end

local function fmtTime(sec)
  if not sec then return "--:--" end
  local neg = sec < 0
  sec = abs(floor(sec))
  return string.format("%s%02d:%02d", neg and "-" or "", floor(sec / 60), sec % 60)
end

local function fmtDist(m)
  if not m then return "--" end
  if m >= 1000 then return string.format("%.1fk", m / 1000) end
  return int(m) .. "m"
end

local DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function compass(d) return DIRS[floor((d + 22.5) % 360 / 45) + 1] end

---------------------------------------------------------------------------
-- Telemetry (field ids cached, missing ones rescanned every 3 s)
---------------------------------------------------------------------------

local ids, lastScan = {}, -100

local function fid(name)
  local v = ids[name]
  if v == nil then
    local info = getFieldInfo(name)
    v = info and info.id or false
    ids[name] = v
  end
  return v or nil
end

local function rescan(t)
  if t - lastScan < 3 then return end
  lastScan = t
  for k, v in pairs(ids) do if v == false then ids[k] = nil end end
end

local function alive() return getRSSI == nil or (getRSSI() or 0) > 0 end

--- Telemetry value, or nil while the link is down or the sensor is missing.
--- Betaflight sends its signed mAh counter as 24 bits. A current meter that
--- reads slightly negative at idle makes -3 mAh arrive as 16777213. Decode the
--- two's complement and drop negative values; the pages then show "--".
local function capacity(v)
  if type(v) ~= "number" then return nil end
  if v >= 0x800000 then v = v - 0x1000000 end
  if v < 0 then return nil end
  return v
end

local function tv(name)
  local id = fid(name)
  if not id or not alive() then return nil end
  local v = getValue(id)
  if type(v) == "number" then return v end
  if type(v) == "table" or (type(v) == "string" and v ~= "") then return v end
  return nil
end

--- Local source (sticks, channels): always valid.
local function lv(name)
  local id = fid(name)
  return id and getValue(id) or nil
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local S = {
  t = 0, link = false, lastLinkT = -100, cells = 0, armed = nil,
  home = nil, track = {}, head = 0, len = 0, course = nil,
  lq = {}, lqHead = 0, lqLen = 0, histT = -100,
}
local ST

local function resetStats()
  ST = { flight = 0, maxDist = 0, maxAlt = nil, maxSpd = nil, minCell = nil, minLQ = nil, maxCurr = nil }
end
resetStats()

local function resetHome()
  S.home, S.track, S.head, S.len, S.course, S.dist, S.brg = nil, {}, 0, 0, nil, nil, nil
  ST.maxDist = 0
end

local function smax(a, b) if b == nil then return a end return a == nil and b or max(a, b) end
local function smin(a, b) if b == nil then return a end return a == nil and b or min(a, b) end

local R = 6371000
local function distBrg(la1, lo1, la2, lo2)
  local p1, p2 = math.rad(la1), math.rad(la2)
  local dp, dl = p2 - p1, math.rad(lo2 - lo1)
  local a = math.sin(dp / 2) ^ 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ^ 2
  local d = 2 * R * atan2(math.sqrt(a), math.sqrt(1 - a))
  local y = math.sin(dl) * math.cos(p2)
  local x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
  return d, (math.deg(atan2(y, x)) + 360) % 360
end

local function enu(lat, lon)
  return math.rad(lon - S.home.lon) * math.cos(math.rad(S.home.lat)) * R,
         math.rad(lat - S.home.lat) * R
end

local function trackAt(i) return S.track[(S.head - S.len + i - 1) % TRACK_MAX + 1] end

local function update()
  local t = now()
  local dt = S.t > 0 and (t - S.t) or 0
  S.t = t
  rescan(t)

  S.rqly = tv("RQly")
  if S.rqly and S.rqly > 0 then S.lastLinkT = t end
  local was = S.link
  S.link = (t - S.lastLinkT) < LINK_LOST_S
  if S.link and not was then S.cells = 0 end

  S.rssi, S.rssi2, S.snr, S.tpwr = tv("1RSS"), tv("2RSS"), tv("RSNR"), tv("TPWR")
  S.alt, S.gspd, S.sats = tv("Alt"), tv("GSpd"), tv("Sats")
  S.curr, S.capa, S.ant = tv("Curr"), capacity(tv("Capa")), tv("ANT")
  local fm = tv("FM")
  S.fm = type(fm) == "string" and fm or nil
  local p, r = tv("Ptch"), tv("Roll")
  S.pitch = p and math.deg(p) * ATT_PITCH_SIGN or nil   -- EdgeTX CRSF attitude is in radians
  S.roll = r and math.deg(r) * ATT_ROLL_SIGN or nil

  S.volt = tv("RxBt")
  if S.volt and S.volt > 1 then
    if CELLS > 0 then S.cells = CELLS elseif S.cells == 0 then S.cells = math.ceil(S.volt / 4.35) end
    S.cellV = S.volt / S.cells
  else
    S.cellV = nil
  end
  local pct = tv("Bat%")
  S.pct = (pct and pct > 0) and pct or nil

  local gps = tv("GPS")
  if S.link and type(gps) == "table" and gps.lat and (gps.lat ~= 0 or gps.lon ~= 0) then
    S.lat, S.lon = gps.lat, gps.lon
    S.fix = { lat = gps.lat, lon = gps.lon }
    if not S.home and (S.sats == nil or S.sats >= HOME_MIN_SATS) then
      S.home = { lat = gps.lat, lon = gps.lon }
    end
    if S.home then
      S.dist, S.brg = distBrg(S.home.lat, S.home.lon, gps.lat, gps.lon)
      local e, n = enu(gps.lat, gps.lon)
      local last = S.track[S.head]
      if not last or (e - last[1]) ^ 2 + (n - last[2]) ^ 2 >= TRACK_STEP_M ^ 2 then
        if last then S.course = (math.deg(atan2(e - last[1], n - last[2])) + 360) % 360 end
        S.head = S.head % TRACK_MAX + 1
        S.track[S.head] = { e, n }
        S.len = min(S.len + 1, TRACK_MAX)
      end
    end
  end

  -- Betaflight appends "*" to the flight mode while disarmed
  local armed = nil
  -- EdgeTX builds Lua without the string metatable, so fm:find() fails on the
  -- radio with "attempt to index a string value". Call the string library.
  if S.fm then armed = not (string.find(S.fm, "%*$") or S.fm == "WAIT" or string.find(S.fm, "ERR")) end
  if armed and S.armed == false then resetStats() end
  S.armed = armed

  if S.link and armed ~= false then
    ST.flight = ST.flight + dt
    ST.maxDist = max(ST.maxDist, S.dist or 0)
    ST.maxAlt, ST.maxSpd, ST.maxCurr = smax(ST.maxAlt, S.alt), smax(ST.maxSpd, S.gspd), smax(ST.maxCurr, S.curr)
    ST.minCell = smin(ST.minCell, S.cellV)
    if S.rqly and S.rqly > 0 then ST.minLQ = smin(ST.minLQ, S.rqly) end
  end

  if t - S.histT >= HIST_DT then
    S.histT = t
    S.lqHead = S.lqHead % HIST_N + 1
    S.lq[S.lqHead] = S.link and (S.rqly or 0) or 0
    S.lqLen = min(S.lqLen + 1, HIST_N)
  end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local PAGES = { "MAIN", "HORIZON", "GPS", "LINK", "STATS", "STICKS" }
local page = 1

local function timerValue()
  local tm = model.getTimer(0)
  return tm and tm.value or nil
end

--- Inverted title bar: page n/6 + name, flight mode, timer.
local function header()
  lcd.drawFilledRectangle(0, 0, W, 8)
  lcd.drawText(1, 1, page .. " " .. PAGES[page], SMLSIZE + INVERS)
  local fm = S.fm and string.gsub(S.fm, "%*$", "") or (S.link and "--" or "NO LINK")
  lcd.drawText(78 - floor(textW(fm, SMLSIZE) / 2), 1, fm, SMLSIZE + INVERS + (S.link and 0 or BLINK))
  lcd.drawText(W - 1, 1, fmtTime(timerValue()), SMLSIZE + INVERS + RIGHT)
end

local function bar(x, y, w, h, frac)
  lcd.drawRectangle(x, y, w, h)
  local f = floor((w - 2) * clamp(frac or 0, 0, 1))
  if f > 0 then lcd.drawFilledRectangle(x + 1, y + 1, f, h - 2) end
end

local function cellFlags(v) return (v and v <= CELL_WARN) and BLINK or 0 end

local function lostBox()
  if S.link then return end
  lcd.drawFilledRectangle(23, 25, 82, 17, ERASE)
  lcd.drawRectangle(23, 25, 82, 17)
  center(64, 28, "LINK LOST", MIDSIZE + BLINK)
end

local function pageMain()
  -- Cell voltage (left) and LQ (right)
  local vs = S.cellV and string.format("%.2f", S.cellV) or "-.--"
  lcd.drawText(2, 11, vs, DBLSIZE + cellFlags(S.cellV))
  lcd.drawText(4 + textW(vs, DBLSIZE), 17, "V", SMLSIZE)
  bar(2, 29, 58, 5, S.pct and S.pct / 100 or (S.cellV and (S.cellV - 3.3) / 0.9))
  lcd.drawText(2, 36, (S.cells > 0 and (S.cells .. "S ") or "") ..
    (S.volt and string.format("%.1fV", S.volt) or "--V") .. (S.pct and (" " .. int(S.pct) .. "%") or ""), SMLSIZE)

  lcd.drawLine(64, 11, 64, 42, DOTTED, 0)
  local qs = S.link and S.rqly and int(S.rqly) or "--"
  lcd.drawText(68, 11, qs, DBLSIZE + ((S.rqly and S.rqly < LQ_WARN) and BLINK or 0))
  lcd.drawText(70 + textW(qs, DBLSIZE), 17, "%LQ", SMLSIZE)
  bar(68, 29, 58, 5, S.link and S.rqly and S.rqly / 100)
  lcd.drawText(68, 36, S.rssi and (int(S.rssi) .. "dBm") or "--dBm", SMLSIZE)

  -- Footer: four stats
  lcd.drawLine(0, 44, W - 1, 44, SOLID, 0)
  local cells = {
    { "HOME", fmtDist(S.dist) }, { "ALT", S.alt and int(S.alt) or "--" },
    { "SPD", S.gspd and int(S.gspd) or "--" }, { "SAT", S.sats and int(S.sats) or "--" },
  }
  for i, c in ipairs(cells) do
    local cx = (i - 0.5) * 32
    center(cx, 46, c[1], SMLSIZE)
    center(cx, 54, c[2], 0)
  end
  lostBox()
end

local function pageHorizon()
  local top = 9
  local cx, cy = 64, 36
  local roll = math.rad(-(S.roll or 0))
  local hy = cy + clamp(S.pitch or 0, -40, 40) * 1.2
  local slope = math.tan(clamp(roll, -1.4, 1.4))
  -- Ground: vertical spans below the horizon
  for x = 0, W - 1 do
    local y = floor(hy + (x - cx) * slope)
    if y < top then y = top end
    if y < H then lcd.drawLine(x, y, x, H - 1, SOLID, 0) end
  end
  -- Pitch ladder (+-10, +-20): black in sky, white in ground
  local nx, ny = -math.sin(roll), math.cos(roll)
  local dx, dy = math.cos(roll), math.sin(roll)
  for i = -2, 2 do
    if i ~= 0 then
      local d = i * 10 * 1.2
      local ox, oy = cx - nx * d, hy - ny * d
      local x1, y1, x2, y2 = ox - dx * 8, oy - dy * 8, ox + dx * 8, oy + dy * 8
      if min(y1, y2) > top and max(y1, y2) < H then
        lcd.drawLine(floor(x1), floor(y1), floor(x2), floor(y2), SOLID, i < 0 and ERASE or FORCE)
      end
    end
  end
  -- Aircraft symbol: black bars with a white outline, visible on sky and ground
  for _, r in ipairs({ { cx - 26, cy - 1, 16, 3 }, { cx + 10, cy - 1, 16, 3 }, { cx - 1, cy - 1, 3, 3 } }) do
    lcd.drawFilledRectangle(r[1] - 1, r[2] - 1, r[3] + 2, r[4] + 2, ERASE)
    lcd.drawFilledRectangle(r[1], r[2], r[3], r[4])
  end
  -- Readouts
  local function box(x, y, s, right)
    local w = textW(s, SMLSIZE) + 3
    if right then x = x - w end
    lcd.drawFilledRectangle(x, y, w, 8, ERASE)
    lcd.drawText(x + 2, y + 1, s, SMLSIZE)
  end
  box(0, 10, S.gspd and (int(S.gspd) .. "kmh") or "--")
  box(W, 10, S.alt and (int(S.alt) .. "m") or "--", true)
  box(0, 56, S.cellV and string.format("%.2fV", S.cellV) or "-.--V")
  box(W, 56, "LQ " .. (S.link and S.rqly and int(S.rqly) or "--"), true)
  lostBox()
end

local function circle(x, y, r, step)
  local px, py
  for a = 0, 360, step or 15 do
    local qx, qy = x + r * math.sin(math.rad(a)), y - r * math.cos(math.rad(a))
    if px then lcd.drawLine(floor(px), floor(py), floor(qx), floor(qy), SOLID, 0) end
    px, py = qx, qy
  end
end

local RANGES = { 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000 }

local function pageGPS()
  local cx, cy, r = 27, 36, 26
  circle(cx, cy, r)
  lcd.drawPoint(cx, cy)
  lcd.drawText(cx - 1, cy - r + 2, "N", SMLSIZE)
  local range = RANGES[#RANGES]
  for _, s in ipairs(RANGES) do if ST.maxDist * 1.1 <= s then range = s; break end end
  local k = r / range
  if S.home and S.len > 1 then
    local p = trackAt(1)
    for i = 2, S.len do
      local q = trackAt(i)
      lcd.drawLine(floor(cx + p[1] * k), floor(cy - p[2] * k), floor(cx + q[1] * k), floor(cy - q[2] * k), SOLID, 0)
      p = q
    end
    local e, n = enu(S.lat, S.lon)
    local dx, dy = floor(cx + clamp(e * k, -r, r)), floor(cy - clamp(n * k, -r, r))
    lcd.drawFilledRectangle(dx - 2, dy - 2, 5, 5, S.link and 0 or BLINK)
  end
  lcd.drawFilledRectangle(cx - 1, cy - 1, 3, 3)

  local x = 60
  lcd.drawText(x, 10, S.home and "DIST" or "NO HOME", SMLSIZE + (S.home and 0 or BLINK))
  lcd.drawText(x, 17, fmtDist(S.dist), MIDSIZE)
  lcd.drawText(x, 30, "BRG " .. (S.brg and (int(S.brg) .. " " .. compass(S.brg)) or "--"), SMLSIZE)
  lcd.drawText(x, 37, "SAT " .. (S.sats and int(S.sats) or "--") .. "  R " .. fmtDist(range), SMLSIZE)
  local lost = not S.link and S.fix
  lcd.drawText(x, 45, lost and "LAST FIX" or "POS", SMLSIZE + (lost and (INVERS + BLINK) or 0))
  lcd.drawText(x, 52, S.fix and string.format("%.5f", S.fix.lat) or "--", SMLSIZE)
  lcd.drawText(x, 58, S.fix and string.format("%.5f", S.fix.lon) or "--", SMLSIZE)
end

local function pageLink()
  local qs = S.link and S.rqly and int(S.rqly) or "--"
  lcd.drawText(2, 11, qs, DBLSIZE)
  lcd.drawText(4 + textW(qs, DBLSIZE), 17, "%LQ", SMLSIZE)
  local function n(v, suffix) return (S.link and v) and (int(v) .. (suffix or "")) or "--" end
  lcd.drawText(W - 1, 10, "RSS " .. n(S.rssi) .. "/" .. n(S.rssi2), SMLSIZE + RIGHT)
  lcd.drawText(W - 1, 17, "SNR " .. n(S.snr) .. "  ANT " .. ((S.link and S.ant) and int(S.ant + 1) or "-"), SMLSIZE + RIGHT)
  lcd.drawText(W - 1, 24, "PWR " .. n(S.tpwr, "mW"), SMLSIZE + RIGHT)
  lcd.drawText(W - 1, 31, (S.curr and string.format("%.1fA", S.curr) or "--A") .. "  " ..
    (S.capa and (int(S.capa) .. "mAh") or "--mAh"), SMLSIZE + RIGHT)
  -- LQ history: 60 s, 2 px per sample, dotted warn line
  local gx, gy, gh = 4, 39, 24
  lcd.drawRectangle(gx - 1, gy, 122, gh + 1)
  local wy = gy + gh - floor(LQ_WARN / 100 * (gh - 2)) - 1
  lcd.drawLine(gx, wy, gx + 119, wy, DOTTED, 0)
  local px, py
  for i = 1, S.lqLen do
    local v = S.lq[(S.lqHead - S.lqLen + i - 1) % HIST_N + 1]
    local x = gx + 120 - (S.lqLen - i + 1) * 2
    local y = gy + gh - 1 - floor(clamp(v, 0, 100) / 100 * (gh - 2))
    if px then lcd.drawLine(px, py, x, y, SOLID, 0) end
    px, py = x, y
  end
end

local function pageStats()
  local function f(v, pat) return v and string.format(pat, v) or "--" end
  local items = {
    { "FLIGHT", fmtTime(ST.flight) }, { "MAX DIST", fmtDist(ST.maxDist > 0 and ST.maxDist or nil) },
    { "MAX ALT", f(ST.maxAlt, "%.0fm") }, { "MAX SPD", f(ST.maxSpd, "%.0fkmh") },
    { "MIN CELL", f(ST.minCell, "%.2fV") }, { "MIN LQ", f(ST.minLQ, "%.0f%%") },
  }
  for i, it in ipairs(items) do
    local col, row = (i - 1) % 2, floor((i - 1) / 2)
    local x, y = 2 + col * 64, 10 + row * 18
    lcd.drawText(x, y, it[1], SMLSIZE)
    lcd.drawText(x, y + 7, it[2], 0)
  end
  lcd.drawLine(63, 10, 63, 62, DOTTED, 0)
end

local function pageSticks()
  local function n(name) local v = lv(name); return v and clamp(v / 1024, -1, 1) or nil end
  local ail, ele, thr, rud = n("ail"), n("ele"), n("thr"), n("rud")
  local L = STICK_MODE == 1 and { rud, ele } or { rud, thr }
  local Rr = STICK_MODE == 1 and { ail, thr } or { ail, ele }
  local function us(v) return v and int(1500 + v * 500) or "----" end
  local function gimbal(x, y, s, sx, sy)
    lcd.drawRectangle(x, y, s, s)
    local c = floor(s / 2)
    lcd.drawLine(x + c, y + 1, x + c, y + s - 2, DOTTED, 0)
    lcd.drawLine(x + 1, y + c, x + s - 2, y + c, DOTTED, 0)
    if sx and sy then
      lcd.drawFilledRectangle(x + c - 1 + floor(sx * (c - 3)), y + c - 1 - floor(sy * (c - 3)), 3, 3)
    end
  end
  gimbal(2, 10, 36, L[1], L[2])
  gimbal(90, 10, 36, Rr[1], Rr[2])
  lcd.drawText(2, 48, (STICK_MODE == 1 and "E" or "T") .. us(L[2]), SMLSIZE)
  lcd.drawText(2, 56, "R" .. us(L[1]), SMLSIZE)
  lcd.drawText(90, 48, (STICK_MODE == 1 and "T" or "E") .. us(Rr[2]), SMLSIZE)
  lcd.drawText(90, 56, "A" .. us(Rr[1]), SMLSIZE)
  -- AUX CH5-CH8 between the gimbals
  for i = 5, 8 do
    local y = 11 + (i - 5) * 9
    local v = n("ch" .. i)
    lcd.drawText(42, y, tostring(i), SMLSIZE)
    lcd.drawRectangle(47, y, 39, 6)
    if v then lcd.drawFilledRectangle(48, y + 1, floor(37 * (v + 1) / 2), 4) end
  end
end

local DRAW = { pageMain, pageHorizon, pageGPS, pageLink, pageStats, pageSticks }

---------------------------------------------------------------------------
-- Script entry points
---------------------------------------------------------------------------

local function isEvt(ev, name) return _G[name] ~= nil and ev == _G[name] end

local function run(event)
  update()
  if isEvt(event, "EVT_VIRTUAL_NEXT") or isEvt(event, "EVT_ROT_RIGHT") or isEvt(event, "EVT_PLUS_FIRST") then
    page = page % #PAGES + 1
  elseif isEvt(event, "EVT_VIRTUAL_PREV") or isEvt(event, "EVT_ROT_LEFT") or isEvt(event, "EVT_MINUS_FIRST") then
    page = (page - 2) % #PAGES + 1
  elseif isEvt(event, "EVT_VIRTUAL_ENTER_LONG") or isEvt(event, "EVT_ENTER_LONG") then
    if PAGES[page] == "GPS" then resetHome() elseif PAGES[page] == "STATS" then resetStats() end
  end
  lcd.clear()
  header()
  DRAW[page]()
  return 0
end

return { run = run, background = update }
