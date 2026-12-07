# Draws docs/demo.gif from the test cases, so the demo always shows what the code really does.
#   lua test/spec.lua --json > /tmp/cases.json && python3 docs/render-demo.py /tmp/cases.json docs/demo.gif
# Needs Pillow and macOS (it uses the system SF font).
import json, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

cases = json.load(open(sys.argv[1])); out = sys.argv[2]
PICK = [8, 9, 3, 10, 1]      # nudged right, nudged down, browser over music, stairs, two columns
SC = 2                       # draw at 2x, then downsample for smooth edges
W, H = 1200, 720
SF = "/System/Library/Fonts/SFNS.ttf"
def F(s): return ImageFont.truetype(SF, s * SC)
fTitle, fWin, fKey, fCap = F(30), F(13), F(22), F(17)
INK, MUTED, AMBER = (235, 236, 248), (150, 152, 185), (255, 138, 61)

def wallpaper():
    top, bot = (42, 45, 82), (14, 15, 36)
    grad = Image.linear_gradient("L").resize((W * SC, H * SC))
    im = Image.composite(Image.new("RGB", grad.size, bot), Image.new("RGB", grad.size, top), grad)
    # a soft warm bloom low right, so the desktop is not flat
    bloom = Image.new("L", im.size, 0)
    ImageDraw.Draw(bloom).ellipse((W * SC * 0.55, H * SC * 0.55, W * SC * 1.25, H * SC * 1.35), fill=70)
    bloom = bloom.filter(ImageFilter.GaussianBlur(160 * SC))
    im.paste(Image.new("RGB", im.size, (255, 122, 46)), mask=bloom)
    return im
BASE = wallpaper()

def ease_out_back(t, s=1.2):
    t -= 1
    return 1 + (s + 1) * t ** 3 + s * t ** 2

def window(d, sd, box, name):
    x0, y0, x1, y1 = box
    r, tb = 12 * SC, 30 * SC
    sd.rounded_rectangle((x0, y0 + 10 * SC, x1, y1 + 14 * SC), r, fill=150)
    d.rounded_rectangle(box, r, fill=(251, 251, 253), outline=(205, 204, 220), width=SC)
    d.rounded_rectangle((x0, y0, x1, y0 + tb), r, fill=(238, 237, 244))
    d.rectangle((x0 + SC, y0 + tb - r, x1 - SC, y0 + tb), fill=(238, 237, 244))
    d.line((x0, y0 + tb, x1, y0 + tb), fill=(214, 212, 226), width=SC)
    for i, c in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
        cx, cy = x0 + (16 + i * 18) * SC, y0 + tb // 2
        d.ellipse((cx - 5 * SC, cy - 5 * SC, cx + 5 * SC, cy + 5 * SC), fill=c)
    tw = d.textlength(name, font=fWin)
    if x1 - x0 > tw + 150 * SC:
        d.text(((x0 + x1 - tw) / 2, y0 + 8 * SC), name, font=fWin, fill=(90, 90, 110))
    # placeholder content, like a page that is still loading
    y, i = y0 + tb + 22 * SC, 0
    while y + 10 * SC < y1 - 16 * SC:
        w = (x1 - x0 - 40 * SC) * (0.9 if i % 4 == 0 else (0.62, 0.78, 0.45)[i % 3])
        if w > 20 * SC:
            d.rounded_rectangle((x0 + 20 * SC, y, x0 + 20 * SC + w, y + 9 * SC), 4 * SC,
                                fill=(208, 206, 226) if i % 4 == 0 else (226, 224, 236))
        y += 30 * SC if i % 4 == 0 else 22 * SC
        i += 1

def keycaps(d):
    keys, widths = ["⌃", "⌥", "⌘", "Space"], [44, 44, 44, 110]
    total = sum(widths) * SC + 10 * SC * (len(keys) - 1)
    x, y = (W * SC - total) / 2, H * SC - 92 * SC
    for k, w in zip(keys, widths):
        d.rounded_rectangle((x, y + 4 * SC, x + w * SC, y + 48 * SC), 9 * SC, fill=(150, 70, 20))
        d.rounded_rectangle((x, y, x + w * SC, y + 44 * SC), 9 * SC, fill=AMBER)
        tw = d.textlength(k, font=fKey)
        d.text((x + (w * SC - tw) / 2, y + 8 * SC), k, font=fKey, fill=(40, 18, 6))
        x += w * SC + 10 * SC

