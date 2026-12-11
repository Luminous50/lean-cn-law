"""Keep proof evidence, the current legal assessment, and the published archive distinct."""
import csv
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
RESULTS = ROOT / "results"
REVIEWED_IDS = {"bd47a752954c", "7947be8b21d0", "a74b04053355", "98879a7ec5f6"}


class FindingsReviewTests(unittest.TestCase):
    def test_confirmed_exports_and_pending_proofs(self):
        rows = json.loads((RESULTS / "faults.json").read_text(encoding="utf-8"))
        pending = {r["id"] for r in rows if r["reviewStatus"] == "underReview"}
        confirmed = {r["id"] for r in rows if r["reviewStatus"] == "confirmed"}
        self.assertEqual(len(pending) + len(confirmed), len(rows))
        self.assertTrue(REVIEWED_IDS <= pending)
        for r in rows:
            if r["id"] in REVIEWED_IDS:
                self.assertEqual(r["basis"], "proved")
                self.assertTrue(r["lean_decl"])
                self.assertFalse(r["featured"])
        summary = json.loads((RESULTS / "summary.json").read_text(encoding="utf-8"))
        self.assertEqual(summary["under_review"], len(pending))
        self.assertEqual(summary["total_registered"], len(rows))
        self.assertEqual(summary["total_faults"], len(confirmed))
        for taxonomy, count in summary["by_taxonomy"].items():
            self.assertEqual(count, sum(r["id"] in confirmed and r["taxonomy"] == taxonomy for r in rows))
        self.assertEqual(sum(r["count"] for r in summary["breakdown"]), len(confirmed))
        grouped_ids = set()
        for export in (RESULTS / "by-family").glob("*.csv"):
            with export.open(encoding="utf-8", newline="") as f:
                grouped_ids.update(r["id"] for r in csv.DictReader(f))
        self.assertEqual(grouped_ids, confirmed)

    def test_errata_are_in_current_bilingual_reports_only(self):
        for prefix in ("research", "en/research"):
            archive = (ROOT / "site" / prefix / "phase-1.html").read_text(encoding="utf-8")
            current = (ROOT / "site" / prefix / "phase-2.html").read_text(encoding="utf-8")
            for finding in REVIEWED_IDS:
                self.assertIn(finding, current)
                self.assertNotIn(finding, archive)
            self.assertIn("/issues/27", current)
            self.assertNotIn("/issues/27", archive)
            self.assertIn("/issues/160", current)
            self.assertNotIn("/issues/160", archive)
