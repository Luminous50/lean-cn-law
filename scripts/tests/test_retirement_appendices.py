"""Checks for merged table cells and appendix integrity independent of the manifest hash."""

import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from corpus_sources import verify_official_corpus
from fetch_corpus import SPECS
from retirement_appendices import CORPUS_ID, _Tables, _rows, lean_appendix_checks


class RetirementAppendicesTests(unittest.TestCase):
    def test_expands_rowspans_and_drops_only_layout_blanks(self):
        parser = _Tables()
        parser.feed('''<div><table><tr><td>旁栏</td></tr></table></div>
            <div class="printArea"><table>
            <tr><td>1965年1月</td><td rowspan="2" colspan="2">60岁1个月</td>
                <td>2025年2月</td><td rowspan="2">1</td><td rowspan="2"></td></tr>
            <tr><td>1965年2月</td><td>2025年3月</td></tr>
            </table></div>''')
        self.assertEqual(len(parser.tables), 1)
        self.assertEqual(_rows(parser.tables[0]), [
            ("1965年1月", "60岁1个月", "2025年2月", "1"),
            ("1965年2月", "60岁1个月", "2025年3月", "1"),
        ])

    def test_rejects_overlapping_or_unfinished_spans(self):
        with self.assertRaisesRegex(ValueError, "Overlapping"):
            _rows([[(1, 1, "A"), (2, 1, "B")], [(1, 2, "C")]])
        with self.assertRaisesRegex(ValueError, "last row"):
            _rows([[(2, 1, "A")]])

    def test_rehashed_appendix_drift_still_fails(self):
        corpus = ROOT / "corpus" / f"{CORPUS_ID}.md"
        manifest = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))
        entry = next(row for row in manifest["corpora"] if row["id"] == CORPUS_ID)
        spec = next(row for row in SPECS if row.id == CORPUS_ID)
        original = corpus.read_bytes()
        for old, new in (("| 1969年9月 | 61岁3个月 | 2030年12月 | 15 |", "| 1969年9月 | 61岁3个月 | 2031年1月 | 15 |"),
                         ("## 附件1:", "## 附件0:")):
            with self.subTest(old=old), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                (root / "corpus").mkdir()
                changed = original.replace(old.encode(), new.encode(), 1)
                self.assertNotEqual(changed, original)
                (root / entry["local_file"]).write_bytes(changed)
                entry["sha256"] = hashlib.sha256(changed).hexdigest()
                with self.assertRaisesRegex(ValueError, "appendices drift|missing pinned official appendices"):
                    verify_official_corpus(root, manifest, [spec])

    def test_lean_input_checks_all_cohorts_and_years(self):
        text = (ROOT / "corpus" / f"{CORPUS_ID}.md").read_text(encoding="utf-8")
        self.assertEqual(lean_appendix_checks(text).count("\nexample :"), 423)
        missing = text.replace("| 1965年1月 | 60岁1个月 | 2025年2月 | 1 |\n", "", 1)
        self.assertNotEqual(missing, text)
        with self.assertRaisesRegex(ValueError, "Missing or repeated retirement cohort"):
            lean_appendix_checks(missing)


if __name__ == "__main__":
    unittest.main()
