"""Citation deduplication must preserve validation outcomes and diagnoses."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from parsers import Article, Paragraph, extract_refs_for_corpus  # noqa: E402
from build_skeleton import build_fault_rows, build_reference_fault  # noqa: E402


def article(law_id, number, *paragraphs):
    return Article(
        law_id, number, f"第{number}条",
        [Paragraph(index, text) for index, text in enumerate(paragraphs, start=1)],
        [], "synthetic.md", number,
    )


class CitationDedupTests(unittest.TestCase):
    def references(self, words, *, with_target=True):
        law = {1: article("labor_contract_law", 1, words)}
        if with_target:
            law[2] = article("labor_contract_law", 2, "目标条文。")
        return extract_refs_for_corpus({"labor_contract_law": law})

    def test_scope_error_survives_valid_reference_in_both_orders(self):
        for words in (
            "本法第二条及本条例第二条。",
            "本条例第二条及本法第二条。",
        ):
            with self.subTest(words=words):
                refs = self.references(words)
                self.assertEqual(len(refs), 2)
                by_wording = {ref.words: ref for ref in refs}
                self.assertTrue(by_wording["本法第二条"].resolved)
                self.assertFalse(by_wording["本条例第二条"].resolved)
                self.assertIn("keyword mismatch", by_wording["本条例第二条"].resolution_note)
                self.assertEqual({(ref.target_article, ref.target_para) for ref in refs}, {(2, None)})

    def test_first_paragraph_previous_reference_cannot_hide_behind_self_reference(self):
        for words in ("本条第一款及前款。", "前款及本条第一款。"):
            with self.subTest(words=words):
                refs = self.references(words)
                self.assertEqual(len(refs), 2)
                by_wording = {ref.words: ref for ref in refs}
                self.assertTrue(by_wording["本条第一款"].resolved)
                self.assertFalse(by_wording["前款"].resolved)
                self.assertIn("paragraph 1", by_wording["前款"].resolution_note)
                self.assertEqual({(ref.target_article, ref.target_para) for ref in refs}, {(1, 1)})

    def test_distinct_errors_at_same_endpoint_survive_in_both_orders(self):
        for words in (
            "本法第二条及本条例第二条。",
            "本条例第二条及本法第二条。",
        ):
            with self.subTest(words=words):
                refs = self.references(words, with_target=False)
                self.assertEqual(len(refs), 2)
                self.assertTrue(all(not ref.resolved for ref in refs))
                self.assertEqual(len({ref.resolution_note for ref in refs}), 2)
                self.assertTrue(any("not found" in ref.resolution_note for ref in refs))
                self.assertTrue(any("keyword mismatch" in ref.resolution_note for ref in refs))

    def test_repeated_same_diagnosis_remains_one_reference(self):
        for words, with_target in (
            ("本条例第二条以及本条例第二条。", True),
            ("本法第二条以及本法第二条。", False),
            ("前款以及前款。", True),
        ):
            with self.subTest(words=words):
                refs = self.references(words, with_target=with_target)
                self.assertEqual(len(refs), 1)
                self.assertFalse(refs[0].resolved)

    def test_valid_alternative_wording_is_still_one_edge(self):
        refs = self.references("本法第二条及《中华人民共和国劳动合同法》第二条。")
        self.assertEqual(len(refs), 1)
        self.assertTrue(refs[0].resolved)
        self.assertEqual(refs[0].target_article, 2)

    def test_distinct_source_laws_articles_and_paragraphs_remain_separate(self):
        wording = "适用《中华人民共和国劳动合同法》第三条。"
        refs = extract_refs_for_corpus({
            "labor_contract_law": {
                1: article("labor_contract_law", 1, wording, wording),
                2: article("labor_contract_law", 2, wording),
                3: article("labor_contract_law", 3, "目标条文。"),
            },
            "company_law": {1: article("company_law", 1, wording)},
        })
        self.assertEqual(
            {(ref.source_law_id, ref.source_article, ref.source_para) for ref in refs},
            {("labor_contract_law", 1, 1), ("labor_contract_law", 1, 2),
             ("labor_contract_law", 2, 1), ("company_law", 1, 1)},
        )
        self.assertTrue(all(ref.resolved for ref in refs))
        self.assertEqual({(ref.target_law_id, ref.target_article) for ref in refs}, {("labor_contract_law", 3)})

    def test_distinct_diagnoses_reach_findings_with_stable_unique_ids(self):
        cases = (
            "本法第二条及本条例第二条。",
            "本条例第二条及本法第二条。",
            "本法第二条及本条例第二条，以及本法第二条及本条例第二条。",
        )
        expected_ids = None
        for words in cases:
            with self.subTest(words=words):
                refs = self.references(words, with_target=False)
                faults = [build_reference_fault(ref, "law") for ref in refs if not ref.resolved]
                rows = [row for row in build_fault_rows(faults) if row["basis"] == "mechanical"]
                self.assertEqual(len(rows), 2)
                self.assertEqual(len({row["id"] for row in rows}), 2)
                self.assertEqual({row["words"] for row in rows}, {"本法第二条", "本条例第二条"})
                self.assertTrue(all(row["reviewStatus"] == "underReview" for row in rows))
                ids = {row["explanation_zh"]: row["id"] for row in rows}
                if expected_ids is None:
                    expected_ids = ids
                else:
                    self.assertEqual(ids, expected_ids)

    def test_valid_reference_does_not_remove_the_error_finding(self):
        refs = self.references("本法第二条及本条例第二条。")
        faults = [build_reference_fault(ref, "law") for ref in refs if not ref.resolved]
        rows = [row for row in build_fault_rows(faults) if row["basis"] == "mechanical"]
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["words"], "本条例第二条")
        self.assertIn("keyword mismatch", rows[0]["explanation_zh"])


if __name__ == "__main__":
    unittest.main()
