"""Draws the fight interface: a badge for every buff, the promotions' marks and mats, the announcer and the towel.
python3 tools/art/hud_art.py    (needs pillow and numpy)"""
import json, math, os, re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
UI = os.path.join(ROOT, "assets", "ui")
INK, GOLD, CREAM, RED = "#1B1512", "#FFC65C", "#FFF3DC", "#B3241A"

# ---- badges. 24 x 24, F is the icon's colour and K cuts back to the badge
def gear():
    p = []
    for i in range(8):
        a = i * math.pi / 4
        for da, r in ((-.24, 7.4), (-.17, 10.6), (.17, 10.6), (.24, 7.4)):
            p.append(f"{12 + r * math.cos(a + da):.1f} {12 + r * math.sin(a + da):.1f}")
    return "M" + "L".join(p) + "Z"
def flake():
    arm = '<path d="M12 12V2.2M12 5.6L9.4 3.4M12 5.6L14.6 3.4M12 8.6L9.9 6.9M12 8.6L14.1 6.9"/>'
    return '<g stroke="F" stroke-width="1.9" stroke-linecap="round" fill="none">' + "".join(f'<g transform="rotate({i * 60} 12 12)">{arm}</g>' for i in range(6)) + "</g>"
def spiral():
    p = []
    for i in range(61):
        a, r = i / 60 * math.pi * 5, .6 + 9.4 * i / 60
        p.append(f"{12 + r * math.cos(a):.1f} {12 + r * math.sin(a):.1f}")
    return "M" + "L".join(p)
