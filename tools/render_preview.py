"""Render DH widgets by running main.lua against a mock ETHOS lcd/system API.

Usage: python3 tools/render_preview.py scripts/dhtlm/main.lua preview
Requires: pip install lupa cairocffi (and the Roboto font)
Produces screen_flying.png and screen_linklost.png (800x480, X20S layout).
"""
import math
import sys
from pathlib import Path

import cairocffi as cairo
import lupa

FONTS = {"FONT_XS": 13, "FONT_S": 15, "FONT_STD": 18, "FONT_L": 23, "FONT_XL": 30, "FONT_XXL": 44}
FACE = "Roboto"


class Telemetry:
    """Scripted flight: lat/lon spiral out from a home point, then link loss."""

    def __init__(self):
        self.t = 0.0
        self.link = True
        self.home = (41.716137, 44.783107)

    def values(self):
        t = self.t
        a = t / 9.0
        r = 25 + t * 4.2
        e, n = math.cos(a) * r, math.sin(a) * r * 0.8 + t * 1.2
        lat = self.home[0] + n / 6371000 * 180 / math.pi
        lon = self.home[1] + e / (6371000 * math.cos(math.radians(self.home[0]))) * 180 / math.pi
        v = {
            "RxBt": 23.16 - t * 0.004, "RQly": 100.0 if self.link else 0.0, "1RSS": -61.0,
            "Sats": 14.0, "GSpd": 87.4, "Alt": 42.6, "Ptch": math.radians(8.0),
            "Roll": math.radians(-18.0), "Capa": 812.0, "Bat%": 0.0,
            "LAT": lat, "LON": lon,
            "2RSS": -66.0 + 3 * math.sin(t / 3), "RSNR": 9.0, "TPWR": 250.0, "ANT": 0.0,
            "Curr": 14 + 9 * abs(math.sin(t / 4)), "Hdg": (math.degrees(a) + 90) % 360,
        }
        v.update({"Aileron": 310.0, "Elevator": -180.0, "Throttle": -420.0, "Rudder": 90.0,
                  "CH5": 1024.0, "CH6": 0.0, "CH7": -1024.0, "CH8": 512.0})
        v["1RSS"] = -58.0 - t * 0.12 + 2 * math.sin(t / 2)
        v["RxBt"] = 24.9 - t * 0.022 - v["Curr"] * 0.012
        v["RQly"] = (100.0 - max(0, t - 60) * 0.5 - (6 if int(t) % 17 == 0 else 0)) if self.link else 0.0
        return v


