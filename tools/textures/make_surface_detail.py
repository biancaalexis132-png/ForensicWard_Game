"""Draws the in-world surface textures (screens, certificate, notice board).

Original, procedurally drawn art; no photos or third-party images. Text is
generic ward signage only: no patient names, no clinical content.

    python3 tools/textures/make_surface_detail.py [output_dir]

Needs Pillow and the Inter and DejaVu fonts (Debian: fonts-inter, fonts-dejavu).
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/textures/surface_detail")
INTER = "/usr/share/fonts/opentype/inter/Inter-{}.otf"
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif{}.ttf"
HOSPITAL = "Ashcroft State Forensic Hospital"


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(INTER.format(weight), size)


def serif(style: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(SERIF.format(style), size)


def centred(draw: ImageDraw.ImageDraw, y: float, text: str, face, fill, width: int) -> None:
    w = draw.textlength(text, font=face)
    draw.text(((width - w) / 2, y), text, font=face, fill=fill)


def crest(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, ink, paper) -> None:
    """A plain shield with a cross: Ashcroft's own mark."""
    shield = [(cx - r, cy - r), (cx + r, cy - r), (cx + r, cy + r * 0.2), (cx, cy + r * 1.15), (cx - r, cy + r * 0.2)]
    draw.polygon(shield, fill=ink)
    inset = r * 0.14
    draw.polygon([(x + (inset if x < cx else -inset if x > cx else 0), y + (inset if y < cy else -inset)) for x, y in shield], outline=paper, width=max(2, int(r * 0.05)))
    draw.rectangle((cx - r * 0.09, cy - r * 0.65, cx + r * 0.09, cy + r * 0.75), fill=paper)
    draw.rectangle((cx - r * 0.6, cy - r * 0.2, cx + r * 0.6, cy - r * 0.02), fill=paper)


def ehr_lock_screen() -> Image.Image:
    w, h = 1040, 600
    img = Image.new("RGB", (w, h), "#0f2a33")
    d = ImageDraw.Draw(img)
    for y in range(h):  # soft vertical gradient
        t = y / h
        d.line([(0, y), (w, y)], fill=(int(14 + 10 * t), int(40 + 22 * t), int(50 + 24 * t)))
    d.rectangle((0, 0, w, 46), fill="#e8eef0")
    d.text((18, 11), HOSPITAL + "  ·  Clinical Records", font=font("SemiBold", 20), fill="#1d3b45")
    d.text((w - 150, 11), "08:01", font=font("Medium", 20), fill="#1d3b45")
    crest(d, w / 2, 190, 62, "#d9e4e6", "#16343d")
    centred(d, 290, "Workstation locked", font("SemiBold", 40), "#f1f5f6", w)
    centred(d, 344, "Tap your badge or sign in to continue", font("Regular", 24), "#a9c3c9", w)
    d.rounded_rectangle((w / 2 - 210, 400, w / 2 + 210, 452), radius=8, fill="#e8eef0")
    d.text((w / 2 - 190, 412), "Staff ID", font=font("Regular", 22), fill="#7b8f95")
    d.rounded_rectangle((w / 2 - 210, 466, w / 2 + 210, 518), radius=8, fill="#2f8f8a")
    centred(d, 478, "Sign in", font("SemiBold", 24), "#ffffff", w)
    d.text((18, h - 34), "Confidential patient information. Access is logged and audited.", font=font("Regular", 17), fill="#7fa1a8")
    return img


