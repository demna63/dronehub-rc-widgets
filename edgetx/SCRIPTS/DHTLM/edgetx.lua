--[[
  DroneHub widgets on EdgeTX (RadioMaster TX16S MK1/MK2 480x272, MK3 800x480)

  Runs the same widget code as the ETHOS version (SCRIPTS/DHTLM/main.lua)
  through a thin ETHOS-API shim, so both radios share one source of truth.

  Each WIDGETS/DH*/main.lua stub calls:
    create(key, zone), refresh(widget), background(widget)
]]

local ROOT = "/SCRIPTS/DHTLM/"
local RL, RM = lcd, model                 -- real EdgeTX lcd / model APIs

---------------------------------------------------------------------------
-- Drawing shim: ETHOS lcd.* on top of EdgeTX lcd.*
---------------------------------------------------------------------------

local zx, zy, zw, zh = 0, 0, 480, 272    -- current zone (set per paint)
local col, fnt = 0, 0                     -- current colour flag and font flag
local floor = math.floor

local function I(v) return floor(v + 0.5) end

--- Scanline fallback when the firmware has no lcd.drawFilledTriangle.
local function fillTriScan(x1, y1, x2, y2, x3, y3, c)
  if y1 > y2 then x1, y1, x2, y2 = x2, y2, x1, y1 end
  if y1 > y3 then x1, y1, x3, y3 = x3, y3, x1, y1 end
  if y2 > y3 then x2, y2, x3, y3 = x3, y3, x2, y2 end
  local function edge(xa, ya, xb, yb, y)
    if yb == ya then return xa end
    return xa + (xb - xa) * (y - ya) / (yb - ya)
  end
  for y = y1, y3 do
    local a = edge(x1, y1, x3, y3, y)
    local b = (y < y2) and edge(x1, y1, x2, y2, y) or edge(x2, y2, x3, y3, y)
    if a > b then a, b = b, a end
    RL.drawFilledRectangle(I(a), y, I(b - a) + 1, 1, c)
  end
end

local shimLcd = {
  RGB = RL.RGB,
  color = function(c) col = c end,
  font = function(f) fnt = f end,
  getWindowSize = function() return zw, zh end,
  invalidate = function() end,
  getTextSize = function(s)
    if RL.sizeText then return RL.sizeText(s, fnt) end
    local h = ({ [SMLSIZE] = 12, [MIDSIZE] = 18, [DBLSIZE] = 26 })[fnt] or 15
    return #tostring(s) * floor(h * 0.55), h
  end,
  drawText = function(x, y, s, flags)
    RL.drawText(zx + x, zy + y, s, (flags or 0) + fnt + col)
  end,
  drawFilledRectangle = function(x, y, w, h)
    if w > 0 and h > 0 then RL.drawFilledRectangle(zx + x, zy + y, w, h, col) end
  end,
  drawLine = function(x1, y1, x2, y2)
    RL.drawLine(zx + x1, zy + y1, zx + x2, zy + y2, SOLID, col)
  end,
  drawFilledTriangle = function(x1, y1, x2, y2, x3, y3)
    if RL.drawFilledTriangle then
      RL.drawFilledTriangle(zx + x1, zy + y1, zx + x2, zy + y2, zx + x3, zy + y3, col)
    else
      fillTriScan(zx + x1, zy + y1, zx + x2, zy + y2, zx + x3, zy + y3, col)
    end
  end,
  drawCircle = function(x, y, r) RL.drawCircle(zx + x, zy + y, r, col) end,
  drawFilledCircle = function(x, y, r) RL.drawFilledCircle(zx + x, zy + y, r, col) end,
}

---------------------------------------------------------------------------
-- Source shim: ETHOS system.getSource on top of getFieldInfo / getValue
---------------------------------------------------------------------------

local OPT_LAT, OPT_LON, UNIT_RAD = 1, 2, 1001
local RADIAN_SOURCES = { Ptch = true, Roll = true, Yaw = true }
local LOCAL_SOURCES = {}                  -- sticks and channels: always valid

local function telemetryAlive()
  return getRSSI == nil or (getRSSI() or 0) > 0