def main(lua_path, out_dir):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    tel = Telemetry()
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    state = {"ctx": None, "w": 0, "h": 0, "widgets": []}

    def ctx():
        return state["ctx"]

    def rgb(r, gg, b):
        return (r << 16) | (gg << 8) | b

    cur = {"col": (1, 1, 1), "font": 18}

    def color(c):
        cur["col"] = (((c >> 16) & 255) / 255, ((c >> 8) & 255) / 255, (c & 255) / 255)
        ctx().set_source_rgb(*cur["col"])

    def set_font(f):
        cur["font"] = f

    def apply_font():
        size = cur["font"]
        weight = cairo.FONT_WEIGHT_BOLD if size >= 23 else cairo.FONT_WEIGHT_NORMAL
        ctx().select_font_face(FACE, cairo.FONT_SLANT_NORMAL, weight)
        ctx().set_font_size(size)

    def text_size(s):
        apply_font()
        ext = ctx().text_extents(str(s))
        return int(ext[4]), int(cur["font"] * 1.2)

    def draw_text(x, y, s, flags=0):
        s = str(s)
        w, _ = text_size(s)
        if flags == 1:
            x -= w / 2
        elif flags == 2:
            x -= w
        c = ctx()
        c.set_source_rgb(*cur["col"])
        c.move_to(x, y + cur["font"] * 0.95)
        c.show_text(s)

    def fill_rect(x, y, w, h):
        ctx().rectangle(x, y, w, h)
        ctx().fill()

    def draw_line(x1, y1, x2, y2):
        c = ctx()
        c.set_line_width(1)
        c.move_to(x1 + 0.5, y1 + 0.5)
        c.line_to(x2 + 0.5, y2 + 0.5)
        c.stroke()

    def fill_tri(x1, y1, x2, y2, x3, y3):
        c = ctx()
        c.move_to(x1, y1)
        c.line_to(x2, y2)
        c.line_to(x3, y3)
        c.close_path()
        c.fill()

    def circle(x, y, r):
        c = ctx()
        c.set_line_width(1)
        c.arc(x, y, r, 0, 2 * math.pi)
        c.stroke()

    def fcircle(x, y, r):
        c = ctx()
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()

    lcd = L.table_from({
        "RGB": rgb, "color": color, "font": set_font, "getTextSize": text_size,
        "drawText": draw_text, "drawFilledRectangle": fill_rect, "drawLine": draw_line,
        "drawFilledTriangle": fill_tri, "drawCircle": circle, "drawFilledCircle": fcircle,
        "getWindowSize": lambda: (state["w"], state["h"]), "invalidate": lambda: None,
    })
    g.lcd = lcd
    for k, v in FONTS.items():
        g[k] = v
    g.TEXT_CENTERED, g.TEXT_RIGHT = 1, 2
    g.OPTION_LATITUDE, g.OPTION_LONGITUDE = 101, 102
    g.UNIT_RADIAN = 7

    make_src = L.eval("""
      function(name, getter, unit)
        return { value = function(self) return getter(name) end,
                 state = function(self) return true end,
                 unit = function(self) return unit end,
                 stringValue = function(self) return nil end }
      end""")
    known = set(tel.values().keys()) - {"LAT", "LON"}

    def getter(name):
        return tel.values().get(name)

    def get_source(arg):
        if isinstance(arg, str):
            if arg in known:
                return make_src(arg, getter, 7 if arg in ("Ptch", "Roll") else 0)
            if arg == "FM":
                return L.eval("{ value=function() return 0 end, state=function() return true end,"
                              " stringValue=function() return __fm() end }")
            return None
        opt = arg["options"]
        return make_src("LAT" if opt == 101 else "LON", getter, 0)

    g.system = L.table_from({
        "getSource": get_source,
        "registerWidget": lambda d: state["widgets"].append(d),
    })
    g.model = L.table_from({"getTimer": lambda i: L.eval("{ value = function() return 154 end }")})
    clock = {"t": 0.0}
    L.execute("os.clock = function() return __clk() end")
    g.__clk = lambda: clock["t"]
    g.__fm = lambda: "ANGLE*" if clock["t"] < 2 else "ANGLE"

    module = L.execute(Path(lua_path).read_text())
    module["init"]()
    widgets = {d["key"]: d for d in state["widgets"]}

    def tick(seconds):
        steps = int(seconds / 0.06)
        for _ in range(steps):
            clock["t"] += 0.06
            tel.t = clock["t"]
            for d in widgets.values():
                d["wakeup"](d["create"]())

    def render(name, layout="main"):
        surf = cairo.ImageSurface(cairo.FORMAT_RGB24, 800, 480)
        c = cairo.Context(surf)
        c.set_source_rgb(0.02, 0.03, 0.05)
        c.paint()
        c.set_source_rgb(0.1, 0.12, 0.16)
        c.rectangle(0, 0, 800, 36)
        c.fill()
        c.set_source_rgb(0.92, 0.94, 0.96)
        c.select_font_face(FACE)
        c.set_font_size(17)
        c.move_to(12, 24)
        c.show_text("5\" Interceptor")
        c.set_source_rgb(0.55, 0.6, 0.68)
        c.set_font_size(14)
        c.move_to(668, 24)
        c.show_text("ELRS   7.9V   14:32")
        gap, top = 4, 36
        w, h = (800 - gap * 3) // 2, (480 - top - gap * 3) // 2
        if layout == "main":
            slots = [("dhmain", gap, top + gap), ("dhhor", gap * 2 + w, top + gap),
                     ("dhgps", gap, top + gap * 2 + h), ("dhbatt", gap * 2 + w, top + gap * 2 + h)]
        elif layout == "sticks":
            slots = [("dhstk", gap, top + gap, 800 - 2 * gap, 480 - top - 2 * gap)]
        elif layout == "sticks_half":
            slots = [("dhstk", gap, top + gap), ("dhmain", gap * 2 + w, top + gap),
                     ("dhtmr", gap, top + gap * 2 + h), ("dhlink", gap * 2 + w, top + gap * 2 + h)]
        else:
            keys = ["dhlink", "dhpwr", "dhstat", "dhfind", "dhhdg", "dhtmr"]
            w = (800 - gap * 4) // 3
            slots = [(k, gap + (i % 3) * (w + gap), top + gap + (i // 3) * (h + gap))
                     for i, k in enumerate(keys)]
        for slot in slots:
            key, ox, oy = slot[:3]
            sw, sh = (slot[3], slot[4]) if len(slot) == 5 else (w, h)
            c.save()
            c.rectangle(ox, oy, sw, sh)
            c.clip()
            c.translate(ox, oy)
            state["ctx"], state["w"], state["h"] = c, sw, sh
            widgets[key]["paint"](widgets[key]["create"]())
            c.restore()
        surf.write_to_png(str(out / name))

    tick(95)
    render("screen_flying.png")
    render("screen_extra.png", "extra")
    render("screen_sticks.png", "sticks")
    render("screen_sticks_half.png", "sticks_half")
    tel.link = False
    tick(3)
    render("screen_linklost.png")
    render("screen_extra_linklost.png", "extra")
    print("rendered", sorted(p.name for p in out.glob("*.png")))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
