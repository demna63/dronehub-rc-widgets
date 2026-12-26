"""Render the 128x64 monochrome telemetry script (edgetx-bw) under Lua 5.2.

Usage: python3 tools/render_bw.py <repo_root> <out_dir>
Produces bw_page1..6.png, bw_linklost.png (5x scaled LCD look) and bw_all.png.
Requires: pip install lupa pillow (DejaVu Sans Mono font)
"""
import math
import sys
from pathlib import Path

from lupa.lua52 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

SML, MID, DBL = 0x100, 0x200, 0x300
INVERS, BLINK, RIGHT = 0x10, 0x20, 0x40
ERASE, FORCE = 0x1, 0x2
FONT_FILE = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
FONTS = {0: 8, SML: 6, MID: 12, DBL: 16}
SCALE = 5

# 3x5 pixel font for SMLSIZE (EdgeTX's small font is a 3x5 glyph in a 4x6 cell)
G35 = {
    "0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111",
    "4": "101101111001001", "5": "111100111001111", "6": "111100111101111", "7": "111001010010010",
    "8": "111101111101111", "9": "111101111001111", "A": "010101111101101", "B": "110101110101110",
    "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
    "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010",
    "K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101",
    "O": "010101101101010", "P": "110101110100100", "Q": "010101101110011", "R": "110101110101101",
    "S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010",
    "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010", "Z": "111001010100111",
    " ": "000000000000000", ".": "000000000000010", "-": "000000111000000", "/": "001001010100100",
    "%": "101001010100101", ":": "000010000010000", "*": "000101010101000", "+": "000010111010000",
    "(": "010100100100010", ")": "010001001001010",
}


