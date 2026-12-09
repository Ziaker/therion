"""Rebuild the frame-by-frame HTML-vs-Godot comparison evidence.

Inputs
  game/captures/clash_lab/html/<case>_<t>.png      HTML reference stills
  game/captures/clash_lab/<case>/<case>_<t3>.png   Godot production renderer stills

Outputs (game/captures/clash_lab/compare/)
  pair_*.png               1920x540 side-by-side (HTML left, Godot right)
  comparison_metrics.csv   reproducible metadata + full-frame RMSE
  contact_duel_pairs.png   2x7 contact sheet of the duel timeline
  contact_cases.png        2x5 contact sheet of triple/interrupt
  crop_pair_115.png        1440x840 2x zoom of the clash core at 1.15 s
  crop_html_115.png / crop_godot_115.png
  diff_duel_0_600.png      amplified absolute difference at 0.60 s
  side_duel_0_600.png      alias of pair_0_60.png

Metric definition (same as the previous revision):
  rmse8 = sqrt(mean((html - godot) ** 2)) over the full 960x540 RGB frame
  reported16 = rmse8 * 257 * sqrt(3 / 4)   # RGBA with a zero-diff alpha
  percent = reported16 / 65535
Trim boxes are the content bounding boxes at a 60/765 colour threshold.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
LAB = ROOT / "captures" / "clash_lab"
HTML = LAB / "html"
OUT = LAB / "compare"
BG = np.array([0x10, 0x18, 0x20])
HTML_SHA = "c73cf563e4b4b63e8da59df3a1d3757919df663413e5dbd65a93e74876aa3607"

CASES = {
    "duel": ["0.00", "0.05", "0.10", "0.13", "0.30", "0.60", "0.90",
             "1.15", "1.30", "1.49", "1.50", "1.60", "1.80"],
    "triple": ["0.00", "0.05", "0.10", "0.16", "0.22"],
    "interrupt": ["0.70", "0.78", "0.83", "0.90", "1.00"],
}
# Layer description by phase, kept verbatim from the previous evidence sheet.
LAYERS = {
    "sustain": "glow,spirals8,crown4,inner2,arcs6,wedges20,comic16,sparks24,pulse",
    "flash": "glow,spirals8,crown4,inner2,arcs6,wedges20,comic16,sparks24,pulse,flash",
    "release": "release9groups,sparks37",
    "normal": "normal9wedges,sparks18",
}


def html_name(case: str, t: str) -> str:
    return f"{case}_{t.replace('.', '_')}.png"


def godot_name(case: str, t: str) -> str:
    # Godot captures use three decimals: 0.60 -> 0_600
    whole, frac = t.split(".")
    return f"{case}_{whole}_{frac.ljust(3, '0')}.png"


def layers_for(case: str, t: float) -> str:
    if case == "triple":
        return LAYERS["normal"]
    if case == "interrupt" and t >= 0.78:
        return LAYERS["normal"]
    if t < 0.13:
        return LAYERS["flash"]
    if t < (1.48 if case == "interrupt" else 1.50):
        return LAYERS["sustain"]
    return LAYERS["release"]


def envelope(case: str, t: float) -> float:
    if case == "triple":
        return 0.0
    stop = 1.48 if case == "interrupt" else 1.50
    if t < stop:
        x = min(max(t / 0.13, 0.0), 1.0)
        return x * x * (3.0 - 2.0 * x)
    x = min(max((t - stop) / 0.35, 0.0), 1.0)
    c = x * x * (3.0 - 2.0 * x)
    return 1.0 - c


def bbox(a: np.ndarray, thr: float = 60.0) -> tuple[int, int]:
    mask = np.abs(a.astype(int) - BG).sum(axis=2) > thr
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return 0, 0
    return int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)


def rmse_pair(a: np.ndarray, b: np.ndarray) -> tuple[float, float]:
    r8 = float(np.sqrt(((a.astype(float) - b.astype(float)) ** 2).mean()))
    rep = r8 * 257.0 * (0.75 ** 0.5)
    return r8, rep


def scale_px(case: str, t: float) -> tuple[float, float, float, float, float]:
    w = envelope(case, t)
    ex, ey, ez = 15.0 - 0.65 * w, 8.8 - 0.4 * w, 6.1 + 0.5 * w
    fov = 64.0 + 3.0 * w
    focal = (540.0 * 0.5) / np.tan(np.deg2rad(fov) * 0.5)
    contact = np.array([0.0, 1.75, 0.0])
    dist = float(np.linalg.norm(np.array([ex, ey, ez]) - contact))
    return fov, ex, ey, ez, focal / dist


def font(size: int):
    try:
        return ImageFont.load_default(size)
    except TypeError:
        return ImageFont.load_default()


def save_pair(case: str, t: str) -> tuple[Path, dict]:
    ha = np.array(Image.open(HTML / html_name(case, t)).convert("RGB"))
    gb = np.array(Image.open(LAB / case / godot_name(case, t)).convert("RGB"))
    pair = Image.new("RGB", (1920, 540), "#101820")
    pair.paste(Image.fromarray(ha), (0, 0))
    pair.paste(Image.fromarray(gb), (960, 0))
    path = OUT / f"pair_{t.replace('.', '_') if case == 'duel' else case + '_' + t.replace('.', '_')}.png"
    pair.save(path)
    r8, rep = rmse_pair(ha, gb)
    tw, th = bbox(ha)
    gw, gh = bbox(gb)
    fov, ex, ey, ez, scale = scale_px(case, float(t))
    return path, {
        "case": case, "time_s": t, "resolution": "960x540",
        "camera": "ACTION+clash-envelope", "fov_deg": f"{fov:.3f}",
        "eye_x": f"{ex:.3f}", "eye_y": f"{ey:.3f}", "eye_z": f"{ez:.3f}",
        "contact": "(0,1.75,0)", "axis": "(0.97227,0,-0.23334)",
        "scale_px_per_world": f"{scale:.3f}", "layers": layers_for(case, float(t)),
        "html_trim": f"{tw}x{th}", "godot_trim": f"{gw}x{gh}",
        "rmse": f"{rep:.3f} ({rep / 65535:.8f})",
        "revision_html": HTML_SHA, "revision_godot": "godot-live",
        "_pair": path, "_ha": ha, "_gb": gb,
    }


def sheet(rows: list[list[Image.Image]], path: Path) -> None:
    gap = 14
    cw, ch = 1920, 540
    cols = 2
    height = len(rows) * ch + (len(rows) - 1) * gap
    out = Image.new("RGB", (cols * cw + gap, height), "#0b1217")
    for r, row in enumerate(rows):
        for c, im in enumerate(row):
            out.paste(im, (c * (cw + gap), r * (ch + gap)))
    out.save(path)


def label(im: Image.Image, text: str) -> Image.Image:
    im = im.copy()
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 380, 40], fill="#0b1217")
    d.text((10, 8), text, fill="#fff3bd", font=font(20))
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    meta: list[dict] = []
    for case, times in CASES.items():
        for t in times:
            _, m = save_pair(case, t)
            meta.append(m)
            print(f"pair {case} {t} rmse={m['rmse']} trim={m['html_trim']}/{m['godot_trim']}")

    headers = ["case", "time_s", "resolution", "camera", "fov_deg", "eye_x", "eye_y",
               "eye_z", "contact", "axis", "scale_px_per_world", "layers", "html_trim",
               "godot_trim", "rmse", "revision_html", "revision_godot"]
    with (OUT / "comparison_metrics.csv").open("w", encoding="utf-8", newline="") as f:
        f.write(",".join(headers) + "\n")
        for m in meta:
            vals = []
            for h in headers:
                v = str(m[h])
                if "," in v or '"' in v:
                    v = '"' + v.replace('"', '""') + '"'
                vals.append(v)
            f.write(",".join(vals) + "\n")

    duel_pairs = [m["_pair"] for m in meta if m["case"] == "duel"]
    rows = []
    for i in range(0, len(duel_pairs), 2):
        chunk = [Image.open(p).convert("RGB") for p in duel_pairs[i:i + 2]]
        if len(chunk) == 1:
            chunk.append(Image.new("RGB", (1920, 540), "#0b1217"))
        rows.append(chunk)
    sheet(rows, OUT / "contact_duel_pairs.png")

    case_pairs = [m["_pair"] for m in meta if m["case"] != "duel"]
    rows = []
    for i in range(0, len(case_pairs), 2):
        chunk = [Image.open(p).convert("RGB") for p in case_pairs[i:i + 2]]
        if len(chunk) == 1:
            chunk.append(Image.new("RGB", (1920, 540), "#0b1217"))
        rows.append(chunk)
    sheet(rows, OUT / "contact_cases.png")

    # 2x zoom of the core at 1.15 s (crop 360x420 around the clash centre).
    core = next(m for m in meta if m["case"] == "duel" and m["time_s"] == "1.15")
    box = (300, 60, 660, 480)
    ch = Image.fromarray(core["_ha"]).crop(box).resize((720, 840), Image.LANCZOS)
    cg = Image.fromarray(core["_gb"]).crop(box).resize((720, 840), Image.LANCZOS)
    ch.save(OUT / "crop_html_115.png")
    cg.save(OUT / "crop_godot_115.png")
    cp = Image.new("RGB", (1440, 840), "#0b1217")
    cp.paste(ch, (0, 0))
    cp.paste(cg, (720, 0))
    cp.save(OUT / "crop_pair_115.png")

    d = next(m for m in meta if m["case"] == "duel" and m["time_s"] == "0.60")
    diff = np.abs(d["_ha"].astype(int) - d["_gb"].astype(int)).sum(axis=2)
    diff = np.clip(diff * 4, 0, 255).astype(np.uint8)
    Image.fromarray(diff).save(OUT / "diff_duel_0_600.png")

    side = OUT / "pair_0_60.png"
    (OUT / "side_duel_0_600.png").write_bytes(side.read_bytes())
    print(f"metrics rows={len(meta)} dir={OUT}")


if __name__ == "__main__":
    main()
