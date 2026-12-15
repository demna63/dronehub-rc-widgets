"""Render the EdgeTX build (TX16S, 480x272) under Lua 5.2 with a mock EdgeTX API.

Runs the real widget stubs -> edgetx.lua shim -> scripts/dhtlm/main.lua, so the
Lua 5.2 compatibility and the shim are exercised end to end.

Usage: python3 tools/render_edgetx.py <repo_root> <out_dir> [mk2|mk3]
  mk2: TX16S MK1/MK2, 480x272 (default)   mk3: TX16S MK3, 800x480
Requires: pip install lupa cairocffi (and the Roboto font)
"""
import math
import sys
from pathlib import Path

import cairocffi as cairo
from lupa.lua52 import LuaRuntime

SML, MID, DBL, XXL = 0x100, 0x200, 0x300, 0x400
CENTER, RIGHT = 0x1000, 0x2000
FONT_PX = {0: 14, SML: 11, MID: 18, DBL: 27, XXL: 48}
FONT_PX_MK3 = {0: 19, SML: 14, MID: 24, DBL: 38, XXL: 64}
FACE = "Roboto"


class Telemetry:
    def __init__(self):
        self.t, self.link = 0.0, True
        self.home = (41.716137, 44.783107)

    def values(self):
        t = self.t
        a = t / 9.0
        r = 25 + t * 4.2
        e, n = math.cos(a) * r, math.sin(a) * r * 0.8 + t * 1.2
        lat = self.home[0] + n / 6371000 * 180 / math.pi
        lon = self.home[1] + e / (6371000 * math.cos(math.radians(self.home[0]))) * 180 / math.pi
        curr = 14 + 9 * abs(math.sin(t / 4))
        return {
            "RxBt": 24.9 - t * 0.022 - curr * 0.012, "RQly": 100.0 - max(0, t - 60) * 0.5,
            "1RSS": -58.0 - t * 0.12, "2RSS": -66.0, "RSNR": 9.0, "TPWR": 250.0, "ANT": 0.0,
            "Sats": 14.0, "GSpd": 87.4, "Alt": 42.6, "Ptch": math.radians(8.0),
            "Roll": math.radians(-18.0), "Capa": 812.0, "Curr": curr,
            "Hdg": (math.degrees(a) + 90) % 360, "GPS": {"lat": lat, "lon": lon},
            "FM": "ANGLE*" if t < 2 else "ANGLE",
            "ail": 310.0, "ele": -180.0, "thr": -420.0, "rud": 90.0,
            "ch5": 1024.0, "ch6": 0.0, "ch7": -1024.0, "ch8": 512.0,
        }


