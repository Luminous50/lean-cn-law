"""Verify offline citation diagnostics against pinned real and synthetic texts."""

from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from citation_evidence_gaps import query


SOURCE = "labor_contract_law_impl"
OLD = "labor_contract_law_test_old"
CURRENT = "labor_contract_law"


def run_cli(root, day, paragraph=1):
    return subprocess.run(
        [sys.executable, str(ROOT / "scripts/citation_evidence_gaps.py"),
         "--root", str(root), "--source", SOURCE, "--article", "6",
         "--paragraph", str(paragraph), "--as-of", day],
        capture_output=True, encoding="utf-8", check=False,
    )


class RealCitationTests(unittest.TestCase):
    def test_real_citation_reports_evidence_at_cutover(self):
        before = run_cli(ROOT, "2013-06-30")
        self.assertEqual(before.returncode, 0, before.stderr)
        self.assertEqual(json.loads(before.stdout)["gaps"], [])

        after = run_cli(ROOT, "2013-07-01")
        self.assertEqual(after.returncode, 0, after.stderr)
        report = json.loads(after.stdout)
        self.assertEqual(report["source"]["file"], "corpus/labor_contract_law_impl.md")
        self.assertEqual(report["source"]["path"], [1])
        gap = next(g for g in report["gaps"] if g["parsed_target"]["article"] == 82)
        self.assertEqual(gap["citation"], {
            "line": 23, "text": "劳动合同法第八十二条", "document_number": None,
        })
        self.assertEqual(gap["code"], "target_edition_unresolved")
        self.assertEqual(gap["endpoint"], "target")
        self.assertEqual(gap["missing"], "provision_mapping")
        self.assertEqual(gap["status_zh"], "待查")
        self.assertIn("对应关系", gap["reason_zh"])
        self.assertEqual(gap["parsed_target"]["edition"], CURRENT)
        self.assertEqual(gap["parsed_target"]["file"], "corpus/labor_contract_law.md")
        self.assertEqual(gap["from_position"]["edition"], "labor_contract_law_2007")
        self.assertEqual(gap["from_position"]["file"], "corpus/labor_contract_law_2007.md")
        self.assertEqual(
            {e["edition"]: (e["effective_date"], e["recorded_end_date"]) for e in gap["editions"]},
            {CURRENT: ("2013-07-01", None), "labor_contract_law_2007": ("2008-01-01", "2013-07-01")},
        )
        event, = gap["events"]
        self.assertEqual(event["event_id"], "labor_contract_law_2012_amendment")
        self.assertEqual(event["effective"], "2013-07-01")
        self.assertTrue(event["source_url"].startswith("https://"))
        self.assertEqual({row["from"][0][1] for row in event["changes"]}, {57, 63, 66, 92})
        self.assertEqual(after.stdout, run_cli(ROOT, "2013-07-01").stdout)