def draw35(d, x, y, s, fill):
    for ch in s.upper():
        g = G35.get(ch, G35[" "])
        for i, b in enumerate(g):
            if b == "1":
                d.point((x + i % 3, y + i // 3), fill=fill)
        x += 4


class Tel:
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
        return {
            "RxBt": 22.6, "RQly": 100.0 - max(0, t - 60) * 0.5 - (8 if int(t) % 13 == 0 else 0),
            "1RSS": -69.0, "2RSS": -66.0, "RSNR": 9.0, "TPWR": 250.0, "ANT": 0.0,
            "Sats": 14.0, "GSpd": 87.4, "Alt": 42.6, "Ptch": math.radians(8.0),
            "Roll": math.radians(-18.0), "Capa": 812.0, "Curr": 22.8, "Bat%": 0.0,
            "GPS": {"lat": lat, "lon": lon}, "FM": "ANGLE*" if t < 2 else "ANGLE",
            "ail": 310.0, "ele": -180.0, "thr": -420.0, "rud": 90.0,
            "ch5": 1024.0, "ch6": 0.0, "ch7": -1024.0, "ch8": 512.0,
        }


def main(root, out_dir):
    root, out = Path(root), Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    tel = Tel()
    names = list(tel.values().keys())
    L = LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    fb = {"img": None, "d": None, "clock": 0.0}
    fonts = {k: ImageFont.truetype(FONT_FILE, v) for k, v in FONTS.items()}

    def ink(flags):
        return 0 if int(flags or 0) & ERASE else 1

    def clear():
        fb["img"] = Image.new("1", (128, 64), 0)
        fb["d"] = ImageDraw.Draw(fb["img"])
        fb["d"].fontmode = "1"

    def text(x, y, s, flags=0):
        flags = int(flags or 0)
        s = str(s)
        f = fonts[flags & 0x300]
        small = (flags & 0x300) == SML
        w = len(s) * 4 - 1 if small else int(f.getlength(s))
        if flags & RIGHT:
            x -= w
        h = 7 if small else FONTS[flags & 0x300]
        fg = 1
        if flags & INVERS:
            fb["d"].rectangle([x - 1, y - 1, x + w, y + h - 2], fill=1)
            fg = 0
        if small:
            draw35(fb["d"], x, y, s, fg)
        else:
            fb["d"].text((x, y - 1), s, font=f, fill=fg)

    def fill_rect(x, y, w, h, flags=0):
        if w > 0 and h > 0:
            fb["d"].rectangle([x, y, x + w - 1, y + h - 1], fill=ink(flags))

    def rect(x, y, w, h, flags=0):
        fb["d"].rectangle([x, y, x + w - 1, y + h - 1], outline=ink(flags))

    def line(x1, y1, x2, y2, pattern=0, flags=0):
        if pattern == 1:  # dotted
            n = int(max(abs(x2 - x1), abs(y2 - y1)))
            for i in range(0, n + 1, 2):
                t = i / n if n else 0
                fb["d"].point((x1 + (x2 - x1) * t, y1 + (y2 - y1) * t), fill=ink(flags))
        else:
            fb["d"].line([x1, y1, x2, y2], fill=ink(flags))

    g.lcd = L.table_from({
        "clear": clear, "drawText": text, "drawFilledRectangle": fill_rect,
        "drawRectangle": rect, "drawLine": line,
        "drawPoint": lambda x, y: fb["d"].point((x, y), fill=1),
    })
    for k, v in {"SMLSIZE": SML, "MIDSIZE": MID, "DBLSIZE": DBL, "INVERS": INVERS,
                 "BLINK": BLINK, "RIGHT": RIGHT, "ERASE": ERASE, "FORCE": FORCE,
                 "SOLID": 0, "DOTTED": 1, "EVT_VIRTUAL_NEXT": 100}.items():
        g[k] = v

    def get_value(id_):
        n = names[int(id_)]
        v = tel.values().get(n)
        return L.table_from(v) if isinstance(v, dict) else v

    g.getValue = get_value
    g.getFieldInfo = lambda n: L.table_from({"id": names.index(n)}) if n in names else None
    g.getRSSI = lambda: 100 if tel.link else 0
    g.getTime = lambda: int(fb["clock"] * 100)
    g.model = L.table_from({"getTimer": lambda i: L.table_from({"value": 154})})

    src = (root / "edgetx-bw/SCRIPTS/TELEMETRY/dhub.lua").read_text()
    script = L.execute(src)

    def tick(sec):
        for _ in range(int(sec / 0.1)):
            fb["clock"] += 0.1
            tel.t = fb["clock"]
            script["background"]()

    def save(name):
        img = fb["img"]
        lcd = Image.new("RGB", (128 * SCALE, 64 * SCALE), (172, 186, 168))
        px = img.load()
        d = ImageDraw.Draw(lcd)
        for y in range(64):
            for x in range(128):
                if px[x, y]:
                    d.rectangle([x * SCALE, y * SCALE, x * SCALE + SCALE - 2, y * SCALE + SCALE - 2],
                                fill=(28, 34, 40))
        frame = Image.new("RGB", (128 * SCALE + 40, 64 * SCALE + 40), (24, 26, 30))
        frame.paste(lcd, (20, 20))
        frame.save(out / name)

    tick(95)
    for p in range(6):
        script["run"](0)
        save(f"bw_page{p + 1}.png")
        script["run"](100)  # next page
    tel.link = False
    tick(3)
    script["run"](0)
    save("bw_linklost.png")

    # Contact sheet for the README: two columns, link-lost screen last.
    shots = [Image.open(out / f"bw_page{i}.png") for i in range(1, 7)]
    shots.append(Image.open(out / "bw_linklost.png"))
    w, h = shots[0].size
    sheet = Image.new("RGB", (w * 2, h * ((len(shots) + 1) // 2)), (24, 26, 30))
    for i, shot in enumerate(shots):
        sheet.paste(shot, (i % 2 * w, i // 2 * h))
    sheet.save(out / "bw_all.png")
    print("rendered", sorted(x.name for x in out.glob("bw_*.png")))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
