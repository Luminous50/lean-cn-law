"""Check that the generated skeleton and dated windows honor repeal scope."""
from pathlib import Path
import re
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_skeleton import (
    partition_resolved_refs,
    render_skeleton_proofs,
    render_statute_files,
    statute_repealed_locations,
)
from dated_references import collect_dated_reference_data, collect_repeal_rows
from parsers import Article, ExtractedRef, Paragraph


class RepealSkeletonTests(unittest.TestCase):
    def setUp(self):
        law = "civil_code_contracts"
        meta = {
            "id": law,
            "title_zh": "测试文本",
            "title_en": "Test text",
            "norm_level": "nationalLaw",
            "enacted_date": "2020-01-01",
            "effective_date": "2020-01-01",
            "local_file": "synthetic.md",
            "china_law_path": "",
            "expected_start_article": 1,
        }
        first = Paragraph(1, "有以下两项：", ["（一）第一项。\n1. 第一目。\n2. 第二目。", "（二）第二项。"])
        second = Paragraph(2, "第二款。")
        articles = [
            Article(law, 1, "第一条", [first], [], "synthetic.md", 1),
            Article(law, 2, "第二条", [first, second], [], "synthetic.md", 7),
            Article(law, 3, "第三条", [first, second], [], "synthetic.md", 14),
            Article(law, 4, "第四条", [first, second], [], "synthetic.md", 21),
            Article(law, 5, "第五条", [first, second], [], "synthetic.md", 28),
            Article(law, 6, "第六条", [first], [], "synthetic.md", 35),
        ]
        authority = {"id": "authority", "effective_date": "2025-01-01"}
        common = {"authority_id": "authority", "authority_article": 1, "effective_date": "2025-01-01"}
        meta["repealed_paragraphs"] = [
            dict(common, article=1, paragraph=1, path=[1, 1]),
            dict(common, article=2, paragraph=1, path=[1, 1, 1]),
            dict(common, article=2, paragraph=2),
            dict(common, article=3, paragraph=1, path=[1]),
            dict(common, article=3, paragraph=2),
            dict(common, article=4, paragraph=2, path=[]),
            dict(common, article=6, paragraph=1, path=[]),
        ]
        editions = [meta, authority]
        statutes = {
            law: {article.article_no: article for article in articles},
            "authority": {1: Article("authority", 1, "第一条", [first], [], "authority.md", 1)},
        }
        self.meta, self.articles, self.editions, self.statutes = meta, articles, editions, statutes

    def test_skeleton_status_respects_repeal_path_scope(self):
        law = self.meta["id"]
        rows, legacy = collect_repeal_rows(self.editions, self.statutes, {law, "authority"})
        self.assertEqual(legacy, {(law, 2, 2), (law, 3, 1), (law, 3, 2)})
        endpoints, _, windows = collect_dated_reference_data(self.editions, self.statutes, rows, [])
        self.assertFalse(any(key[0] == law and key[1] in (4, 6) for key in endpoints))
        self.assertEqual(
            {(base, path): window for (_, rank, base, _, path), window in windows.items() if rank == 1},
            dict.fromkeys(
                [(1, (1, 1)), (2, (1, 1, 1)), (2, (2,)), (3, (1,)), (3, (2,)), (4, ()), (6, ())],
                (20200101, (20250101, "repealed")),
            ),
        )

        for split, filename in (
            (False, "CivilCodeContracts.lean"),
            (True, "CivilCodeContracts/Part001.lean"),
        ):
            with self.subTest(split=split):
                source = render_statute_files(self.meta, self.articles, split_contracts=split)[filename]
                self.assertEqual(
                    re.findall(
                        r"articleNo := (\d+)\n    status := Status\.(\w+)\n    subs := (.*)",
                        source,
                    ),
                    [
                        ("1", "inForce", '[("1", Status.inForce)]'),
                        ("2", "inForce", '[("1", Status.inForce), ("2", Status.repealed)]'),
                        ("3", "repealed", '[("1", Status.repealed), ("2", Status.repealed)]'),
                        ("4", "repealed", '[("1", Status.repealed), ("2", Status.repealed)]'),
                        ("5", "inForce", '[("1", Status.inForce), ("2", Status.inForce)]'),
                        ("6", "repealed", '[("1", Status.repealed)]'),
                    ],
                )

    def test_generated_reference_lists_follow_skeleton_status(self):
        law = self.meta["id"]
        refs = [
            ExtractedRef(law, source, source_para, law, target, target_para, words, resolved=True)
            for source, source_para, target, target_para, words in [
                (1, 1, 2, 1, "deep scope leaves both paragraphs current"),
                (5, 1, 2, None, "one current paragraph leaves article current"),
                (5, 1, 3, None, "all paragraphs repealed at target"),
                (3, 1, 5, 1, "whole paragraph repealed at source"),
                (5, 1, 3, 2, "whole paragraph repealed at target"),
                (5, 1, 4, None, "article repealed at target"),
                (4, 1, 5, 1, "article repealed over the source paragraph"),
                (5, 1, 4, 2, "article repealed over the target paragraph"),
            ]
        ]
        locations = {(law, art, para) for art, para in statute_repealed_locations(self.meta, self.articles)}
        current, historical = partition_resolved_refs(refs, locations)
        self.assertEqual(current, refs[:2])
        self.assertEqual(historical, refs[2:])
        rows, _ = collect_repeal_rows(self.editions, self.statutes, {law, "authority"})
        self.assertEqual(
            collect_dated_reference_data(self.editions, self.statutes, rows, historical),
            collect_dated_reference_data(self.editions, self.statutes, rows, refs[3:5]),
        )
        proofs = render_skeleton_proofs(
            [self.meta], self.statutes, {law: self.articles}, current, historical,
        )
        current_lean, historical_lean = proofs.split("def historicalRefs : List Ref := [", 1)
        self.assertEqual(re.findall(r'words := "([^"]+)"', current_lean), [ref.words for ref in refs[:2]])
        self.assertEqual(re.findall(r'words := "([^"]+)"', historical_lean), [ref.words for ref in refs[2:]])
