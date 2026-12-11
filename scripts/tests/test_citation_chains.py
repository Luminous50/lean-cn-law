"""Conjunctions must preserve the scope of article and paragraph chains."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from parsers import Article, Paragraph, child_paths, extract_refs_for_corpus, parse_single_markdown  # noqa: E402


def article(number, *paragraphs):
    return Article(
        "labor_contract_law", number, f"第{number}条",
        [Paragraph(index, text) for index, text in enumerate(paragraphs, start=1)],
        [], "synthetic.md", number,
    )


class CitationChainTests(unittest.TestCase):
    def references(self, wording):
        articles = {
            1: article(1, "第一款。", "第二款。", "第三款。"),
            2: article(2, "正文。"),
            3: article(3, "正文。"),
            4: article(4, wording),
        }
        return extract_refs_for_corpus({"labor_contract_law": articles})

    def test_ji_keeps_paragraph_only_and_article_targets_in_scope(self):
        refs = self.references("适用本法第一条第一款及第二款、第三款以及第二条。")
        self.assertEqual([(ref.target_article, ref.target_para) for ref in refs], [(1, 1), (1, 2), (1, 3), (2, None)])
        self.assertTrue(all(ref.resolved for ref in refs))

    def test_ji_item_qualifiers_do_not_cut_off_later_articles(self):
        refs = self.references("适用本法第一条第一款及第二款第（一）项及第（二）项及第二条、第三条。")
        self.assertEqual([(ref.target_article, ref.target_para) for ref in refs], [(1, 1), (1, 2), (2, None), (3, None)])
        self.assertTrue(all(ref.resolved for ref in refs))

    def test_this_article_paragraph_chain_accepts_ji(self):
        articles = {1: article(1, "第一款。", "第二款。", "第三款。", "适用本条第一款及第二款和第三款。")}
        refs = extract_refs_for_corpus({"labor_contract_law": articles})
        self.assertEqual([(ref.source_para, ref.target_para) for ref in refs], [(4, 1), (4, 2), (4, 3)])

    def test_missing_later_paragraph_remains_unresolved(self):
        refs = self.references("适用本法第一条第一款及第四款。")
        self.assertEqual([(ref.target_para, ref.resolved) for ref in refs], [(1, True), (4, False)])

    def test_chain_stops_at_sentence_or_non_citation_wording(self):
        for wording, expected in (
            ("本法第一条及第二条。第三条另有规定。", [(1, None), (2, None)]),
            ("本法第一条及其实施规定。第二条另有规定。", [(1, None)]),
        ):
            with self.subTest(wording=wording):
                refs = self.references(wording)
                self.assertEqual([(ref.target_article, ref.target_para) for ref in refs], expected)

    def test_official_construction_interpretation_keeps_both_contract_paragraphs(self):
        corpora = {}
        for law_id in ("civil_code_general", "civil_code_contracts", "construction_contract_interp1"):
            path = f"corpus/{law_id}.md"
            corpora[law_id] = {item.article_no: item for item in parse_single_markdown(law_id, ROOT / path, path)}
        refs = [ref for ref in extract_refs_for_corpus(corpora)
                if (ref.source_law_id, ref.source_article, ref.source_para) == ("construction_contract_interp1", 1, 2)]
        self.assertEqual(
            [(ref.target_law_id, ref.target_article, ref.target_para) for ref in refs],
            [("civil_code_general", 153, 1), ("civil_code_contracts", 791, 2), ("civil_code_contracts", 791, 3)],
        )
        self.assertTrue(all(ref.resolved and not ref.is_external for ref in refs))
        self.assertEqual({ref.words for ref in refs}, {"民法典第一百五十三条第一款及第七百九十一条第二款、第三款"})

    def test_labor_arbitration_law_numbering_and_references(self):
        corpora = {}
        for law_id in ("labor_arbitration_law", "labor_dispute_interp1"):
            path = f"corpus/{law_id}.md"
            corpora[law_id] = {item.article_no: item for item in parse_single_markdown(law_id, ROOT / path, path)}
        law = corpora["labor_arbitration_law"]
        self.assertEqual(list(law), list(range(1, 55)))
        self.assertEqual([p.para_no for p in law[27].paragraphs], [1, 2, 3, 4])
        refs = extract_refs_for_corpus(corpora)
        art27 = [r for r in refs if (r.source_law_id, r.source_article) == ("labor_arbitration_law", 27)]
        self.assertEqual(
            {(r.source_para, r.target_law_id, r.target_article, r.target_para) for r in art27},
            {(p, "labor_arbitration_law", 27, 1) for p in (2, 3, 4)},
        )
        interp13 = [r for r in refs if (r.source_law_id, r.source_article, r.target_law_id)
                    == ("labor_dispute_interp1", 13, "labor_arbitration_law")]
        self.assertEqual([(r.source_para, r.target_article) for r in interp13], [(1, 16), (3, 16)])
        self.assertTrue(all(r.resolved and not r.is_external for r in art27 + interp13))

    def test_labor_arbitration_case_rules_article_50(self):
        corpora = {}
        for law_id in ("labor_arbitration_law", "labor_arbitration_case_rules"):
            path = f"corpus/{law_id}.md"
            corpora[law_id] = {item.article_no: item for item in parse_single_markdown(law_id, ROOT / path, path)}
        law = corpora["labor_arbitration_law"]
        rules = corpora["labor_arbitration_case_rules"]
        self.assertEqual(list(rules), list(range(1, 82)))
        self.assertEqual(child_paths(law[47]), [[1, 1], [1, 2]])
        self.assertEqual([p.para_no for p in rules[50].paragraphs], [1, 2, 3, 4])
        art50 = [r for r in extract_refs_for_corpus(corpora) if
                 (r.source_law_id, r.source_article, r.target_law_id) ==
                 ("labor_arbitration_case_rules", 50, "labor_arbitration_law")]
        self.assertEqual([(r.source_para, r.target_article) for r in art50], [(1, 47), (3, 47)])
        self.assertTrue(all(r.resolved and not r.is_external for r in art50))
    def test_construction_wage_regulation_article_paths_and_citations(self):
        regulation = "migrant_worker_wage_payment_regulation"
        interpretation = "construction_contract_interp2"
        corpora = {}
        for law_id in (regulation, interpretation):
            path = f"corpus/{law_id}.md"
            corpora[law_id] = {item.article_no: item for item in parse_single_markdown(law_id, ROOT / path, path)}
        law = corpora[regulation]
        self.assertEqual(list(law), list(range(1, 65)))
        self.assertEqual([p.para_no for p in law[29].paragraphs], [1, 2, 3])
        self.assertEqual([p.para_no for p in law[30].paragraphs], [1, 2, 3, 4])
        refs = [r for r in extract_refs_for_corpus(corpora) if r.target_law_id == regulation]
        named = [r for r in refs if (r.source_law_id, r.source_article) == (interpretation, 8)]
        self.assertEqual([(r.source_para, r.target_article, r.target_para) for r in named],
                         [(1, n, None) for n in (29, 30, 36, 37)])
        self.assertIn((regulation, 35, 1, 24), [
            (r.source_law_id, r.source_article, r.source_para, r.target_article) for r in refs
        ])
        self.assertTrue(all(r.resolved and not r.is_external for r in refs))


if __name__ == "__main__":
    unittest.main()
