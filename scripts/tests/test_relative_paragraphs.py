"""Counted preceding-paragraph citations must use real paragraph structure."""

from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from parsers import (  # noqa: E402
    Article,
    Paragraph,
    child_paths,
    extract_refs_for_corpus,
    parse_china_law_dir,
    parse_single_markdown,
)


class RelativeParagraphTests(unittest.TestCase):
    def references(self, paragraphs):
        article = Article("labor_contract_law", 1, "第一条", paragraphs, [], "synthetic.md", 1)
        return extract_refs_for_corpus({"labor_contract_law": {1: article}})

    def test_count_variants_expand_all_preceding_paragraphs(self):
        for numeral, count in (("二", 2), ("两", 2), ("三", 3), ("四", 4)):
            with self.subTest(numeral=numeral):
                paragraphs = [Paragraph(n, "前置正文。") for n in range(1, count + 1)]
                paragraphs.append(Paragraph(count + 1, f"适用前{numeral}款规定。"))
                refs = self.references(paragraphs)
                self.assertEqual([ref.target_para for ref in refs], list(range(1, count + 1)))
                self.assertTrue(all(ref.resolved and not ref.is_external for ref in refs))
                self.assertEqual({ref.words for ref in refs}, {f"前{numeral}款"})

    def test_noninitial_range_is_relative_to_current_paragraph(self):
        paragraphs = [Paragraph(n, "前置正文。") for n in range(1, 5)]
        paragraphs.append(Paragraph(5, "应以前两款规定为依据。"))
        refs = self.references(paragraphs)
        self.assertEqual([ref.target_para for ref in refs], [3, 4])
        self.assertTrue(all(ref.resolved for ref in refs))

    def test_citation_inside_item_uses_its_owning_paragraph(self):
        paragraphs = [Paragraph(1, "第一款。"), Paragraph(2, "第二款。")]
        paragraphs.append(Paragraph(
            3, "条件如下：", ["（一）适用前两款规定。", "（二）其他条件。尚须依前两款办理。"],
        ))
        refs = self.references(paragraphs)
        self.assertEqual([ref.target_para for ref in refs], [1, 2])
        self.assertEqual({ref.source_para for ref in refs}, {3})

    def test_explicit_citations_and_counted_range_share_existing_edges(self):
        refs = self.references([
            Paragraph(1, "第一款。"), Paragraph(2, "第二款。"),
            Paragraph(3, "适用本条第一款、第二款以及前两款规定。"),
        ])
        self.assertEqual([ref.target_para for ref in refs], [1, 2])
        self.assertTrue(all(ref.resolved for ref in refs))

    def test_invalid_ranges_emit_one_unresolved_record_without_clamping(self):
        cases = (
            [Paragraph(1, "适用前两款规定。")],
            [Paragraph(1, "第一款。"), Paragraph(2, "适用前二款规定。")],
            [Paragraph(1, "第一款。"), Paragraph(2, "适用前零款规定。")],
            [Paragraph(1, "第一款。"), Paragraph(2, "适用前一万款规定。")],
            [Paragraph(1, "第一款。"), Paragraph(2, "第二款。"), Paragraph(4, "适用前两款规定。")],
        )
        for paragraphs in cases:
            with self.subTest(text=paragraphs[-1].text):
                refs = self.references(paragraphs)
                self.assertEqual(len(refs), 1)
                self.assertFalse(refs[0].resolved)
                self.assertFalse(refs[0].is_external)
                self.assertEqual(refs[0].target_para, 0)
                self.assertIn("consecutive preceding paragraphs", refs[0].resolution_note)

    def test_invalid_range_cannot_disappear_behind_valid_self_reference(self):
        refs = self.references([Paragraph(1, "本条第一款以及前两款规定。")])
        self.assertEqual({(ref.target_para, ref.resolved) for ref in refs}, {(1, True), (0, False)})

    def test_existing_single_previous_paragraph_is_unchanged(self):
        refs = self.references([Paragraph(1, "正文。"), Paragraph(2, "适用前款规定。")])
        self.assertEqual([(ref.target_para, ref.words, ref.resolved) for ref in refs], [(1, "前款", True)])


class ItemStructureTests(unittest.TestCase):
    def parse(self, text, directory_format):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "第001条.md"
            path.write_text(text, encoding="utf-8")
            if directory_format:
                return parse_china_law_dir("labor_contract_law", root)[0]
            return parse_single_markdown("labor_contract_law", path, path.name)[0]

    def test_ascii_and_fullwidth_items_do_not_become_paragraphs(self):
        for directory_format in (False, True):
            for first, second in (("(一)", "(二)"), ("（一）", "（二）"), ("(一)", "（二）")):
                with self.subTest(directory_format=directory_format, first=first, second=second):
                    article = self.parse(
                        f"第一条 第一款列项：\n{first}第一项。\n{second}第二项。\n"
                        "1.子目。\n第二款正文。\n适用前两款规定。\n",
                        directory_format,
                    )
                    self.assertEqual(len(article.paragraphs), 3)
                    self.assertEqual(len(article.paragraphs[0].items), 2)
                    self.assertEqual(child_paths(article), [[1, 1], [1, 2], [1, 2, 1]])
                    self.assertTrue(article.paragraphs[0].items[0].startswith(first))
                    refs = extract_refs_for_corpus({"labor_contract_law": {1: article}})
                    self.assertEqual([(ref.source_para, ref.target_para) for ref in refs], [(3, 1), (3, 2)])

    def test_mismatched_parentheses_are_not_accepted_as_item_labels(self):
        for directory_format in (False, True):
            article = self.parse("第一条 正文。\n(一）错配括号。\n（二)错配括号。\n", directory_format)
            self.assertEqual(len(article.paragraphs), 3)
            self.assertTrue(all(not paragraph.items for paragraph in article.paragraphs))


class CurrentCorpusRelativeParagraphTests(unittest.TestCase):
    def test_official_contract_interpretation_items_preserve_three_paragraphs(self):
        law_id = "civil_code_contract_general_interp"
        path = f"corpus/{law_id}.md"
        articles = {article.article_no: article for article in parse_single_markdown(law_id, ROOT / path, path)}
        article = articles[16]
        self.assertEqual(len(article.paragraphs), 3)
        self.assertEqual(len(article.paragraphs[0].items), 5)
        self.assertEqual(child_paths(article), [[1, n] for n in range(1, 6)])
        refs = [ref for ref in extract_refs_for_corpus({law_id: articles}) if ref.source_article == 16 and ref.source_para == 3]
        self.assertEqual([(ref.target_article, ref.target_para, ref.resolved) for ref in refs], [(16, 1, True), (16, 2, True)])

    def test_criminal_and_company_counted_references(self):
        cases = (
            ("criminal_law_general", 17, 4, [1, 2, 3]),
            ("company_law", 57, 5, [1, 2, 3, 4]),
            ("company_law", 189, 3, [1, 2]),
        )
        for law_id, number, paragraph, expected in cases:
            with self.subTest(law_id=law_id, article=number):
                path = f"corpus/{law_id}.md"
                articles = {article.article_no: article for article in parse_single_markdown(law_id, ROOT / path, path)}
                refs = [ref for ref in extract_refs_for_corpus({law_id: articles})
                        if ref.source_article == number and ref.source_para == paragraph]
                self.assertEqual([ref.target_para for ref in refs], expected)
                self.assertTrue(all(ref.resolved and ref.target_article == number for ref in refs))


if __name__ == "__main__":
    unittest.main()
