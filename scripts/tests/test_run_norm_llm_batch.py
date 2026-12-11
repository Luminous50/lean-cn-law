#!/usr/bin/env python3
"""Unit tests for the Fail-Closed Norm-IR batch validator and adversarial hallucination gates."""

from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from norm_batch import compile_lines  # noqa: E402
from norm_sources import CorpusIndex  # noqa: E402

PILOT_JSONL = ROOT / "results" / "norm_pilot" / "gemini_flash_pilot.jsonl"


class TestNormLlmBatchGates(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.index = CorpusIndex()
        cls.pilot_lines = [
            ln for ln in PILOT_JSONL.read_text(encoding="utf-8").splitlines() if ln.strip()
        ]
        cls.base_rule = json.loads(cls.pilot_lines[0])

    def test_pilot_39_rules_all_accepted(self) -> None:
        res = compile_lines(self.pilot_lines, self.index)
        self.assertEqual(res["counts"]["accepted"], 39)
        self.assertEqual(res["counts"]["rejected"], 0)
        self.assertEqual(res["counts"]["by_reason"], {})

    def test_adversarial_hallucinations_rejected_fail_closed(self) -> None:
        cases = []

        # 1. Wrong SHA-256 digest (stale/tampered statutory text)
        bad_sha = json.loads(json.dumps(self.base_rule))
        bad_sha["source"]["sha256"] = "0" * 64
        cases.append(json.dumps(bad_sha, ensure_ascii=False))

        # 2. Paraphrased / hallucinated quote (1 character altered)
        bad_quote = json.loads(json.dumps(self.base_rule))
        bad_quote["quote"] = bad_quote["quote"].replace("一百八十三天", "一百八十天")
        cases.append(json.dumps(bad_quote, ensure_ascii=False))

        # 3. Non-existent paragraph path
        bad_path = json.loads(json.dumps(self.base_rule))
        bad_path["source"]["path"] = [99]
        cases.append(json.dumps(bad_path, ensure_ascii=False))

        # 4. Invalid deontic kind
        bad_kind = json.loads(json.dumps(self.base_rule))
        bad_kind["kind"] = "suggestion"
        cases.append(json.dumps(bad_kind, ensure_ascii=False))

        # 5. Ungrounded cross-reference pointing to non-existent article
        bad_ref = json.loads(json.dumps(self.base_rule))
        bad_ref["refs"] = [{
            "corpus": "income_tax_law",
            "sha256": self.base_rule["source"]["sha256"],
            "article": 999,
            "path": [1],
        }]
        cases.append(json.dumps(bad_ref, ensure_ascii=False))

        # 6. Malformed truncated JSON
        cases.append('{"schema":"cnlaw.norm.v1","broken":')

        res = compile_lines(cases, self.index)
        self.assertEqual(res["counts"]["accepted"], 0)
        self.assertEqual(res["counts"]["rejected"], 6)
        codes = {r["code"] for r in res["rejected"]}
        self.assertIn("invalid_json", codes)
        self.assertIn("unknown_kind", codes)
        self.assertIn("quote_mismatch", codes)


if __name__ == "__main__":
    unittest.main()
