"""Unit tests for scripts/screen_logic.py."""

from __future__ import annotations

import pathlib
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

import screen_logic  # noqa: E402


class ScreenLogicTests(unittest.TestCase):
    def test_screen_all_covers_all_registered_faults(self) -> None:
        rows = screen_logic.screen_all(ROOT)
        self.assertGreaterEqual(len(rows), 22)
        verified = sum(1 for r in rows if r["quote_verified"])
        self.assertGreaterEqual(verified, 20)

    def test_sunset_detection_flags_annual_bonus_policy_announcement(self) -> None:
        rows = screen_logic.screen_all(ROOT)
        bonus = next((r for r in rows if r["corpus_id"] == "mof_sta_2023_30"), None)
        self.assertIsNotNone(bonus)
        assert bonus is not None
        self.assertTrue(any("sunset_or_temporary" in n for n in bonus["screen_notes"]))


if __name__ == "__main__":
    unittest.main()