def defib_screen() -> Image.Image:
    w, h = 500, 300
    img = Image.new("RGB", (w, h), "#05090a")
    d = ImageDraw.Draw(img)
    d.text((14, 10), "STANDBY", font=font("Bold", 30), fill="#e8e14a")
    d.text((w - 140, 14), "SELF-TEST OK", font=font("Medium", 18), fill="#62d66a")
    d.line([(10, 60), (w - 10, 60)], fill="#1f3a3d", width=2)
    # A flat trace with a calibration pulse: the machine is idle, not monitoring anyone.
    pts = []
    for x in range(14, w - 14):
        y = 170
        if 120 <= x < 150:
            y = 120
        pts.append((x, y))
    d.line(pts, fill="#46e07a", width=3)
    d.text((14, h - 44), "Battery", font=font("Medium", 20), fill="#9fb5b8")
    d.rectangle((100, h - 40, 200, h - 20), outline="#9fb5b8", width=2)
    d.rectangle((104, h - 36, 186, h - 24), fill="#62d66a")
    d.text((w - 180, h - 44), "Daily check 07:30", font=font("Medium", 18), fill="#9fb5b8")
    return img


def certificate() -> Image.Image:
    w, h = 540, 740
    img = Image.new("RGB", (w, h), "#f4f0e4")
    d = ImageDraw.Draw(img)
    d.rectangle((18, 18, w - 18, h - 18), outline="#8a6d3b", width=4)
    d.rectangle((30, 30, w - 30, h - 30), outline="#b8995c", width=2)
    crest(d, w / 2, 120, 46, "#6f5a33", "#f4f0e4")
    centred(d, 196, "CERTIFICATE OF", serif("-Bold", 26), "#3d3326", w)
    centred(d, 230, "SPECIALIST TRAINING", serif("-Bold", 26), "#3d3326", w)
    centred(d, 290, "This is to certify that the holder has", serif("", 18), "#4c4234", w)
    centred(d, 316, "completed higher training in", serif("", 18), "#4c4234", w)
    centred(d, 360, "Forensic Psychiatry", serif("", 34), "#2c2419", w)
    centred(d, 420, "and is entered on the specialist register.", serif("", 18), "#4c4234", w)
    rng = random.Random(7)
    for x0 in (80, 310):  # two signature scribbles over their lines
        d.line([(x0, 600), (x0 + 150, 600)], fill="#6b5d47", width=2)
        pts = [(x0 + 6 + i * 7, 585 + rng.randint(-10, 8)) for i in range(20)]
        d.line(pts, fill="#22304a", width=2)
    d.text((95, 608), "Director of Training", font=serif("", 14), fill="#5a4e3c")
    d.text((335, 608), "Registrar", font=serif("", 14), fill="#5a4e3c")
    d.ellipse((w / 2 - 34, 640, w / 2 + 34, 708), fill="#a8322b")
    d.ellipse((w / 2 - 24, 650, w / 2 + 24, 698), outline="#d46a5f", width=2)
    return img


