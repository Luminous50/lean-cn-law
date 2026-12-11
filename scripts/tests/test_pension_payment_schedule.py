"""Check the pension schedule's extraction, independent pin and corpus position."""

import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from corpus_sources import BODY_SEPARATOR, verify_official_corpus
from fetch_corpus import SPECS
from parsers import parse_unnumbered_decision
import pension_payment_schedule as schedule


class PensionPaymentScheduleTests(unittest.TestCase):
    def setUp(self):
        manifest = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))
        self.entry = next(entry for entry in manifest["corpora"] if entry["id"] == schedule.CORPUS_ID)
        self.path = ROOT / self.entry["local_file"]
        self.spec = next(spec for spec in SPECS if spec.id == schedule.CORPUS_ID)
        self.raw = self.path.read_bytes()
        _, self.appendix = schedule.split_appendix(self.raw.split(BODY_SEPARATOR)[1].decode("utf-8"))

    def source_html(self):
        rows = schedule.verify_appendix(self.appendix)
        contents = ["附件1", schedule.TITLE, "退休年龄", "计发月数", "退休年龄", "计发月数"]
        for left, right in zip(rows[:15], rows[16:]):
            contents.extend(map(str, left + right))
        contents.extend([*map(str, rows[15]), "附件2"])
        return '<div class="det_article">' + "".join(f"<p>{cell}</p>" for cell in contents) + "</div>"

    def test_extracts_two_printed_columns_in_age_order(self):
        self.assertEqual(schedule.extract_appendix(self.source_html()), self.appendix)

    def test_rejects_missing_cell_misordered_age_and_wrong_divisor(self):
        html = self.source_html()
        for old, new in [("<p>233</p>", ""), ("<p>56</p>", "<p>55</p>"),
                         ("<p>233</p>", "<p>232</p>"), ("<p>233</p>", "<p>0</p>")]:
            with self.subTest(old=old, new=new), self.assertRaises(ValueError):
                schedule.extract_appendix(html.replace(old, new, 1))

    def test_independent_pins_reject_rehashed_body_and_schedule_changes(self):
        for old, new, error in [("月标准为", "月标准不是", "official body"),
                                ("| 60 | 139 |", "| 60 | 138 |", "official pension schedule")]:
            with self.subTest(old=old), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                changed = self.raw.replace(old.encode(), new.encode(), 1)
                self.assertNotEqual(changed, self.raw)
                path = root / self.entry["local_file"]
                path.parent.mkdir()
                path.write_bytes(changed)
                entry = dict(self.entry, sha256=hashlib.sha256(changed).hexdigest())
                with self.assertRaisesRegex(ValueError, error):
                    verify_official_corpus(root, {"corpora": [entry]}, [self.spec])

    def test_section_six_formula_has_no_invented_article_number(self):
        body, = parse_unnumbered_decision(schedule.CORPUS_ID, self.path, self.entry["local_file"])
        self.assertEqual(body.article_no, 0)
        heading, formula = body.paragraphs[8:10]
        self.assertTrue(heading.text.startswith("六、改革基本养老金计发办法。"))
        self.assertEqual(formula.para_no, 10)
        self.assertIn("个人账户养老金月标准为个人账户储存额除以计发月数", formula.text)
        self.assertTrue(body.paragraphs[-1].text.startswith("本决定自发布之日起实施"))
        self.assertNotIn(schedule.TITLE, body.full_text)
