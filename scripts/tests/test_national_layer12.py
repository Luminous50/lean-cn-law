"""Unit tests for the 300-statute Layer-1 skeleton & Layer-2 Norm IR compilers."""

from __future__ import annotations

import json
import pathlib
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from build_national_skeleton import DEPT_SPECS, format_sec_def, sec_name_for  # noqa: E402
from national_norm_extract import art_key, extract_json_object, validate_norm  # noqa: E402
from parsers import Article, Paragraph  # noqa: E402
from verify_national import collect_declared_theorems, national_lean_files, parse_audit_file  # noqa: E402


class TestNationalLayer12(unittest.TestCase):
    def test_skeleton_index_covers_all_300_live_statutes(self) -> None:
        idx_path = ROOT / "reports" / "national_300_skeleton_index.json"
        self.assertTrue(idx_path.is_file(), "Missing reports/national_300_skeleton_index.json")
        data = json.loads(idx_path.read_text(encoding="utf-8"))
        self.assertEqual(data["totals"]["live_statutes"], 300)
        self.assertGreaterEqual(data["totals"]["articles_and_bodies"], 23257)
        self.assertGreaterEqual(data["totals"]["paragraphs"], 37866)
        self.assertEqual(len(data["statutes"]), 300)
        self.assertEqual(len(data["departments"]), len(DEPT_SPECS))
        law_ids = [s["law_id"] for s in data["statutes"]]
        self.assertEqual(len(law_ids), len(set(law_ids)), "Duplicate law_id in skeleton index")

    def test_national_axiom_audit_covers_all_declared_theorems(self) -> None:
        files = national_lean_files()
        self.assertGreaterEqual(len(files), 350)
        declared = collect_declared_theorems(files)
        audited = parse_audit_file(ROOT / "CnLawNational" / "AxiomAudit.lean")
        self.assertEqual(declared - audited, set())

    def test_sec_name_and_format(self) -> None:
        self.assertEqual(sec_name_for(47), "s_47")
        self.assertEqual(sec_name_for("17_1"), "s_17_1")
        art = Article(
            law_id="cn_06_015",
            article_no=47,
            header_raw="第四十七条",
            paragraphs=[Paragraph(para_no=1, text="经济补偿按劳动者在本单位工作的年限支付。", line_no=3)],
            open_texture=[],
            source_file="法律/劳动合同法/第47条.md",
            line_no=1,
        )
        defn = format_sec_def("cn_06_015", art)
        self.assertIn("def s_47 : Sec :=", defn)
        self.assertIn('("1", .inForce)', defn)

    def test_validate_norm_fail_closed_gates(self) -> None:
        art = Article(
            law_id="cn_06_015",
            article_no=47,
            header_raw="第四十七条",
            paragraphs=[
                Paragraph(para_no=1, text="经济补偿按劳动者在本单位工作的年限，每满一年支付一个月工资的标准向劳动者支付。", line_no=3),
                Paragraph(para_no=2, text="劳动者月工资高于三倍的，向其支付经济补偿的年限最高不超过十二年。", line_no=5),
            ],
            open_texture=[],
            source_file="法律/劳动合同法/第47条.md",
            line_no=1,
        )
        amap = {art_key(art.article_no): art}

        # Valid norm passes
        ok, err = validate_norm(
            {
                "article": "47",
                "para": 1,
                "kind": "duty",
                "who": "用人单位",
                "what": "按工作年限支付经济补偿",
                "quote": "每满一年支付一个月工资的标准向劳动者支付。",
            },
            "cn_06_015",
            amap,
        )
        self.assertIsNone(err)
        self.assertIsNotNone(ok)

        # Cross-paragraph quote misattribution MUST be rejected fail-closed
        bad, err = validate_norm(
            {
                "article": "47",
                "para": 1,
                "kind": "duty",
                "who": "用人单位",
                "what": "最高不超过十二年",
                "quote": "向其支付经济补偿的年限最高不超过十二年",
            },
            "cn_06_015",
            amap,
        )
        self.assertIsNone(bad)
        self.assertEqual(err, "quote_mismatch")

        # Unknown paragraph MUST be rejected fail-closed
        bad2, err2 = validate_norm(
            {
                "article": "47",
                "para": 9,
                "kind": "duty",
                "who": "用人单位",
                "what": "支付补偿",
                "quote": "每满一年支付一个月工资",
            },
            "cn_06_015",
            amap,
        )
        self.assertIsNone(bad2)
        self.assertTrue((err2 or "").startswith("unknown_para"))

        # Unknown kind MUST be rejected fail-closed
        bad3, err3 = validate_norm(
            {
                "article": "47",
                "para": 1,
                "kind": "invented_kind",
                "who": "用人单位",
                "what": "支付补偿",
                "quote": "每满一年支付一个月工资",
            },
            "cn_06_015",
            amap,
        )
        self.assertIsNone(bad3)
        self.assertTrue((err3 or "").startswith("unknown_kind"))

    def test_extract_json_object_handles_fences(self) -> None:
        raw = '```json\n{"norms": [{"article": "1"}]}\n```'
        parsed = extract_json_object(raw)
        self.assertEqual(len(parsed["norms"]), 1)


if __name__ == "__main__":
    unittest.main()
