# Draws one animated GIF per awkward case in test/awkward.lua, both displays as they really sit,
# so the README shows exactly what the tests check.
#   lua test/awkward.lua --json > /tmp/awkward.json && python3 docs/render-cases.py /tmp/awkward.json docs/cases
# Needs Pillow and macOS (it uses the system SF font).
import json, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

cases = json.load(open(sys.argv[1])); outdir = sys.argv[2]
os.makedirs(outdir, exist_ok=True)
SC = 2
W, H = 640, 420
SF = "/System/Library/Fonts/SFNS.ttf"
def F(s): return ImageFont.truetype(SF, s * SC)
fTitle, fWin, fKey, fCap, fDisp = F(15), F(9), F(13), F(11), F(9)
INK, MUTED, AMBER, GREEN = (235, 236, 248), (150, 152, 185), (255, 138, 61), (88, 214, 141)
TINT = {"Terminal": (64, 66, 84), "Discord": (88, 101, 242), "Topics": (255, 138, 61), "Spotify": (30, 185, 84),
        "Safari": (0, 122, 255), "Notes": (255, 204, 0), "Editor": (150, 110, 255), "Browser": (0, 122, 255)}

def wallpaper():
    top, bot = (42, 45, 82), (14, 15, 36)
    grad = Image.linear_gradient("L").resize((W * SC, H * SC))
    return Image.composite(Image.new("RGB", grad.size, bot), Image.new("RGB", grad.size, top), grad)
BASE = wallpaper()

def ease(t): return 1 - (1 - t) ** 3
def ease_out_back(t, s=1.2):
    t -= 1
    return 1 + (s + 1) * t ** 3 + s * t ** 2

def layout(c):
    ds = c["displays"]
    x0 = min(d["frame"]["x"] for d in ds); y0 = min(d["frame"]["y"] - 33 if d.get("primary") else d["frame"]["y"] for d in ds)
    x1 = max(d["frame"]["x"] + d["frame"]["w"] for d in ds); y1 = max(d["frame"]["y"] + d["frame"]["h"] for d in ds)
    top, bottom = 74 * SC, (H - 54) * SC
    k = min((W - 48) * SC / (x1 - x0), (bottom - top) / (y1 - y0))
    ox = (W * SC - (x1 - x0) * k) / 2 - x0 * k
    oy = top + ((bottom - top) - (y1 - y0) * k) / 2 - y0 * k
    return k, ox, oy

def window(d, box, name, app):
    x0, y0, x1, y1 = box
    if x1 - x0 < 6 * SC or y1 - y0 < 6 * SC: return
    r, tb = 5 * SC, 11 * SC
    tint = TINT.get(app.split()[0], (120, 120, 150))
    d.rounded_rectangle(box, r, fill=(250, 250, 253), outline=(200, 198, 215), width=SC)
    d.rounded_rectangle((x0, y0, x1, min(y1, y0 + tb)), r, fill=tint)
    if y1 > y0 + tb: d.rectangle((x0 + SC, y0 + tb - r, x1 - SC, y0 + tb), fill=tint)
    tw = d.textlength(name, font=fWin)
    if x1 - x0 > tw + 12 * SC:
        d.text(((x0 + x1 - tw) / 2, y0 + 1 * SC), name, font=fWin, fill=(255, 255, 255))
    y, i = y0 + tb + 8 * SC, 0
    while y + 4 * SC < y1 - 6 * SC:
        w = (x1 - x0 - 16 * SC) * (0.85, 0.6, 0.72, 0.4)[i % 4]
        if w > 8 * SC: d.rounded_rectangle((x0 + 8 * SC, y, x0 + 8 * SC + w, y + 4 * SC), 2 * SC, fill=(222, 220, 234))
        y += 10 * SC; i += 1

def keycaps(d):
    keys, widths = ["⌃", "⌥", "⌘", "Space"], [26, 26, 26, 64]
    total = sum(widths) * SC + 6 * SC * (len(keys) - 1)
    x, y = (W * SC - total) / 2, H * SC - 44 * SC
    for k, w in zip(keys, widths):
        d.rounded_rectangle((x, y + 3 * SC, x + w * SC, y + 29 * SC), 6 * SC, fill=(150, 70, 20))
        d.rounded_rectangle((x, y, x + w * SC, y + 26 * SC), 6 * SC, fill=AMBER)
        tw = d.textlength(k, font=fKey)
        d.text((x + (w * SC - tw) / 2, y + 4 * SC), k, font=fKey, fill=(40, 18, 6))
        x += w * SC + 6 * SC

def cursor(d, x, y):
    pts = [(x, y), (x, y + 16 * SC), (x + 4 * SC, y + 12 * SC), (x + 7 * SC, y + 18 * SC), (x + 9 * SC, y + 17 * SC), (x + 6 * SC, y + 11 * SC), (x + 11 * SC, y + 11 * SC)]
    d.polygon(pts, fill=(0, 0, 0), outline=(255, 255, 255))

