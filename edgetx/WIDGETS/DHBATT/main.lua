-- DH Battery: DroneHub telemetry widget for EdgeTX (shared code in /SCRIPTS/DHTLM)
local KEY = "dhbatt"

local function core()
  if not DH_CORE then DH_CORE = loadScript("/SCRIPTS/DHTLM/edgetx.lua", "bt")() end
  return DH_CORE
end

return {
  name = "DH Battery",
  options = {},
  create = function(zone, options) return core().create(KEY, zone) end,
  update = function(widget, options) end,
  refresh = function(widget, event, touchState) core().refresh(widget) end,
  background = function(widget) core().background(widget) end,
}