class SyntheticCitationTests(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.corpus = self.root / "corpus"
        self.corpus.mkdir()
        self.source = self.edition(SOURCE, "2008-09-18", "第六条　依照劳动合同法第八十二条办理。")
        self.old = self.edition(OLD, "2008-01-01", "第八十二条　测试条文。")
        self.old["historical_edition_of"] = CURRENT
        self.current = self.edition(CURRENT, "2013-07-01", "第八十二条　测试条文。")
        self.manifest = {"corpora": [self.source, self.current], "historical_editions": [self.old]}
        self.event = {
            "event_id": "test_amendment",
            "kind": "amendment",
            "decided": "2012-12-28",
            "effective": "2013-07-01",
            "source_url": "https://example.invalid/amendment",
            "old_editions": [OLD],
            "new_editions": [CURRENT],
            "changes": [{"from": [[OLD, 82, 0, []]], "to": [[CURRENT, 82, 0, []]]}],
        }

    def edition(self, ident, effective, text):
        raw = f"# 测试资料\n\n{text}\n".encode()
        path = self.corpus / f"{ident}.md"
        path.write_bytes(raw)
        return {
            "id": ident, "effective_date": effective,
            "local_file": f"corpus/{path.name}", "sha256": sha256(raw).hexdigest(),
            "source_url": "https://example.invalid/test-edition",
        }

    def write_data(self, events):
        for name, value in (("manifest", self.manifest), ("edition_events", events)):
            (self.corpus / f"{name}.json").write_text(json.dumps(value), encoding="utf-8")

    def gaps(self, day):
        return query(self.root, SOURCE, 6, 0, 1, day)["gaps"]

    def test_known_archive_with_missing_end_date(self):
        # An enactment supplies the old start but does not close its window.
        enactment = dict(self.event, event_id="test_enactment", kind="enactment",
                         decided="2007-12-31", effective="2008-01-01",
                         old_editions=[], new_editions=[OLD], changes=[])
        self.write_data([enactment])
        self.assertEqual(self.gaps("2008-09-17"), [])
        gap, = self.gaps("2008-09-18")
        self.assertEqual(gap["code"], "date_evidence_missing")
        self.assertEqual(gap["missing"], "historical_edition_end_date")
        self.assertIn("终止日期", gap["reason_zh"])
        self.assertEqual(gap["position"]["edition"], OLD)
        self.assertEqual(gap["position"]["file"], f"corpus/{OLD}.md")
        self.assertEqual(gap["events"], [enactment])

    def test_registered_dates_and_mapping_close_the_gaps(self):
        self.write_data([self.event])
        for day in ("2008-09-18", "2013-06-30", "2013-07-01"):
            with self.subTest(day=day):
                self.assertEqual(self.gaps(day), [])

    def test_renumbered_target_can_start_with_only_a_historical_location(self):
        self.manifest["corpora"][1] = self.edition(CURRENT, "2013-07-01", "第八十三条　测试条文。")
        self.event["changes"] = []
        self.write_data([self.event])
        self.assertEqual(self.gaps("2013-06-30"), [])
        gap, = self.gaps("2013-07-01")
        self.assertEqual(gap["missing"], "provision_mapping")
        self.assertIsNone(gap["parsed_target"]["line"])
        self.assertEqual(gap["from_position"]["edition"], OLD)
        self.event["changes"] = [{"from": [[OLD, 82, 0, []]], "to": [[CURRENT, 83, 0, []]]}]
        self.write_data([self.event])
        self.assertEqual(self.gaps("2013-07-01"), [])

    def test_second_amendment_to_another_instrument_includes_intermediate_evidence(self):
        middle, successor = "test_other_old", "test_other"
        self.manifest["historical_editions"].append({
            **self.edition(middle, "2013-07-01", "第八十三条　测试条文。"),
            "historical_edition_of": successor,
        })
        self.manifest["corpora"].append(self.edition(successor, "2015-01-01", "第八十四条　测试条文。"))
        first = dict(self.event, new_editions=[middle],
                     changes=[{"from": [[OLD, 82, 0, []]], "to": [[middle, 83, 0, []]]}])
        second = dict(self.event, event_id="second_event", decided="2014-12-01", effective="2015-01-01",
                      old_editions=[middle], new_editions=[successor], changes=[],
                      source_url="https://example.invalid/second-amendment")
        self.write_data([first, second])
        self.assertEqual(self.gaps("2014-12-31"), [])
        gap, = self.gaps("2015-01-01")
        self.assertEqual(gap["event_id"], second["event_id"])
        self.assertEqual(gap["events"], [first, second])
        self.assertEqual(gap["events"][1]["source_url"], second["source_url"])
        self.assertEqual([(point["edition"], point["article"]) for point in gap["trace"]],
                         [(OLD, 82), (middle, 83)])
        self.assertEqual(gap["trace"][1]["file"], f"corpus/{middle}.md")
        self.assertEqual(gap["trace"][1]["effective_date"], "2013-07-01")
        self.assertEqual(gap["trace"][1]["recorded_end_date"], "2015-01-01")

    def test_document_number_pins_edition_even_when_unqualified_versions_overlap(self):
        instrument = "labor_dispute_interp1"
        archived = "test_labor_dispute_interp1_old"
        name = "最高人民法院关于审理劳动争议案件适用法律问题的解释（一）"
        self.manifest["corpora"] = [
            self.edition(SOURCE, "2026-01-01", f"第六条　见《{name}》（法释〔2020〕26号）第三十二条。"
                         f"另见《{name}》（法释〔2020〕99号）第三十二条及《{name}》第三十二条。"),
            {**self.edition(instrument, "2025-01-01", "第三十二条　测试条文。"),
             "document_number": "法释〔2025〕99号"},
        ]
        self.manifest["historical_editions"] = [
            {**self.edition(archived, "2021-01-01", "第三十二条　测试条文。"),
             "historical_edition_of": instrument, "document_number": "法释〔2020〕26号"},
        ]
        self.write_data([])
        known, unmatched, unqualified = self.gaps("2026-01-01")
        self.assertEqual(known["code"], "date_evidence_missing")
        self.assertEqual(known["position"]["edition"], archived)
        self.assertEqual(known["citation"]["document_number"], "法释〔2020〕26号")
        self.assertEqual(unmatched["missing"], "unique_target_edition_for_document_number")
        self.assertEqual(unmatched["candidate_editions"], [])
        self.assertEqual(unqualified["missing"], "unique_target_edition_at_source_start")
        self.assertEqual(unqualified["candidate_editions"], [instrument, archived])

    def test_unlocatable_or_invalid_parser_references_are_skipped(self):
        self.manifest["corpora"][0] = self.edition(
            SOURCE, "2008-09-18", "第六条　依照劳动合同法第九十九条及本法第六条办理。",
        )
        self.write_data([])
        self.assertEqual(self.gaps("2013-07-01"), [])

    def test_cli_skips_deep_qualifiers_without_losing_a_separate_paragraph_citation(self):
        self.manifest["historical_editions"][0] = {
            **self.edition(OLD, "2008-01-01", "第八十二条　测试条文。\n（一）测试项。"),
            "historical_edition_of": CURRENT,
        }
        self.manifest["corpora"][1] = self.edition(
            CURRENT, "2013-07-01", "第八十三条　测试条文。\n（一）测试项。",
        )
        self.event["changes"] = [{"from": [[OLD, 82, 0, [1, 1]]], "to": [[CURRENT, 83, 0, [1, 1]]]}]
        prefix = "劳动合同法第八十二条第一款"
        for wording, expected in (
            (f"依照{prefix}第一项办理。", []),
            (f"依照{prefix}第（一）项第一目办理。", []),
            (f"依照{prefix}第一目办理。", []),
            (f"依照{prefix} 第一目办理，另见{prefix}。", [prefix]),
        ):
            with self.subTest(wording=wording):
                self.manifest["corpora"][0] = self.edition(SOURCE, "2008-09-18", f"第六条　{wording}")
                self.write_data([self.event])
                result = run_cli(self.root, "2013-07-01")
                self.assertEqual(result.returncode, 0, result.stderr)
                gaps = json.loads(result.stdout)["gaps"]
                self.assertEqual([gap["citation"]["text"] for gap in gaps], expected)
                for gap in gaps:
                    self.assertEqual(gap["missing"], "provision_mapping")
                    self.assertEqual(gap["from_position"]["path"], [1])

    def test_no_version_identity_at_source_start(self):
        self.manifest["historical_editions"] = []
        self.write_data([])
        gap, = self.gaps("2013-07-01")
        self.assertEqual(gap["code"], "target_edition_unresolved")
        self.assertEqual(gap["missing"], "unique_target_edition_at_source_start")
        self.assertEqual(gap["candidate_editions"], [])

    def test_ordinary_current_reference_needs_no_local_repeal_entry(self):
        self.source["effective_date"] = "2014-01-01"
        self.manifest["historical_editions"] = []
        self.write_data([])
        self.assertEqual(self.gaps("2025-09-01"), [])

    def test_registered_removal_needs_no_successor(self):
        self.event["changes"][0]["to"] = []
        self.write_data([self.event])
        self.assertEqual(self.gaps("2013-07-01"), [])

    def test_cutoff_of_pinned_historical_source(self):
        self.source["historical_edition_of"] = "test_new_source"
        new_source = self.edition("test_new_source", "2011-01-01", "第六条　测试条文。")
        self.manifest["historical_editions"].append(self.source)
        self.manifest["corpora"] = [new_source, self.current]
        self.write_data([self.event])
        gap, = self.gaps("2010-12-31")
        self.assertEqual(gap["endpoint"], "source")
        self.assertEqual(gap["position"]["edition"], SOURCE)
        source_event = dict(self.event, event_id="source_update", effective="2011-01-01",
                            decided="2010-12-01", old_editions=[SOURCE],
                            new_editions=[new_source["id"]], changes=[])
        self.write_data([self.event, source_event])
        self.assertEqual(self.gaps("2010-12-31"), [])
        self.assertEqual(self.gaps("2011-01-01"), [])

    def test_cli_errors_have_no_diagnostic_json(self):
        self.write_data([self.event])
        for day, paragraph in (("2025-02-29", 1), ("20250901", 1), ("2025-09-01", 2)):
            with self.subTest(day=day, paragraph=paragraph):
                result = run_cli(self.root, day, paragraph)
                self.assertEqual((result.returncode, result.stdout), (2, ""))
                self.assertTrue(result.stderr)
        self.event["changes"][0]["to"][0][3] = [9]
        self.write_data([self.event])
        result = run_cli(self.root, "2025-09-01")
        self.assertEqual((result.returncode, result.stdout), (2, ""))
        self.assertIn("Unknown path", result.stderr)
        (self.corpus / f"{OLD}.md").write_bytes(b"corrupted")
        result = run_cli(self.root, "2025-09-01")
        self.assertEqual((result.returncode, result.stdout), (2, ""))
        self.assertIn(f"Checksum mismatch for corpus/{OLD}.md", result.stderr)


if __name__ == "__main__":
    unittest.main()