S = 'stroke="F" fill="none" stroke-linecap="round" stroke-linejoin="round"'
ICONS = {
"battle_tested":'<path fill="F" d="M4 9.5Q4 7 6.2 7H7.4Q7.6 5 9.6 5T12 6.2Q12.6 4.8 14.2 5T16.2 6.8Q20 6.4 20.4 9.6V14Q20.4 17.4 17.6 18.4V21.5H7.6V18.4Q4 16.6 4 13Z"/><path stroke="K" stroke-width="1.5" fill="none" stroke-linecap="round" d="M8 7.6V11.4M12 6.8V11.4M16.2 7.4V11.4M4.6 12.6H13.4Q15.4 12.8 15.2 14.6T12.8 16H11"/>',
"strong_hips":f'<g {S} stroke-width="2.6"><circle cx="12" cy="4.6" r="2.2" stroke-width="2.2"/><path d="M12 7V21M7.6 10.4H16.4M3.4 13.4Q4.4 20.6 12 21Q19.6 20.6 20.6 13.4"/></g><path fill="F" d="M1.4 15.6L3.6 10.8L6.8 14.8ZM22.6 15.6L20.4 10.8L17.2 14.8Z"/>',
"slick":f'<path {S} stroke-width="3.6" d="M4 20.4H14.4Q18.6 20 18.6 16.8T14.4 13.2H9.6Q5.6 12.8 5.6 9.4T9.6 5.4H15"/><path fill="F" d="M13.6 2.4H18Q22 3 22 5.6T18 8.6H13.6Z"/><circle cx="18" cy="4.8" r="1" fill="K"/>',
"long_range":'<path fill="F" d="M1 12L7 6.6V10.4H17V6.6L23 12L17 17.4V13.6H7V17.4Z"/><path fill="F" d="M10.8 2.4H13.2V7.8H10.8ZM10.8 16.2H13.2V21.6H10.8Z"/>',
"deep_tank":'<path fill="F" d="M7 10Q7 6.4 12 6.4T17 10V20.4Q17 22.4 15 22.4H9Q7 22.4 7 20.4Z"/><path fill="F" d="M10.4 3.2H13.6V7H10.4ZM6.6 1.6H17.4V4H6.6Z"/><path fill="K" d="M9.2 11.6H14.8V13.2H9.2ZM9.2 14.8H14.8V16.4H9.2ZM9.2 18H14.8V19.6H9.2Z"/>',
"homework":'<path fill="F" d="M11.2 6Q7.4 3.4 1.8 4.4V18.8Q7.4 17.8 11.2 20.6ZM12.8 6Q16.6 3.4 22.2 4.4V18.8Q16.6 17.8 12.8 20.6Z"/><path stroke="K" stroke-width="1.4" stroke-linecap="round" d="M4.4 8.4Q7 8.2 8.8 9.4M4.4 12Q7 11.8 8.8 13M19.6 8.4Q17 8.2 15.2 9.4M19.6 12Q17 11.8 15.2 13" fill="none"/>',
"clear_head":'<path fill="F" d="M5.6 22.4V17.2Q2.8 14.6 2.8 10.6Q3.2 2.6 11.4 2.2Q18.8 2.4 19.6 9.4L21.8 13.4Q21.8 14.4 19.8 14.4V17.2Q19.6 19 17.6 19H15V22.4Z"/><path fill="K" d="M11.2 5L12.6 8.9L16.5 10.3L12.6 11.7L11.2 15.6L9.8 11.7L5.9 10.3L9.8 8.9Z"/>',
"razor_sharp":'<g transform="rotate(-38 12 12)"><path fill="F" d="M3.4 6.6H20.6V8.6H22.6V15.4H20.6V17.4H3.4V15.4H1.4V8.6H3.4Z"/><path fill="K" d="M5 11.1H8.4A1.8 1.8 0 0 1 11 10.4V9H13V10.4A1.8 1.8 0 0 1 15.6 11.1H19V12.9H15.6A1.8 1.8 0 0 1 13 13.6V15H11V13.6A1.8 1.8 0 0 1 8.4 12.9H5Z"/></g>',
"believer":'<path fill="F" d="M12 21.4L3 12.4Q.8 9.6 2.2 6.4Q4 3 7.6 3.2Q10.6 3.4 12 6.4Q13.4 3.4 16.4 3.2Q20 3 21.8 6.4Q23.2 9.6 21 12.4Z"/>',
"rusty":f'<path fill="F" d="{gear()}"/><circle cx="12" cy="12" r="3" fill="K"/><path fill="K" d="M13.6 9.6L16.4 7.4L16 5.2L19.4 .6L22.4 3.6L18 6.6L18.2 8.6L14.8 11.4Z"/>',
"drained":f'<path {S} stroke-width="2.2" d="M3 7H18.6V17H3Z"/><path fill="F" d="M20.2 10H22.6V14H20.2ZM5.2 9.2H7.8V14.8H5.2Z"/>',
"banged_up":'<g fill="F"><g transform="rotate(-45 12 12)"><path d="M3 9.9H9.6L8.2 12L10 14.1H3Z"/><circle cx="2.6" cy="9.6" r="2.7"/><circle cx="2.6" cy="14.4" r="2.7"/><path d="M21 9.9H13.4L12 12L13.8 14.1H21Z"/><circle cx="21.4" cy="9.6" r="2.7"/><circle cx="21.4" cy="14.4" r="2.7"/></g></g>',
"distracted":f'<path {S} stroke-width="2.4" d="{spiral()}"/>',
"read_him":'<path fill="F" d="M.8 12Q5.4 4.8 12 4.8T23.2 12Q18.6 19.2 12 19.2T.8 12Z"/><circle cx="12" cy="12" r="4.8" fill="K"/><circle cx="12" cy="12" r="2.3" fill="F"/>',
"counter_timing":'<path fill="F" d="M9 1.4H15V3.8H13.2V5.4H10.8V3.8H9ZM18.6 4.6L20.8 6.8L19 8.6L16.8 6.4Z"/><circle cx="12" cy="13.8" r="8.8" fill="F"/><circle cx="12" cy="13.8" r="6" fill="K"/><path fill="F" d="M12 13.8V7.8A6 6 0 0 1 18 13.8Z"/>',
"check_the_kick":'<path fill="F" d="M12 1.4L21.4 4.6Q21.8 16 12 22.6Q2.2 16 2.6 4.6Z"/><path fill="K" d="M8.6 5.8H12.6V12.6L16.8 14.4Q17.4 16.6 15.2 16.6H8.6Z"/>',
"wall_walker":f'<g {S} stroke-width="1.7"><path d="M2 7L7 2M2 15L9 8M2 23L9 16M2 9L9 16M2 17L7.4 22.4M3 2L9 8"/></g><path fill="F" d="M16.4 2L22.8 9.6H18.6V22H14.2V9.6H10Z"/>',
"second_wind":f'<g {S} stroke-width="2.6"><path d="M2 9.4H14.4Q17.6 9.2 17.6 6.4T14.8 3.6T12.2 5.8M2 13.6H19Q22 13.8 22 16.6T19.2 19.4T16.8 17.4M2 17.8H10.4Q12.8 18 12.8 20T10.6 21.8"/></g>',
"dig_deep":f'<g transform="rotate(45 12 12)"><path {S} stroke-width="2.2" d="M8.6 .4H15.4M12 .4V12"/><path fill="F" d="M7 11.4H17V17Q16.4 21.4 12 24.4Q7.6 21.4 7 17Z"/></g>',
"fired_up":'<path fill="F" d="M12.6 1Q13 5.6 16.6 8.8Q20.4 12.4 19.8 16.2Q18.8 22.4 12 22.8Q5.2 22.4 4.2 16.4Q3.8 12 7.6 8.8Q7.8 11 9.4 12Q9 5.4 12.6 1Z"/><path fill="K" d="M12.2 12.6Q15.8 15.6 15.2 18Q14.6 20.4 12 20.4T8.8 18Q8.6 15.8 12.2 12.6Z"/>',
"patched_up":'<g transform="rotate(-45 12 12)"><rect x=".6" y="7.4" width="22.8" height="9.2" rx="4.6" fill="F"/><rect x="8" y="7.4" width="8" height="9.2" fill="K"/><rect x="9.2" y="7.4" width="5.6" height="9.2" fill="F"/><g fill="K"><circle cx="10.9" cy="10.6" r=".8"/><circle cx="13.1" cy="10.6" r=".8"/><circle cx="10.9" cy="13.4" r=".8"/><circle cx="13.1" cy="13.4" r=".8"/></g></g>',
"ice_cold":flake(),
"mixed_messages":'<path fill="F" d="M1.4 2.6H14V11.4H7.4L4.2 14.6V11.4H1.4Z"/><path fill="F" stroke="K" stroke-width="1.4" d="M9.4 9H23V18.4H20.2V22.4L16 18.4H9.4Z"/><path stroke="K" stroke-width="1.8" stroke-linecap="round" d="M13.8 11.5L18.4 16M18.4 11.5L13.8 16"/>',
}