def frame(c, wins, label, keys=False, cur=None, ok=None):
    im = BASE.copy()
    d = ImageDraw.Draw(im)
    d.text((24 * SC, 16 * SC), c["title"], font=fTitle, fill=INK)
    col = GREEN if ok else (AMBER if label.startswith("after") else MUTED)
    d.text((24 * SC, 40 * SC), label, font=fCap, fill=col)
    k, ox, oy = layout(c)
    P = lambda x, y: (ox + x * k, oy + y * k)
    # displays: bezel, desktop, a menu bar on the laptop
    for disp in c["displays"]:
        f = disp["frame"]
        my = f["y"] - (33 if disp.get("primary") else 30)
        a, b = P(f["x"], my), P(f["x"] + f["w"], f["y"] + f["h"])
        d.rounded_rectangle((a[0] - 4 * SC, a[1] - 4 * SC, b[0] + 4 * SC, b[1] + 4 * SC), 8 * SC, fill=(6, 7, 18))
        d.rectangle((a[0], a[1], b[0], b[1]), fill=(33, 35, 66))
        mb = P(f["x"], f["y"])[1]
        d.rectangle((a[0], a[1], b[0], mb), fill=(52, 54, 92))
        d.text((a[0] + 6 * SC, a[1] + 1 * SC), disp["name"], font=fDisp, fill=MUTED)
    # windows back-most first, each drawn only on its own display (macOS hides the rest)
    for w in wins:
        disp = next((x for x in c["displays"] if x["name"] == w["display"]), None)
        layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        a, b = P(w["x"], w["y"]), P(w["x"] + w["w"], w["y"] + w["h"])
        g = 1 * SC
        window(ld, (a[0] + g, a[1] + g, b[0] - g, b[1] - g), w["id"], w["app"])
        mask = Image.new("L", im.size, 0)
        md = ImageDraw.Draw(mask)
        clip = [disp] if disp and not w.get("moving") else c["displays"]
        for cd in clip:
            f = cd["frame"]
            ca, cb = P(f["x"], f["y"]), P(f["x"] + f["w"], f["y"] + f["h"])
            md.rectangle((ca[0], ca[1], cb[0], cb[1]), fill=255)
        alpha = Image.composite(layer.getchannel("A"), Image.new("L", im.size, 0), mask)
        sh = alpha.filter(ImageFilter.GaussianBlur(6 * SC)).point(lambda v: int(v * 0.45))
        im.paste(Image.new("RGB", im.size, (4, 4, 16)), mask=sh)
        im.paste(layer, mask=alpha)
    d = ImageDraw.Draw(im)
    if cur: cursor(d, *P(*cur))
    if keys: keycaps(d)
    return im.resize((W, H), Image.LANCZOS)

def lerp(a, b, t):
    out = dict(b)
    for q in "xywh": out[q] = a[q] + (b[q] - a[q]) * t
    return out

for n, c in enumerate(cases, 1):
    frames, durs = [], []
    ids = [w["id"] for w in c["start"]]
    start = {w["id"]: w for w in c["start"]}; dropped = {w["id"]: w for w in c["dropped"]}; after = {w["id"]: w for w in c["after"]}
    moved = [i for i in ids if (start[i]["x"], start[i]["y"]) != (dropped[i]["x"], dropped[i]["y"])]
    before_order = [i for i in ids if i not in moved] + moved
    after_order = sorted(ids, key=lambda i: -c["z"][i])
    frames.append(frame(c, [start[i] for i in ids], "before")); durs.append(1100)
    for m in moved:
        for s in range(1, 13):
            t = ease(s / 12)
            ws = [dict(lerp(start[i], dropped[i], t), moving=True) if i == m else (dropped[i] if i in moved[:moved.index(m)] else start[i]) for i in before_order]
            cw = ws[before_order.index(m)]
            frames.append(frame(c, ws, "dragged with the mouse", cur=(cw["x"] + cw["w"] / 2, cw["y"] + 12))); durs.append(45)
    if moved:
        cw = dropped[moved[-1]]
        frames.append(frame(c, [dropped[i] for i in before_order], "dropped", cur=(cw["x"] + cw["w"] / 2, cw["y"] + 12))); durs.append(900)
    frames.append(frame(c, [dropped[i] for i in before_order], "dropped" if moved else "before", keys=True)); durs.append(350)
    for s in range(1, 15):
        t = ease_out_back(s / 14)
        frames.append(frame(c, [lerp(dropped[i], after[i], t) for i in after_order], "", keys=True)); durs.append(40)
    ok = not c["problems"]
    frames.append(frame(c, [after[i] for i in after_order], "after one press" + ("  ✓ checked" if ok else "  ✗ " + c["problems"][0]), ok=ok)); durs.append(2200)
    sample = Image.new("RGB", (W, H * 3))
    for j, f in enumerate([frames[0], frames[len(frames) // 2], frames[-1]]): sample.paste(f, (0, H * j))
    palette = sample.quantize(colors=110, method=Image.Quantize.MEDIANCUT).getpalette()[: 110 * 3]
    for col in list(TINT.values()) + [AMBER, GREEN, INK, MUTED, (150, 70, 20), (40, 18, 6), (250, 250, 253), (222, 220, 234), (0, 0, 0), (255, 255, 255)]:
        palette += list(col)
    pimg = Image.new("P", (1, 1)); pimg.putpalette(palette + [0] * (768 - len(palette)))
    pal = [f.quantize(palette=pimg, dither=Image.Dither.NONE) for f in frames]
    path = os.path.join(outdir, f"{n:02d}.gif")
    pal[0].save(path, save_all=True, append_images=pal[1:], duration=durs, loop=0, optimize=True)
    frames[-1].save(os.path.join(outdir, f"{n:02d}-after.png")) if os.environ.get("SNUG_PNG") else None
    print(path, len(frames), "frames", os.path.getsize(path) // 1024, "KB")
