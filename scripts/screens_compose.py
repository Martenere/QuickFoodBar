"""Cut the list out of the black and white sim shots, and build the summary image.

Usage: screens_compose.py RAW_DIR OUT_DIR BACKGROUND FONT NAME...
       screens_compose.py --summary OUT_DIR BACKGROUND FONT   # only the summary, from OUT_DIR/<name>-list.png
RAW_DIR has <name>-black.png and <name>-white.png: the same list over solid black and solid white.
Over black a pixel is a*c; over white it is a*c + (1 - a). So a = 1 - (white - black), c = black / a.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

SUMMARY = [("blizzlike", "Blizzlike"), ("neutral", "Neutral"), ("hypermodern", "Modern")]
PAD = 12  # transparent margin around each cut-out
GAP = 72  # space between the lists in the summary
MARGIN = 56  # space around the lists in the summary
LABEL = 30  # label font size
GOLD = (255, 209, 0)


def cut_out(raw: Path, name: str) -> Image.Image:
    black = np.asarray(Image.open(raw / f"{name}-black.png").convert("RGB"), dtype=np.float32) / 255
    white = np.asarray(Image.open(raw / f"{name}-white.png").convert("RGB"), dtype=np.float32) / 255
    alpha = np.clip(1 - (white - black).mean(axis=2), 0, 1)
    colour = np.where(alpha[..., None] > 1e-3, black / np.maximum(alpha[..., None], 1e-3), 0)
    rgba = np.dstack([np.clip(colour, 0, 1), alpha])
    image = Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")
    ys, xs = np.nonzero(alpha > 0.02)
    box = (xs.min() - PAD, ys.min() - PAD, xs.max() + 1 + PAD, ys.max() + 1 + PAD)
    return image.crop(box)


def backdrop(image: Image.Image, width: int, height: int) -> Image.Image:
    """The middle of `image` at 1:1, so the lists keep their in-game scale; scaled only if too small."""
    if image.width < width or image.height < height:
        return ImageOps.fit(image, (width, height), Image.LANCZOS).convert("RGBA")
    left, top = (image.width - width) // 2, (image.height - height) // 2
    return image.crop((left, top, left + width, top + height)).convert("RGBA")


def summary(cuts: dict, background: Path, font_path: str) -> Image.Image:
    lists = [(cuts[key], label) for key, label in SUMMARY if key in cuts]
    font = ImageFont.truetype(font_path, LABEL) if font_path else ImageFont.load_default()
    label_h = LABEL + 18
    width = sum(c.width for c, _ in lists) + GAP * (len(lists) - 1) + 2 * MARGIN
    height = max(c.height for c, _ in lists) + label_h + 2 * MARGIN
    canvas = backdrop(Image.open(background).convert("RGB"), width, height)
    draw = ImageDraw.Draw(canvas)
    x = MARGIN
    for cut, label in lists:
        text_w = draw.textlength(label, font=font)
        draw.text(
            (x + (cut.width - text_w) / 2, MARGIN),
            label,
            font=font,
            fill=GOLD,
            stroke_width=3,
            stroke_fill=(0, 0, 0),
        )
        canvas.alpha_composite(cut, (x, MARGIN + label_h))
        x += cut.width + GAP
    return canvas.convert("RGB")


def main() -> None:
    if sys.argv[1] == "--summary":
        out, background, font_path = Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
        cuts = {key: Image.open(out / f"{key}-list.png").convert("RGBA") for key, _ in SUMMARY if (out / f"{key}-list.png").exists()}
        summary(cuts, background, font_path).save(out / "summary.png")
        return
    raw, out, background, font_path, *names = sys.argv[1:]
    raw, out = Path(raw), Path(out)
    cuts = {}
    for name in names:
        cuts[name] = cut_out(raw, name)
        cuts[name].save(out / f"{name}-list.png")
    if any(key in cuts for key, _ in SUMMARY):
        summary(cuts, Path(background), font_path).save(out / "summary.png")
        print(f"summary {out / 'summary.png'} on {background}")


if __name__ == "__main__":
    main()