def octagon(r):
    return " ".join(f"{24 + r * math.cos(math.pi / 8 + i * math.pi / 4):.2f},{24 + r * math.sin(math.pi / 8 + i * math.pi / 4):.2f}" for i in range(8))

def badges():
    """Good ones are round and gold, bad ones red and eight-sided. The game draws the rim, because on some it runs down."""
    buffs = json.load(open(os.path.join(ROOT, "data", "buffs.json")))
    assert set(buffs) == set(ICONS), set(buffs) ^ set(ICONS)
    for k, b in buffs.items():
        bg, fg = (INK, GOLD) if b["good"] else (RED, CREAM)
        icon = ICONS[k].replace('"F"', f'"{fg}"').replace('"K"', f'"{bg}"')
        disc = f'<circle cx="24" cy="24" r="22.5" fill="{bg}"/>' if b["good"] else f'<polygon points="{octagon(23.5)}" fill="{bg}"/>'
        save(f"buffs/{k}", 48, f'{disc}<g transform="translate(11.4 11.4) scale(1.05)">{icon}</g>')

def save(name, size, body):
    with open(os.path.join(UI, name + ".svg"), "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">{body}</svg>\n')

# ---- promotions. Drawn in ink on the promotion's own colour, 44 x 44
MARKS = {
    "county": '<path d="M22 6L36 11V22Q36 33 22 39Q8 33 8 22V11Z" fill="none" stroke="#1B1512" stroke-width="3.4"/><path d="M14 24L22 15L30 24V31H25V26H19V31H14Z" fill="#1B1512"/>',
    "ironworks": '<path d="M8 13H36V18Q29 18 27 23V26H31V31H13V26H17V23Q9 22 8 13Z" fill="#1B1512"/>',
    "northline": '<path d="M22 4L25.4 18.6L40 22L25.4 25.4L22 40L18.6 25.4L4 22L18.6 18.6Z" fill="#12322D"/><path d="M22 4L25.4 18.6L22 22ZM40 22L25.4 25.4L22 22ZM22 40L18.6 25.4L22 22ZM4 22L18.6 18.6L22 22Z" fill="#8FD6BE" fill-opacity=".45"/>',
    "meridian": '<g fill="none" stroke="#17181C" stroke-width="2.8"><circle cx="22" cy="22" r="15"/><path d="M22 7Q33 22 22 37M22 7Q11 22 22 37M7.6 17.5H36.4M7.6 26.5H36.4"/></g>',
}

ANNOUNCER = '''<defs><clipPath id="f"><circle cx="48" cy="48" r="43"/></clipPath></defs><circle cx="48" cy="48" r="46.5" fill="#1B1512"/><g clip-path="url(#f)">
<rect width="96" height="96" fill="#D98A2B"/><path d="M8 96Q10 74 34 70H62Q86 74 88 96Z" fill="#1B1512"/><path d="M36 70L48 90L60 70L54 64H42Z" fill="#FFF3DC"/><path d="M45 76H51L54 96H42Z" fill="#D8362A"/>
<path d="M39 56H57V70L48 77L39 70Z" fill="#B87848"/><path d="M30 34Q30 16 48 16T66 34V46Q65 64 48 66Q31 64 30 46Z" fill="#D99A66"/><path d="M28 38Q24 12 48 11Q72 12 68 38Q65 28 58 27Q44 30 36 26Q31 30 28 38Z" fill="#3A241A"/>
<path d="M36 38Q40 35 44 38M52 38Q56 35 60 38" stroke="#1B1512" stroke-width="2.6" fill="none" stroke-linecap="round"/><circle cx="40.5" cy="42" r="2" fill="#1B1512"/><circle cx="55.5" cy="42" r="2" fill="#1B1512"/>
MOUTH<path d="M26 40Q24 7 48 7T70 40" stroke="#1B1512" stroke-width="4" fill="none"/><rect x="21" y="35" width="11" height="17" rx="5" fill="#D8362A" stroke="#1B1512" stroke-width="2.5"/><rect x="64" y="35" width="11" height="17" rx="5" fill="#D8362A" stroke="#1B1512" stroke-width="2.5"/>
<path d="M69 52Q68 63 58 62" stroke="#1B1512" stroke-width="3" fill="none"/><circle cx="57" cy="62" r="4" fill="#1B1512"/></g>'''
OPEN = '<path d="M40 51H56Q55 60 48 60T40 51Z" fill="#1B1512"/><path d="M42 51H54V53.6H42Z" fill="#FFF3DC"/>\n'
SHUT = '<path d="M42 54Q48 57 54 54" stroke="#1B1512" stroke-width="2.6" fill="none" stroke-linecap="round"/>\n'
TOWEL = '''<circle cx="29" cy="29" r="29" fill="#1B1512"/><path d="M9 18Q29 21.5 49 18" stroke="#D8362A" stroke-width="4.4" fill="none"/><path d="M17 15Q29 18.6 41 15L42.4 41.4Q29 44.6 15.6 41.4Z" fill="#FFFBF0"/>
<path d="M16.4 32Q29 35 41.6 32M16.1 36.4Q29 39.4 41.9 36.4" stroke="#2A62BD" stroke-width="2.4" fill="none"/><path d="M17.4 41V45.4M21.2 41.6V46M25 42V46.4M29 42.2V46.6M33 42V46.4M36.8 41.6V46M40.6 41V45.4" stroke="#FFFBF0" stroke-width="1.8"/>'''

# ---- mats. Black is the ink, red is the promotion's second colour, white is bare mat. canvas.gdshader mixes the real colours
def font(kind, px):
    return ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", {"title": "Archivo-CondensedBlackItalic", "bold": "Archivo-SemiCondensedBold"}[kind] + ".ttf"), px)

def mat(name, big, small, kind, sides, art=None, rings=(1800, 710)):
    n = 2048
    im = Image.new("RGB", (n, n), "white")
    d = ImageDraw.Draw(im)
    for r, w in zip(rings, (14, 8)):
        d.ellipse([n / 2 - r / 2, n / 2 - r / 2, n / 2 + r / 2, n / 2 + r / 2], outline="black", width=w)
    if art:
        art(d, n)
    def text(s, kind, px, y, fill, turn=0, x=n / 2, width=0):
        f = font(kind, px)
        while width and f.getlength(s) > width:
            px -= 2
            f = font(kind, px)
        w, h = int(f.getlength(s)) + 60, int(px * 1.15)
        t = Image.new("L", (w, h), 0)
        ImageDraw.Draw(t).text((30, h / 2), s, font=f, fill=255, anchor="lm")
        t = t.rotate(turn, expand=True, resample=Image.BICUBIC)
        clear = t.filter(ImageFilter.MaxFilter(41))          # nothing runs behind the lettering
        im.paste(Image.new("RGB", t.size, "white"), (int(x - t.width / 2), int(y - t.height / 2)), clear)
        im.paste(Image.new("RGB", t.size, fill), (int(x - t.width / 2), int(y - t.height / 2)), t)
    text(big, kind, 230, n / 2 - 40, "black", width=1180)
    text(small, kind, 80, n / 2 + 104, (255, 0, 0), width=1000)
    text(sides[0], "bold", 92, n / 2 + 620, "black")
    text(sides[0], "bold", 92, n / 2 - 620, "black", 180)
    text(sides[1], "bold", 80, n / 2, "black", 90, n / 2 + 700)
    text(sides[1], "bold", 80, n / 2, "black", -90, n / 2 - 700)
    a = np.array(im).astype(np.float32)
    rng = np.random.default_rng(4)
    for px, amount in ((n, 5), (256, 5), (32, 6)):          # the ink is a little worn
        g = Image.fromarray(rng.normal(0, 1, (px, px)).astype(np.float32)).resize((n, n), Image.BICUBIC)
        a += np.asarray(g)[..., None] * amount
    os.makedirs(os.path.join(ROOT, "assets", "textures", "mats"), exist_ok=True)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(ROOT, "assets", "textures", "mats", name + ".png"))

