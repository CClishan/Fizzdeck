#!/usr/bin/env python3

from pathlib import Path

from PIL import Image, ImageChops, ImageMath


ROOT = Path(__file__).resolve().parents[2]
SOURCE_ROOT = Path("/Users/a003/Projects/ip-projects/fizzdeck/assets")
OUTPUT_DIR = ROOT / "macos/Resources/Mascot"

COMPANION_SOURCE = SOURCE_ROOT / "hero/hero-v05-cutout-v02.png"
REWIND_SOURCE = SOURCE_ROOT / "variants/theme-rewind-v01.png"

COMPANION_OUTPUT = OUTPUT_DIR / "fizzmallow-companion.png"
REWIND_OUTPUT = OUTPUT_DIR / "fizzmallow-rewind.png"

COMPANION_LONG_EDGE = 480
COMPANION_BUDGET = 180 * 1024
REWIND_EDGE = 512
REWIND_FALLBACK_EDGE = 448
REWIND_BUDGET = 200 * 1024
TOTAL_BUDGET = 350 * 1024


def resize_rgba_premultiplied(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Resize straight-alpha RGBA without pulling transparent-black into the edge."""
    rgba = image.convert("RGBA")
    alpha = rgba.getchannel("A")
    alpha_rgb = Image.merge("RGB", (alpha, alpha, alpha))
    premultiplied = ImageChops.multiply(rgba.convert("RGB"), alpha_rgb)
    resized_alpha = alpha.resize(size, Image.Resampling.LANCZOS)

    channels = []
    for channel in premultiplied.split():
        resized = channel.resize(size, Image.Resampling.LANCZOS)
        channels.append(
            ImageMath.lambda_eval(
                lambda args: ImageMath.imagemath_convert(
                    ImageMath.imagemath_float(args["color"])
                    * 255
                    / ImageMath.imagemath_max(ImageMath.imagemath_float(args["alpha"]), 1),
                    "L",
                ),
                color=resized,
                alpha=resized_alpha,
            )
        )
    return Image.merge("RGBA", (*channels, resized_alpha))


def centered_square(image: Image.Image) -> Image.Image:
    side = min(image.size)
    left = (image.width - side) // 2
    top = (image.height - side) // 2
    return image.crop((left, top, left + side, top + side))


def save_companion() -> Image.Image:
    with Image.open(COMPANION_SOURCE) as source:
        if source.mode != "RGBA":
            raise ValueError(f"{COMPANION_SOURCE} must be RGBA, got {source.mode}")
        scale = COMPANION_LONG_EDGE / max(source.size)
        size = (
            round(source.width * scale),
            round(source.height * scale),
        )
        artwork = resize_rgba_premultiplied(source, size)

    artwork.save(COMPANION_OUTPUT, format="PNG", optimize=True)
    size_bytes = COMPANION_OUTPUT.stat().st_size
    if size_bytes >= COMPANION_BUDGET:
        raise ValueError(
            f"{COMPANION_OUTPUT.name} is {size_bytes} bytes; budget is {COMPANION_BUDGET}"
        )
    if artwork.getchannel("A").getextrema()[0] != 0:
        raise ValueError(f"{COMPANION_OUTPUT.name} lost its transparent region")
    return artwork


def save_rewind() -> Image.Image:
    with Image.open(REWIND_SOURCE) as source:
        square = centered_square(source.convert("RGB"))
        artwork = square.resize(
            (REWIND_EDGE, REWIND_EDGE),
            Image.Resampling.LANCZOS,
        )

    temp = REWIND_OUTPUT.with_suffix(".tmp.png")
    artwork.save(temp, format="PNG", optimize=True)
    if temp.stat().st_size >= REWIND_BUDGET:
        artwork = artwork.quantize(
            colors=256,
            method=Image.Quantize.MEDIANCUT,
            dither=Image.Dither.FLOYDSTEINBERG,
        )
        artwork.save(temp, format="PNG", optimize=True)
    if temp.stat().st_size >= REWIND_BUDGET:
        artwork = artwork.resize(
            (REWIND_FALLBACK_EDGE, REWIND_FALLBACK_EDGE),
            Image.Resampling.LANCZOS,
        )
        artwork.save(temp, format="PNG", optimize=True)
    temp.replace(REWIND_OUTPUT)

    final = Image.open(REWIND_OUTPUT).convert("RGB")
    if REWIND_OUTPUT.stat().st_size >= REWIND_BUDGET:
        raise ValueError(
            f"{REWIND_OUTPUT.name} is {REWIND_OUTPUT.stat().st_size} bytes; "
            f"budget is {REWIND_BUDGET}"
        )
    return final


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    companion = save_companion()
    rewind = save_rewind()

    sizes = {
        COMPANION_OUTPUT.name: COMPANION_OUTPUT.stat().st_size,
        REWIND_OUTPUT.name: REWIND_OUTPUT.stat().st_size,
    }
    if sum(sizes.values()) >= TOTAL_BUDGET:
        raise ValueError(f"Mascot assets total {sum(sizes.values())} bytes; budget is {TOTAL_BUDGET}")

    print(f"{COMPANION_OUTPUT.name}: {companion.width}x{companion.height} RGBA, {sizes[COMPANION_OUTPUT.name]} bytes")
    print(f"{REWIND_OUTPUT.name}: {rewind.width}x{rewind.height} RGB, {sizes[REWIND_OUTPUT.name]} bytes")
    print(f"total: {sum(sizes.values())} bytes")


if __name__ == "__main__":
    main()
