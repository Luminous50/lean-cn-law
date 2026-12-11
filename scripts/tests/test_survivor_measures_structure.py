"""Keep the four pension tiers inside Article 5(i), not as independent paragraphs."""
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from parsers import child_paths, parse_single_markdown


CORPUS_ID = "enterprise_pension_survivor_measures"
CORPUS_FILE = Path("corpus") / f"{CORPUS_ID}.md"


class SurvivorMeasuresStructureTests(unittest.TestCase):
    def test_art5_item_and_paragraph_boundaries(self):
        articles = parse_single_markdown(CORPUS_ID, ROOT / CORPUS_FILE, str(CORPUS_FILE))
        self.assertEqual([a.article_no for a in articles], list(range(1, 11)))
        art5 = articles[4]
        self.assertEqual(len(art5.paragraphs), 2)
        self.assertEqual(child_paths(art5), [[1, 1], [1, 2]])
        active, retired = art5.paragraphs[0].items
        self.assertEqual(len(active.splitlines()), 5)
        self.assertTrue(active.splitlines()[-1].startswith("缴费年限15年以上"))
        self.assertTrue(retired.startswith("(二)退休人员"))
        self.assertEqual(len(retired.splitlines()), 1)
        self.assertTrue(art5.paragraphs[1].text.startswith("本条所述缴费年限"))

    def test_missing_continuation_does_not_consume_next_numbered_item(self):
        raw = (ROOT / CORPUS_FILE).read_text(encoding="utf-8")
        raw = "\n".join(line for line in raw.splitlines() if not line.startswith("缴费年限15年以上"))
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / CORPUS_FILE.name
            path.write_text(raw, encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "missing an item continuation block"):
                parse_single_markdown(CORPUS_ID, path, str(CORPUS_FILE))