end

local function makeSource(id, name, member)
  local local_ = LOCAL_SOURCES[name] or false
  return {
    value = function()
      local v = getValue(id)
      if member then
        if type(v) ~= "table" then return nil end
        return member == OPT_LAT and v.lat or v.lon
      end
      if type(v) == "string" then return nil end
      return v
    end,
    stringValue = function()
      local v = getValue(id)
      if type(v) == "string" and v ~= "" then return v end
      return nil
    end,
    state = function() return local_ or telemetryAlive() end,
    unit = function() return RADIAN_SOURCES[name] and UNIT_RAD or 0 end,
  }
end

--- Resolve an ETHOS source name to an EdgeTX field (exact, then lower case).
local function resolve(name)
  local info = getFieldInfo(name)
  if not info then
    local lower = string.lower(name)
    info = getFieldInfo(lower)
    if info then name = lower end
  end
  if not info then return nil end
  -- EdgeTX removes the Lua string metatable, so string methods via ':'
  -- are unavailable. Use the string library directly.
  if string.match(name, "^ch%d+$") or ({ ail = 1, ele = 1, thr = 1, rud = 1 })[name] then
    LOCAL_SOURCES[name] = true
  end
  return info.id, name
end

local defs = {}

local shimSystem = {
  getSource = function(arg)
    local name, member = arg, nil
    if type(arg) == "table" then name, member = arg.name, arg.options end
    local id, resolved = resolve(name)
    if not id then return nil end
    return makeSource(id, resolved, member)
  end,
  registerWidget = function(d) defs[d.key] = d end,
}

local shimModel = {
  getTimer = function(i)
    return { value = function()
      local t = RM.getTimer(i)
      return t and t.value or nil
    end }
  end,
}

local shimForm = { addLine = function() end, addTextButton = function() end }
local shimOs = { clock = function() return getTime() / 100 end }

---------------------------------------------------------------------------
-- Load the shared widget code inside the shim environment
---------------------------------------------------------------------------

local env = setmetatable({
  lcd = shimLcd, system = shimSystem, model = shimModel, form = shimForm, os = shimOs,
  DH_PLATFORM = "edgetx",
  TEXT_CENTERED = CENTER, TEXT_RIGHT = RIGHT,
  FONT_XS = SMLSIZE, FONT_S = SMLSIZE, FONT_STD = 0, FONT_L = MIDSIZE,
  FONT_XL = DBLSIZE, FONT_XXL = DBLSIZE,
  OPTION_LATITUDE = OPT_LAT, OPTION_LONGITUDE = OPT_LON, UNIT_RADIAN = UNIT_RAD,
}, { __index = _G })
env._G = env

-- EdgeTX 2.12.6's loadScript() saves the env stack index and then calls
-- lua_settop(L, 0) before restoring it. The invalid index resolves to nil,
-- so the chunk's _ENV upvalue becomes nil and any global lookup in main.lua
-- fails with "attempt to index a nil value (upvalue '_ENV')". Do not pass
-- a third argument until that firmware bug is fixed. Instead, install the
-- shim names in this widget script's own global table. Keep _G itself
-- pointing at the real global table because main.lua uses _G[name] to
-- resolve FONT_* names.
for k, v in pairs(env) do
  if k ~= "_G" then _G[k] = v end
end

local chunk, err = loadScript(ROOT .. "main.lua", "bt")
if not chunk then
  error("DroneHub: could not load " .. ROOT .. "main.lua: " .. tostring(err))
end
chunk().init()

---------------------------------------------------------------------------
-- Widget entry points
---------------------------------------------------------------------------

local M = {}

function M.create(key, zone)
  local d = defs[key]
  local w = d.create()
  w.key, w.zone = key, zone
  return w
end

local function tick(w)
  defs[w.key].wakeup(w)
end

function M.background(w) tick(w) end

function M.refresh(w)
  tick(w)
  local z = w.zone
  zx, zy, zw, zh = z.x, z.y, z.w, z.h
  col, fnt = 0, 0
  defs[w.key].paint(w)
end

return M
