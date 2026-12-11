"""Exercise shard boundaries, persistent public section names and stale generated outputs."""
from pathlib import Path
import json
import re
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from build_skeleton import render_statute_files, render_statute_module, sync_generated_outputs
from parsers import ArticleId, parse_single_markdown, extract_refs_for_corpus

class StatuteShardTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        entries = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))["corpora"]
        cls.meta = next(e for e in entries if e["id"] == "civil_code_contracts")
        file = cls.meta["local_file"]
        cls.rows = parse_single_markdown(cls.meta["id"], ROOT / file, file)
        cls.company_meta = next(e for e in entries if e["id"] == "company_law")
        company_file = cls.company_meta["local_file"]
        cls.company_rows = parse_single_markdown("company_law", ROOT / company_file, company_file)

    def test_counts_imports_and_original_names(self):
        for size, count in ((119, 1), (120, 1), (121, 2), (526, 5)):
            files = render_statute_files(self.meta, self.rows[:size])
            main = files["CivilCodeContracts.lean"]
            self.assertEqual(len(files), count + 1)
            for i in range(1, count + 1):
                self.assertIn(f"import CnLaw.Generated.CivilCodeContracts.Part{i:03d}", main)
            parts = "\n".join(body for path, body in files.items() if "/" in path)
            self.assertEqual(parts.count(" : Sec :="), size)
            self.assertIn("def sec_463 : Sec", parts)
            self.assertIn(f"def sec_{462 + size} : Sec", parts)
            self.assertIn("def sections : List Sec", main)

    def test_inserted_identifier_and_numbering_across_boundary(self):
        from dataclasses import replace
        from build_skeleton import check_article_numbering
        rows = self.rows[:120] + [replace(self.rows[119], article_no=ArticleId(582, 1))] + self.rows[120:121]
        files = render_statute_files(self.meta, rows)
        self.assertIn("def sec_582_1 : Sec", files["CivilCodeContracts/Part002.lean"])
        self.assertEqual(check_article_numbering(self.meta["id"], rows, 463), [])
        self.assertTrue(check_article_numbering(self.meta["id"], self.rows[:120]+self.rows[121:122], 463))
        self.assertTrue(check_article_numbering(self.meta["id"], self.rows[:120]+self.rows[119:120], 463))
        self.assertTrue(check_article_numbering(self.meta["id"], self.rows[:119]+list(reversed(self.rows[119:121])), 463))

    def test_real_cross_shard_citation(self):
        law = self.meta["id"]
        lookup = {row.article_no: row for row in self.rows}
        refs = extract_refs_for_corpus({law: lookup})
        # Article 602 in Part002 explicitly refers to Article 510 in Part001.
        self.assertTrue(any(r.resolved and r.source_article == 602 and r.target_article == 510
                            and r.source_law_id == r.target_law_id == law for r in refs))
        files = render_statute_files(self.meta, self.rows)
        self.assertIn("def sec_602 : Sec", files["CivilCodeContracts/Part002.lean"])
        self.assertIn("def sec_510 : Sec", files["CivilCodeContracts/Part001.lean"])

    def test_company_law_preserves_declarations_and_aggregation(self):
        files = render_statute_files(self.company_meta, self.company_rows)
        part_paths = [f"CompanyLaw/Part{i:03d}.lean" for i in range(1, 4)]
        self.assertEqual(list(files), [*part_paths, "CompanyLaw.lean"])

        def declarations(source):
            return re.findall(r"^def sec_\d+ : Sec :=\n.*?\n\n", source, re.M | re.S)

        parts = [declarations(files[path]) for path in part_paths]
        self.assertEqual([len(part) for part in parts], [120, 120, 26])
        self.assertEqual(
            [declaration.splitlines()[0] for part in parts for declaration in part],
            [f"def sec_{number} : Sec :=" for number in range(1, 267)],
        )
        original = render_statute_module(self.company_meta, self.company_rows)
        self.assertEqual([declaration for part in parts for declaration in part], declarations(original))
        main = files["CompanyLaw.lean"]
        self.assertEqual(
            main.splitlines()[:3],
            [f"import CnLaw.Generated.CompanyLaw.Part{i:03d}" for i in range(1, 4)],
        )
        self.assertEqual(main[main.index("def sections_chunk_0"):], original[original.index("def sections_chunk_0"):])

    def test_company_law_cross_shard_citations(self):
        law = self.company_meta["id"]
        lookup = {row.article_no: row for row in self.company_rows}
        refs = extract_refs_for_corpus({law: lookup})
        resolved = {(r.source_article, r.target_article) for r in refs
                    if r.resolved and r.source_law_id == r.target_law_id == law}
        self.assertTrue({(120, 128), (251, 40)} <= resolved)

    def test_shrinking_inventory_only_flags_owned_shards(self):
        for module, meta, rows in (
            ("CivilCodeContracts", self.meta, self.rows),
            ("CompanyLaw", self.company_meta, self.company_rows),
        ):
            with self.subTest(module=module):
                self.check_shrinking_inventory(module, meta, rows)

    def check_shrinking_inventory(self, module, meta, rows):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            def outputs(count):
                return {root / path: body for path, body in render_statute_files(meta, rows[:count]).items()}

            full, short = outputs(241), outputs(240)
            sync_generated_outputs(root, full, check=False)
            third = root / module / "Part003.lean"
            unchanged = root / module / "Part002.lean"
            original_second = unchanged.read_bytes()
            self.assertIn(third, sync_generated_outputs(root, short, check=True))
            self.assertTrue(third.is_file())
            sync_generated_outputs(root, short, check=False)
            self.assertFalse(third.exists())
            third.write_text("-- Maintainer notes\n", encoding="utf-8")
            self.assertEqual(sync_generated_outputs(root, short, check=True), [])
            sync_generated_outputs(root, short, check=False)
            for check in (True, False):
                with self.assertRaisesRegex(ValueError, "Part003"):
                    sync_generated_outputs(root, full, check=check)
            self.assertEqual(third.read_text(encoding="utf-8"), "-- Maintainer notes\n")
            self.assertEqual(unchanged.read_bytes(), original_second)

    def test_linked_generated_ancestor_never_cleans_external_shards(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve()
            external = root / "external"
            real_shards = external / "Generated" / "CivilCodeContracts"
            real_shards.mkdir(parents=True)
            stale = real_shards / "Part007.lean"
            stale.write_bytes(b"-- Generated by scripts/build_skeleton.py; fixture")
            linked_ancestor = root / "CnLaw"
            try:
                linked_ancestor.symlink_to(external, target_is_directory=True)
            except (OSError, NotImplementedError):
                self.skipTest("Directory links unavailable")
            for check in (True, False):
                with self.subTest(check=check):
                    with self.assertRaisesRegex(ValueError, "linked shard directory"):
                        sync_generated_outputs(linked_ancestor / "Generated", {}, check=check)
                    self.assertTrue(stale.is_file())
