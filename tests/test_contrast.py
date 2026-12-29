"""Unit tests for the contrast calculation."""

import pytest

from app.contrast import check_background, contrast_ratio


def test_black_on_white_is_the_maximum_ratio():
    assert contrast_ratio("#000000", "#ffffff") == pytest.approx(21)


def test_order_of_colours_does_not_matter():
    assert contrast_ratio("#ff0000", "#ffffff") == contrast_ratio("#ffffff", "#ff0000")


def test_white_text_on_red_fails_wcag_aa():
    result = check_background("#ff0000")
    assert result["white"] == {"ratio": 4.0, "passes_aa": False}
    assert result["best_text"] == "black"


@pytest.mark.parametrize(
    ("grey", "passes"), [("#767676", True), ("#777777", False)]
)
def test_aa_boundary_is_four_point_five(grey, passes):
    assert check_background(grey)["white"]["passes_aa"] is passes


@pytest.mark.parametrize("bad", ["", "red", "#fff", "#gggggg", "#ff0000; drop"])
def test_invalid_colours_are_rejected(bad):
    with pytest.raises(ValueError, match="Colour must look like"):
        check_background(bad)