def main(root, out_dir, model="mk2"):
    global FONT_PX
    if model == "mk3":
        FONT_PX = FONT_PX_MK3
    SW, SH, TOP = (800, 480, 44) if model == "mk3" else (480, 272, 36)
    root, out = Path(root), Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    tel = Telemetry()
    L = LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    st = {"ctx": None, "clock": 0.0}
    names = list(tel.values().keys())

    def color_of(flags):
        c = int(flags) // 65536
        return ((c >> 16) & 255) / 255, ((c >> 8) & 255) / 255, (c & 255) / 255

    def font_of(flags):
        return int(flags) % 65536 & 0x0F00

    def size_text(s, flags=0):
        c = st["ctx"]
        px = FONT_PX[font_of(flags or 0)]
        c.select_font_face(FACE, cairo.FONT_SLANT_NORMAL,
                           cairo.FONT_WEIGHT_BOLD if px >= 18 else cairo.FONT_WEIGHT_NORMAL)
        c.set_font_size(px)
        return int(c.text_extents(str(s))[4]), int(px * 1.2)

    def draw_text(x, y, s, flags=0):
        s = str(s)
        w, _ = size_text(s, flags)
        low = int(flags) % 65536
        if low & CENTER:
            x -= w / 2
        elif low & RIGHT:
            x -= w
        c = st["ctx"]
        c.set_source_rgb(*color_of(flags))
        c.move_to(x, y + FONT_PX[font_of(flags)] * 0.95)
        c.show_text(s)

    def fill_rect(x, y, w, h, flags=0):
        c = st["ctx"]
        c.set_source_rgb(*color_of(flags))
        c.rectangle(x, y, w, h)
        c.fill()

    def draw_line(x1, y1, x2, y2, pattern=0, flags=0):
        c = st["ctx"]
        c.set_source_rgb(*color_of(flags))
        c.set_line_width(1)
        c.move_to(x1 + 0.5, y1 + 0.5)
        c.line_to(x2 + 0.5, y2 + 0.5)
        c.stroke()

    def fill_tri(x1, y1, x2, y2, x3, y3, flags=0):
        c = st["ctx"]
        c.set_source_rgb(*color_of(flags))
        c.move_to(x1, y1)
        c.line_to(x2, y2)
        c.line_to(x3, y3)
        c.close_path()
        c.fill()

    def circle(x, y, r, flags=0, fill=False):
        c = st["ctx"]
        c.set_source_rgb(*color_of(flags))
        c.set_line_width(1)
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill() if fill else c.stroke()

    g.lcd = L.table_from({
        "RGB": lambda r, gg, b: ((r << 16) | (gg << 8) | b) * 65536,
        "sizeText": size_text, "drawText": draw_text, "drawFilledRectangle": fill_rect,
        "drawLine": draw_line, "drawFilledTriangle": fill_tri,
        "drawCircle": lambda x, y, r, f=0: circle(x, y, r, f),
        "drawFilledCircle": lambda x, y, r, f=0: circle(x, y, r, f, True),
    })
    for k, v in {"SMLSIZE": SML, "MIDSIZE": MID, "DBLSIZE": DBL, "XXLSIZE": XXL,
                 "CENTER": CENTER, "RIGHT": RIGHT, "SOLID": 0}.items():
        g[k] = v

    def get_value(id_):
        v = tel.values().get(names[int(id_)])
        if isinstance(v, dict):
            return L.table_from(v)
        if not tel.link and names[int(id_)] in ("RQly", "1RSS"):
            return 0
        return v

    g.getValue = get_value
    g.getFieldInfo = lambda n: (L.table_from({"id": names.index(n), "name": n})
                                if n in names else None)
    g.getRSSI = lambda: 100 if tel.link else 0
    g.getTime = lambda: int(st["clock"] * 100)
    g.model = L.table_from({"getTimer": lambda i: L.table_from({"value": 154})})

    mapping = {"/SCRIPTS/DHTLM/main.lua": root / "scripts/dhtlm/main.lua",
               "/SCRIPTS/DHTLM/edgetx.lua": root / "edgetx/SCRIPTS/DHTLM/edgetx.lua"}
    lua_load = L.eval("function(src, name, env) local f, e if env then f, e = load(src, name, 't', env)"
                      " else f, e = load(src, name, 't') end"
                      " if not f then error(e) end return f end")

    def load_script(path, mode=None, env=None):
        return lua_load(mapping[path].read_text(), "@" + path, env)

    g.loadScript = load_script

    stubs = {}
    for d in sorted((root / "edgetx/WIDGETS").iterdir()):
        stubs[d.name] = lua_load((d / "main.lua").read_text(), "@" + d.name, None)()

    zone = lambda x, y, w, h: L.table_from({"x": x, "y": y, "w": w, "h": h})
    instances = {}

    def inst(name, z):
        key = (name, tuple(z))
        if key not in instances:
            instances[key] = stubs[name]["create"](zone(*z), L.table_from({}))
        return instances[key]

    hw, hh = (SW - 4) // 2, (SH - TOP - 4) // 2
    tw, th = (SW - 6) // 3, (SH - TOP - 4) // 2
    layouts = {
        "grid": [("DHMAIN", (0, TOP, hw, hh)), ("DHHORZ", (hw + 4, TOP, hw, hh)),
                 ("DHGPS", (0, TOP + hh + 4, hw, hh)), ("DHBATT", (hw + 4, TOP + hh + 4, hw, hh))],
        "extra": [(n, (i % 3 * (tw + 3), TOP + i // 3 * (th + 4), tw, th))
                  for i, n in enumerate(["DHLINK", "DHPWR", "DHSTAT", "DHFIND", "DHHDG", "DHTIMER"])],
        "full_main": [("DHMAIN", (0, TOP, SW, SH - TOP))],
        "full_gps": [("DHGPS", (0, TOP, SW, SH - TOP))],
        "full_sticks": [("DHSTICK", (0, TOP, SW, SH - TOP))],
        "full_horizon": [("DHHORZ", (0, TOP, SW, SH - TOP))],
    }

    def tick(seconds):
        for _ in range(int(seconds / 0.06)):
            st["clock"] += 0.06
            tel.t = st["clock"]
            for lay in layouts.values():
                for n, z in lay:
                    stubs[n]["background"](inst(n, z))

    def render(layout, fname):
        surf = cairo.ImageSurface(cairo.FORMAT_RGB24, SW, SH)
        c = cairo.Context(surf)
        st["ctx"] = c
        c.set_source_rgb(0.02, 0.03, 0.05)
        c.paint()
        c.set_source_rgb(0.12, 0.14, 0.18)
        c.rectangle(0, 0, SW, TOP - 4)
        c.fill()
        c.set_source_rgb(0.9, 0.92, 0.95)
        c.select_font_face(FACE)
        c.set_font_size(13)
        c.move_to(8, 21)
        c.show_text(("TX16S MK3" if model == "mk3" else "TX16S") + "  5\" Interceptor")
        for n, z in layouts[layout]:
            c.save()
            c.rectangle(*z)
            c.clip()
            stubs[n]["refresh"](inst(n, z), 0, None)
            c.restore()
        surf.write_to_png(str(out / fname))

    prefix = "tx16s_mk3" if model == "mk3" else "tx16s"
    tick(95)
    for lay in layouts:
        render(lay, f"{prefix}_{lay}.png")
    tel.link = False
    tick(3)
    render("grid", f"{prefix}_grid_linklost.png")
    print("rendered", sorted(p.name for p in out.glob(prefix + "_*.png")))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "mk2")
