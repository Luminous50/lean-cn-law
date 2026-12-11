#!/usr/bin/env python3
"""Tests for deterministic academic paper SVG figure generation, XML validity, and live metric sync."""

from __future__ import annotations

import json
import sys
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import generate_paper_figures as gpf  # noqa: E402


class TestPaperFigures(unittest.TestCase):
    def test_figures_in_sync_valid_xml_and_match_live_benchmarks(self) -> None:
        self.assertEqual(gpf.generate_all(check=True), 0)
        bench = json.loads((ROOT / "reports" / "national_310_benchmarks.json").read_text(encoding="utf-8"))
        expected = [
            "fig1_architecture.svg",
            "fig2_national_310_breakdown.svg",
            "fig3_predictive_power.svg",
            "fig4_flagship_cliffs.svg",
        ]
        for name in expected:
            path = ROOT / "paper" / "figures" / name
            self.assertTrue(path.exists(), f"Missing {name}")
            txt = path.read_text(encoding="utf-8")
            root = ET.fromstring(txt)
            self.assertTrue(root.tag.endswith("svg"))

        fig2_txt = (ROOT / "paper" / "figures" / "fig2_national_310_breakdown.svg").read_text(encoding="utf-8")
        self.assertIn(f"{bench['live_laws_scanned']} live national statutes", fig2_txt)
        self.assertIn(f"N = {bench['total_faults']}", fig2_txt)
        self.assertIn(f"PRC ({bench['live_laws_scanned']} laws)", fig2_txt)
        self.assertIn(f"Stale organ name (mechanical): {bench['fault_counts_by_kind']['staleName']}", fig2_txt)


if __name__ == "__main__":
    unittest.main()
