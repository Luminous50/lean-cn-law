"""Unit tests for scripts/national_batch_audit.py anti-FP filters and detectors."""

from __future__ import annotations

import pathlib
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

import national_batch_audit as nba  # noqa: E402
from parsers import Article, Paragraph  # noqa: E402


def _make_statute(short: str, texts: dict[int, str], dept: str = "民法商法") -> nba.StatuteRecord:
    arts = {
        n: Article(
            law_id=short,
            article_no=n,
            header_raw=f"第{n}条",
            paragraphs=[Paragraph(para_no=1, text=t, line_no=1)],
            open_texture=[],
            source_file=f"法律/{short}/第{n:03d}条.md",
            line_no=1,
        )
        for n, t in texts.items()
    }
    return nba.StatuteRecord(
        serial=1,
        department=dept,
        title=f"中华人民共和国{short}",
        short_title=short,
        mirror_path=f"法律/{short}",
        catalog_effective="2025-01-01",
        catalog_repeal="",
        mirror_effective="2025-01-01",
        date_source="readme",
        repealed_in_mirror=False,
        sha256="0" * 64,
        articles=arts,
    )


class NationalBatchAuditTests(unittest.TestCase):
    def test_repeal_clause_and_labor_contract_law_not_false_positives(self) -> None:
        s = _make_statute(
            "测试法",
            {
                1: "本法自2021年1月1日起施行。《中华人民共和国合同法》同时废止。",
                2: "用人单位应当依照劳动合同法第四十六条履行义务。",
                3: "本法施行前依照《中华人民共和国继承法》订立的协议继续有效。",
                4: "依据香港法例《婚姻法律程序与财产条例》作出的命令。",
            },
        )
        faults, stats = nba.audit_statutes([s])
        self.assertEqual([f for f in faults if f["kind"] == "refToInactive"], [])
        self.assertGreaterEqual(stats["filter_stats"].get("repeal_declaration_filtered", 0), 1)
        self.assertGreaterEqual(stats["filter_stats"].get("transitional_ref_filtered", 0), 1)

    def test_live_repealed_citation_and_mixed_parens_coalesced(self) -> None:
        s = _make_statute(
            "示例法",
            {
                1: "政府采购合同适用合同法。",
                2: "（一)违反本法第九十九条规定的，由工商行政管理部门处罚。",
            },
        )
        faults, _ = nba.audit_statutes([s])
        kinds = [f["kind"] for f in faults]
        self.assertEqual(kinds.count("refToInactive"), 1)
        self.assertEqual(kinds.count("punctuation"), 1)  # coalesced, not double-counted
        self.assertEqual(kinds.count("danglingRef"), 1)
        self.assertEqual(kinds.count("staleName"), 1)

    def test_stale_institution_boundary_guards_and_eco_repeals(self) -> None:
        self.assertIn("清洁生产促进法", nba.REPEALED_STATUTES)
        self.assertIn("放射性污染防治法", nba.REPEALED_STATUTES)
        # Current 2026 wording must NOT trigger abolished ministry "环境保护部"
        self.assertIsNone(nba.match_stale_institution("军队生态环境保护部门依法负责军队生态环境保护工作。"))
        self.assertIsNone(nba.match_stale_institution("县级以上地方人民政府环境保护部门负责监督管理。"))
        # Genuine abolished ministry reference MUST still trigger
        hit = nba.match_stale_institution("环境保护部会同国务院有关部门制定国家标准。")
        self.assertIsNotNone(hit)
        assert hit is not None
        self.assertEqual(hit[0], "环境保护部")


if __name__ == "__main__":
    unittest.main()
