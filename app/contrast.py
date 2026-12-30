"""WCAG 2.2 colour-contrast calculations, written as pure functions for easy testing."""

import re

AA_NORMAL_TEXT = 4.5
HEX_COLOUR = re.compile(r"#[0-9a-fA-F]{6}")


def relative_luminance(hex_colour: str) -> float:
    """Return how bright a #rrggbb colour appears, from 0 (black) to 1 (white)."""
    if not HEX_COLOUR.fullmatch(hex_colour):
        raise ValueError("Colour must look like #1a2b3c")
    channels = [int(hex_colour[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    red, green, blue = (
        c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels
    )
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


def contrast_ratio(first: str, second: str) -> float:
    """Return the WCAG contrast ratio between two colours, from 1 to 21."""
    lighter, darker = sorted(
        (relative_luminance(first), relative_luminance(second)), reverse=True
    )
    return (lighter + 0.05) / (darker + 0.05)


def check_background(background: str) -> dict:
    """Say whether black and white text are readable on the chosen background."""
    result = {"background": background.lower()}
    for name, text in (("white", "#ffffff"), ("black", "#000000")):
        ratio = contrast_ratio(background, text)
        # Compare the unrounded ratio, so 4.499 does not pass as 4.5.
        result[name] = {"ratio": round(ratio, 2), "passes_aa": ratio >= AA_NORMAL_TEXT}
    result["best_text"] = (
        "white" if result["white"]["ratio"] >= result["black"]["ratio"] else "black"
    )
    return result