def notice_board() -> Image.Image:
    w, h = 1140, 840
    rng = random.Random(3)
    img = Image.new("RGB", (w, h), "#7e8a8c")
    noise = Image.effect_noise((w, h), 18).convert("L")
    img = Image.composite(Image.new("RGB", (w, h), "#89958f"), img, noise.point(lambda v: 90 if v > 128 else 0))
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    d = ImageDraw.Draw(img)

    def sheet(box, colour, angle, draw_body):
        x0, y0, x1, y1 = box
        sw, sh = x1 - x0, y1 - y0
        page = Image.new("RGBA", (sw, sh), colour)
        pd = ImageDraw.Draw(page)
        draw_body(pd, sw, sh)
        page = page.rotate(angle, expand=True, resample=Image.BICUBIC)
        shadow = Image.new("RGBA", page.size, (0, 0, 0, 0))
        shadow.paste((0, 0, 0, 70), mask=page.split()[3])
        img.paste(shadow, (x0 + 5, y0 + 6), shadow.filter(ImageFilter.GaussianBlur(4)))
        img.paste(page, (x0, y0), page)
        d.ellipse((x0 + page.size[0] / 2 - 8, y0 + 6, x0 + page.size[0] / 2 + 8, y0 + 22), fill=rng.choice(["#c0392b", "#2e86c1", "#27ae60", "#f1c40f"]))

    def hygiene(pd, sw, sh):
        pd.rectangle((0, 0, sw, 70), fill="#1f7a8c")
        pd.text((18, 16), "Clean your hands", font=font("Bold", 34), fill="#ffffff")
        for i, line in enumerate(["Before patient contact", "Before a clean task", "After body-fluid risk", "After patient contact", "After touching surroundings"]):
            y = 96 + i * 52
            pd.ellipse((18, y, 54, y + 36), fill="#1f7a8c")
            pd.text((30, y + 4), str(i + 1), font=font("Bold", 24), fill="#ffffff")
            pd.text((68, y + 4), line, font=font("Medium", 24), fill="#23343a")

    def fire(pd, sw, sh):
        pd.rectangle((0, 0, sw, sh), fill="#c0392b")
        pd.rectangle((10, 10, sw - 10, sh - 10), fill="#ffffff")
        pd.text((24, 22), "FIRE ACTION", font=font("Black", 36), fill="#c0392b")
        for i, line in enumerate(["Raise the alarm", "Close doors behind you", "Escort patients per plan", "Assemble at Point B", "Do not use the lifts"]):
            pd.text((26, 86 + i * 40), "• " + line, font=font("Medium", 22), fill="#2b2b2b")

    def rota(pd, sw, sh):
        pd.text((18, 14), "Week 51 · Day shift cover", font=font("Bold", 26), fill="#23343a")
        cols, rows = 7, 6
        gx, gy, cw, ch = 18, 60, (sw - 36) / 7, (sh - 80) / 6
        for c, day in enumerate("MTWTFSS"):
            pd.text((gx + c * cw + cw / 2 - 8, gy), day, font=font("Bold", 20), fill="#23343a")
        for r in range(1, rows):
            for c in range(cols):
                x, y = gx + c * cw, gy + r * ch
                pd.rectangle((x, y, x + cw - 4, y + ch - 4), outline="#b0b8bb", width=1)
                if rng.random() < 0.7:
                    pd.rectangle((x + 6, y + ch * 0.35, x + cw * rng.uniform(0.4, 0.85), y + ch * 0.6), fill=rng.choice(["#9cc3d5", "#c9b6e4", "#f2d49b"]))

    def meeting(pd, sw, sh):
        pd.text((18, 18), "Ward meeting", font=font("Bold", 32), fill="#23343a")
        pd.text((18, 66), "Thursday 14:00", font=font("SemiBold", 26), fill="#1f7a8c")
        pd.text((18, 104), "Seminar room, level 2", font=font("Regular", 22), fill="#3b4a50")
        pd.text((18, 150), "All staff welcome.", font=font("Regular", 22), fill="#3b4a50")

    def incident(pd, sw, sh):
        pd.rectangle((0, 0, sw, sh), fill="#fff4c2")
        pd.text((18, 16), "See it? Report it.", font=font("Bold", 28), fill="#5a4200")
        pd.text((18, 62), "Every incident and near miss", font=font("Regular", 20), fill="#5a4200")
        pd.text((18, 90), "goes on the reporting system", font=font("Regular", 20), fill="#5a4200")
        pd.text((18, 118), "before the end of your shift.", font=font("Regular", 20), fill="#5a4200")

    sheet((40, 40, 440, 400), "#ffffff", 1.2, hygiene)
    sheet((480, 36, 830, 330), "#ffffff", -0.8, fire)
    sheet((860, 60, 1110, 300), "#fdfdf8", 2.0, meeting)
    sheet((60, 440, 600, 800), "#ffffff", -0.6, rota)
    sheet((660, 400, 1060, 610), "#fff4c2", 1.5, incident)
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, art in [("ehr_lock_screen", ehr_lock_screen), ("defib_standby", defib_screen),
                      ("certificate_training", certificate), ("notice_board_ward", notice_board)]:
        art().convert("RGB").save(OUT / f"{name}.png", optimize=True)
        print("wrote", OUT / f"{name}.png")


if __name__ == "__main__":
    main()