def frame(c, t, label, keys):
    im = BASE.copy()
    d = ImageDraw.Draw(im)
    d.text((56 * SC, 44 * SC), c["title"], font=fTitle, fill=INK)
    d.text((56 * SC, 88 * SC), label, font=fCap, fill=AMBER if label.startswith("after") else MUTED)
    S = c["screen"]
    top, bottom = 136 * SC, (H - 130) * SC
    k = min((W - 112) * SC / S["w"], (bottom - top) / S["h"])
    ox, oy = (W * SC - S["w"] * k) / 2, top + ((bottom - top) - S["h"] * k) / 2
    d.rounded_rectangle((ox - 6 * SC, oy - 6 * SC, ox + S["w"] * k + 6 * SC, oy + S["h"] * k + 6 * SC), 16 * SC, fill=(8, 9, 22))
    d.rounded_rectangle((ox, oy, ox + S["w"] * k, oy + S["h"] * k), 10 * SC, fill=(33, 35, 66))
    for w in c["windows"]:               # back-most first
        a, b = w["before"], w["after"]
        r = {q: a[q] + (b[q] - a[q]) * t for q in "xywh"}
        # windows may start off screen: draw only the part on the screen
        x0, y0 = max(r["x"], S["x"]), max(r["y"], S["y"])
        x1, y1 = min(r["x"] + r["w"], S["x"] + S["w"]), min(r["y"] + r["h"], S["y"] + S["h"])
        g = 3
        box = (ox + (x0 - S["x"]) * k + g * SC, oy + (y0 - S["y"]) * k + g * SC,
               ox + (x1 - S["x"]) * k - g * SC, oy + (y1 - S["y"]) * k - g * SC)
        layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
        sh = Image.new("L", im.size, 0)
        window(ImageDraw.Draw(layer), ImageDraw.Draw(sh), box, w["id"])
        sh = sh.filter(ImageFilter.GaussianBlur(14 * SC)).point(lambda v: int(v * 0.55))
        im.paste(Image.new("RGB", im.size, (4, 4, 16)), mask=sh)
        im.paste(layer, mask=layer)
    if keys:
        keycaps(ImageDraw.Draw(im))
    return im.resize((W, H), Image.LANCZOS)

frames, durs = [], []
for ci in PICK:
    c = cases[ci]
    frames.append(frame(c, 0, "before", False)); durs.append(1300)
    frames.append(frame(c, 0, "before", True)); durs.append(380)
    n = 16
    for i in range(1, n + 1):
        frames.append(frame(c, ease_out_back(i / n), "", True)); durs.append(36)
    frames.append(frame(c, 1, "after one press", False)); durs.append(2000)
# One palette for every frame, built from a sample of them, with the small accents forced in:
# per-frame palettes drop the traffic lights and make the background flicker.
sample = Image.new("RGB", (W, H * 4))
for i, f in enumerate(frames[:: max(1, len(frames) // 4)][:4]): sample.paste(f, (0, H * i))
palette = sample.quantize(colors=244, method=Image.Quantize.MEDIANCUT).getpalette()[: 244 * 3]
for c in [(255, 95, 87), (254, 188, 46), (40, 200, 64), AMBER, (150, 70, 20), (40, 18, 6),
          INK, MUTED, (90, 90, 110), (251, 251, 253), (226, 224, 236), (208, 206, 226)]:
    palette += list(c)
palimg = Image.new("P", (1, 1)); palimg.putpalette(palette + [0] * (768 - len(palette)))
pal = [f.quantize(palette=palimg, dither=Image.Dither.FLOYDSTEINBERG) for f in frames]
pal[0].save(out, save_all=True, append_images=pal[1:], duration=durs, loop=0, optimize=True)
frames[0].save(out.replace(".gif", "-before.png")); frames[-1].save(out.replace(".gif", "-after.png"))