def star(d, n):
    p = []
    for i in range(8):
        a, r = i * math.pi / 4, 560 if i % 2 == 0 else 120
        p.append((n / 2 + r * math.sin(a), n / 2 - r * math.cos(a)))
    d.polygon(p, outline=(255, 0, 0), width=16)

def globe(d, n):
    c = n / 2
    for k in (0.36, 0.72):
        d.ellipse([c - 900 * k, c - 900, c + 900 * k, c + 900], outline=(255, 0, 0), width=7)
    for y in (330, 620):
        x = math.sqrt(900 ** 2 - y ** 2)
        for s in (-1, 1):
            d.line([c - x, c + s * y, c + x, c + s * y], fill=(255, 0, 0), width=7)

if __name__ == "__main__":
    for d in ("buffs", "orgs"):
        os.makedirs(os.path.join(UI, d), exist_ok=True)
    badges()
    for k, m in MARKS.items():
        save("orgs/" + k, 44, m)
    save("announcer", 96, ANNOUNCER.replace("MOUTH", SHUT))
    save("announcer_talk", 96, ANNOUNCER.replace("MOUTH", OPEN))
    save("towel", 58, TOWEL)
    mat("county", "COUNTY AMATEURS", "COUNTY ATHLETICS HALL", "bold", ("PALMER TIRES", "RIVER ROAD GYM"), rings=(1800, 0))
    mat("ironworks", "IRONWORKS", "FIGHTING CHAMPIONSHIP", "title", ("GABLE TAPE", "HOLT TOOLS"))
    mat("northline", "NORTHLINE", "FIGHTING", "title", ("GABLE TAPE", "KESTREL WRAPS"), star)
    mat("meridian", "MERIDIAN", "WORLD FIGHTING", "title", ("ATLAS WATCHES", "GABLE TAPE"), globe, rings=(1800, 0))
