"""The layout of a store screenshot (M28 S3): a line above the app's own screen.

`compose_screenshots.py` draws with Pillow, which CI does not have, so what can be wrong
without drawing is tested here: where things go, and how a caption breaks.
"""
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asc_policy  # noqa: E402
import compose_screenshots as compose  # noqa: E402


def width(text, size):
    """A CJK character is as wide as the font size, any other about half."""
    return sum(size if ord(c) > 0x2E7F else size * 0.55 for c in text)


class LayoutTests(unittest.TestCase):
    def test_the_whole_screen_is_shown_undistorted_under_the_caption(self):
        w, h = asc_policy.SCREENSHOT_SIZE
        cap_w, cap_h = asc_policy.SCREENSHOT_CAPTURE_SIZE
        box = compose.layout((w, h), (cap_w, cap_h))
        x, y, sw, sh = box["screen"]
        self.assertLessEqual(abs(sh - sw * cap_h / cap_w), 0.5)
        self.assertLessEqual(sw, cap_w, "the capture would be enlarged")
        self.assertEqual(x, w - x - sw)
        self.assertLess(y + sh, h)
        cx, cy, cw, ch = box["caption"]
        self.assertLess(cy + ch, y)
        self.assertGreaterEqual(cx, 60)

    def test_a_short_caption_stays_on_one_line(self):
        self.assertEqual(compose.fit("Up to a minute, one tap", width, 1160)[1], ["Up to a minute, one tap"])

    def test_a_long_one_breaks_where_a_reader_would(self):
        self.assertEqual(compose.fit("It names what it hears, on your iPhone", width, 1160)[1],
                         ["It names what it hears,", "on your iPhone"])
        self.assertEqual(compose.fit("何の音かを、iPhoneの中で聞き分ける", width, 1160)[1],
                         ["何の音かを、", "iPhoneの中で聞き分ける"])

    def test_no_line_ends_on_an_article(self):
        for caption in ("Seal one for a day in the future", "Keep how a moment sounded"):
            first, second = compose.fit(caption, width, 1160)[1]
            self.assertNotIn(first.split()[-1], ("a", "an", "the"))
            self.assertEqual(f"{first} {second}", caption)

    def test_every_caption_fits_in_its_language(self):
        for locale in asc_policy.REQUIRED_WHATS_NEW_LOCALES:
            path = os.path.join(os.path.dirname(HERE), "metadata", locale, "screenshot_captions.txt")
            with open(path, encoding="utf-8") as f:
                captions = asc_policy.screenshot_captions(f.read())
            for screen, caption in captions.items():
                with self.subTest(locale=locale, screen=screen):
                    size, lines = compose.fit(caption, width, 1160)
                    self.assertLessEqual(len(lines), 2)
                    self.assertGreaterEqual(size, compose.SMALLEST)
                    self.assertTrue(all(width(line, size) <= 1160 for line in lines))

    def test_one_that_cannot_fit_is_refused(self):
        with self.assertRaises(asc_policy.Refusal):
            compose.fit("w" * 80, width, 1160)


if __name__ == "__main__":
    unittest.main()
