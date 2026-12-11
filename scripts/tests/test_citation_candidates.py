import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from citation_candidates import candidates_at, citation_location
from corpus_checksums import article_directory_digest
from dated_references import collect_dated_reference_data
from norm_sources import CorpusIndex, ROOT
from parsers import ArticleId, article_parts, extract_refs_for_corpus


DAY = "2025-09-01"
NAME = "《最高人民法院关于审理劳动争议案件适用法律问题的解释（一）》"
REFERENCE = NAME + "第三十二条第一款"
REPEAL = {
    "article": 32, "paragraph": 1, "effective_date": DAY,
    "authority_id": "authority", "authority_article": 21,
}


class CitationCandidatesTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / "corpus").mkdir()
        self.entries = {}
        self.events = []
        self.write_corpus("labor_dispute_interp1",
                          "第三十二条 测试第一款。\n\n"
                          "测试第二款。\n\n"
                          "第三十二条之一 增设条。\n",
                          repealed_paragraphs=[REPEAL.copy()], document_number="法释〔2020〕26号")
        self.write_corpus("authority", f"第二十一条 {REFERENCE}同时废止。\n")

    def write_corpus(self, corpus, text, effective="2021-01-01", **fields):
        file = f"corpus/{corpus}.md"
        data = ("<!-- INFO END -->\n\n" + text).encode("utf-8")
        (self.root / file).write_bytes(data)
        self.entries[corpus] = {
            "id": corpus, "local_file": file, "sha256": hashlib.sha256(data).hexdigest(),
            "effective_date": effective, "source_url": f"https://example.org/{corpus}", **fields,
        }

    def write_config(self):
        for file, value in (("manifest", {"corpora": list(self.entries.values())}),
                            ("edition_events", self.events)):
            (self.root / f"corpus/{file}.json").write_text(json.dumps(value), encoding="utf-8")

    def run_cli(self, day=DAY, root=None, check=True):
        return subprocess.run(
            [sys.executable, str(ROOT / "scripts/citation_candidates.py"),
             "--root", str(root or self.root), "--as-of", day],
            capture_output=True, check=check,
        )

    def query(self, day=DAY):
        self.write_config()
        return json.loads(self.run_cli(day).stdout)["candidates"]

    def test_calendar_boundary_and_stable_locatable_output(self):
        wording = NAME + "（法释〔2020〕26号）第三十二条第一款"
        self.write_corpus("ordinary", f"第二条之一 按照{wording}处理。\n")
        self.assertEqual(self.query("2025-08-31"), [])
        self.assertEqual(len(self.query("2025-09-02")), 1)
        raw = self.run_cli().stdout
        self.assertEqual(raw, self.run_cli().stdout)
        report = json.loads(raw)
        self.assertEqual(report["as_of"], DAY)
        self.assertEqual(len(report["candidates"]), 1)
        row = report["candidates"][0]
        self.assertEqual(row["words"], wording)
        self.assertEqual(row["source"], {
            "corpus": "ordinary", "article": 2, "suffix": 1, "path": [1], "line": 3,
            "file": "corpus/ordinary.md", "sha256": self.entries["ordinary"]["sha256"],
        })
        self.assertEqual(row["target"]["path"], [1])
        self.assertEqual(row["target"]["line"], 3)
        self.assertEqual(row["repeal"]["scope"], row["target"])
        self.assertEqual(row["repeal"]["effective_date"], DAY)
        self.assertEqual(row["repeal"]["authority"]["article"], 21)
        self.assertEqual(row["repeal"]["authority"]["line"], 3)
        self.assertEqual(row["repeal"]["source_url"], "https://example.org/authority")

    def test_source_has_to_be_in_force_on_the_day(self):
        self.write_corpus("future", f"第一条 按照{REFERENCE}处理。\n", "2025-09-02")
        self.write_corpus("ended", f"第一条 按照{REFERENCE}处理。\n")
        self.write_corpus("ended_clause", f"第一条 按照{REFERENCE}处理。\n",
                          repealed_paragraphs=[dict(REPEAL, article=1)])
        self.events.append({
            "event_id": "end_old", "kind": "expiry", "decided": DAY, "effective": DAY,
            "old_editions": ["ended"], "new_editions": [], "changes": [],
            "source_url": "https://example.org/end-old",
        })
        self.assertEqual(self.query(), [])
        self.assertEqual([row["source"]["corpus"] for row in self.query("2025-09-02")], ["future"])

    def test_items_and_duplicates_cannot_certify_use_even_with_active_siblings(self):
        self.write_corpus(
            "ordinary", "第一条 以下情形适用：\n"
            f"（一）依照{REFERENCE}处理。\n"
            "（二）未引用。\n\n"
            f"第二条 依照{REFERENCE}处理。\n"
            f"（一）仍依照{REFERENCE}处理。\n\n"
            f"第三条 依照{REFERENCE}处理。\n",
            repealed_paragraphs=[dict(REPEAL, article=1, path=[1, 1])],
        )
        self.assertEqual([r["source"]["article"] for r in self.query()], [3])
        self.entries["ordinary"]["repealed_paragraphs"][0]["path"] = [1, 2]
        rows = self.query()
        self.assertEqual([(r["source"]["article"], r["source"]["path"], r["source"]["line"])
                          for r in rows], [(3, [1], 10)])

    def test_siblings_broader_addresses_and_unverified_qualifiers(self):
        self.write_corpus(
            "ordinary", f"第一条 按照{NAME}第三十二条处理。\n\n"
            f"第二条 按照{NAME}第三十二条第二款处理。\n\n"
            f"第三条 按照{NAME}第三十二条之一第一款处理。\n\n"
            f"第四条 按照{REFERENCE}第一项处理。\n\n"
            f"第五条 按照{NAME}（法释〔2020〕99号）第三十二条第一款处理。\n",
        )
        self.assertEqual(self.query(), [])
        self.entries["labor_dispute_interp1"]["repealed_paragraphs"][0]["path"] = []
        self.assertEqual([(r["source"]["article"], r["target"]["path"], r["repeal"]["scope"]["path"])
                          for r in self.query()], [(1, [], []), (2, [2], [])])

    def test_deep_repeal_does_not_expand_to_parent_or_sibling(self):
        self.write_corpus("labor_dispute_interp1", "第三十二条 测试：\n（一）甲。\n（二）乙。\n",
                          repealed_paragraphs=[dict(REPEAL, path=[1, 1])])
        self.write_corpus("ordinary", f"第一条 按照{REFERENCE}处理。\n\n"
                          f"第二条 按照{REFERENCE}第二项处理。\n")
        self.assertEqual(self.query(), [])

    def test_other_end_reasons_and_terminated_authority(self):
        self.write_corpus("ordinary", f"第一条 按照{REFERENCE}处理。\n")
        target = self.entries["labor_dispute_interp1"]
        for reason in ("superseded", "expired"):
            target["repealed_paragraphs"] = [dict(REPEAL, end_reason=reason)]
            self.assertEqual(self.query(), [])
        target["repealed_paragraphs"] = [
            dict(REPEAL, path=[]),
            dict(REPEAL, effective_date="2025-08-31", end_reason="expired"),
        ]
        self.assertEqual(self.query(), [])
        target["repealed_paragraphs"] = [REPEAL.copy()]
        self.events.append({
            "event_id": "end_authority", "kind": "expiry", "decided": DAY, "effective": DAY,
            "old_editions": ["authority"], "new_editions": [], "changes": [],
            "source_url": "https://example.org/end-authority",
        })
        self.assertEqual(self.query(), [])

    def test_incomplete_edition_binding_and_optional_authority_evidence(self):
        self.write_corpus("old_source", f"第一条 按照{REFERENCE}处理。\n", "2020-12-31")
        self.assertEqual(self.query(), [])
        self.entries["labor_dispute_interp1"]["repealed_paragraphs"][0]["authority_evidence"] = {
            "paragraph": 1, "sentence": f"{REFERENCE}同时废止。",
            "source_sha256": self.entries["authority"]["sha256"],
        }
        self.write_corpus("ordinary", f"第一条 按照{REFERENCE}处理。\n")
        self.assertEqual([r["source"]["corpus"] for r in self.query()], ["ordinary"])

    def test_only_affirmative_application_is_evidence_of_ordinary_use(self):
        self.write_corpus(
            "ordinary", f"第一条 {REFERENCE}已于2025年9月1日废止。\n\n"
            f"第二条 某文件写道：“{REFERENCE}同时废止。”\n\n"
            f"第三条 不适用{REFERENCE}。\n\n"
            f"第四条 原先适用{REFERENCE}，现已废止。\n\n"
            f"第五条 按照1998年版{REFERENCE}处理。\n\n"
            f"第六条 人民法院应当依照{REFERENCE}的规定处理。\n\n"
            "第七条 原文如下：“\n"
            f"按照{REFERENCE}处理。\n"
            "”\n\n"
            "第八条 本条载明以前错误裁判的常见表述：\n"
            f"（一）按照{REFERENCE}处理。\n\n"
            "第九条 过去的材料写道：‘\n\n"
            f"第十条 依照{REFERENCE}处理。\n\n"
            "第十一条 ’\n\n"
            "第十二条 过去的材料写道：〝\n\n"
            f"第十三条 按照{REFERENCE}处理。\n\n"
            "第十四条 〞\n\n"
            f"第十五条 按照{REFERENCE}处理。\n\n"
            f"第十六条 用人单位有违法行为的，当事人有权根据{REFERENCE}的规定请求支付工资。\n\n"
            f"第十七条 旧版规定有违法行为的，当事人有权根据{REFERENCE}的规定请求支付工资。\n\n"
            f"第十八条 依照{REFERENCE}处理。\n\n"
            "前款系对旧案裁判原文的转述。\n\n"
            f"第十九条 当事人有权根据{REFERENCE}的规定请求支付工资。\n\n"
            "前款系对旧案裁判原文的转述。\n",
        )
        self.assertEqual([r["source"]["article"] for r in self.query()], [6, 15, 16])

    def test_inserted_repeal_uses_the_existing_typed_article_number(self):
        self.write_corpus("ordinary", f"第一条 按照{NAME}第三十二条之一第一款处理。\n")
        inserted = ArticleId(32, 1)
        self.entries["labor_dispute_interp1"]["repealed_paragraphs"].clear()
        self.write_config()
        # The existing in-memory dated window contract accepts ArticleId for additions.
        index = CorpusIndex(self.root)
        index.repeal_rows.append(dict(REPEAL, law_id="labor_dispute_interp1", article=inserted))
        _, _, index.windows = collect_dated_reference_data(
            list(self.entries.values()), index.parsed, index.repeal_rows, [],
        )
        row, = candidates_at(index, DAY)["candidates"]
        self.assertEqual((row["target"]["article"], row["target"]["suffix"]), (32, 1))

    def test_cross_article_delimiters_and_misordered_quotes(self):
        for opener, closer in (("（", "）"), ("【", "】"), ("＂", "＂"), ("”“", "")):
            with self.subTest(opener=opener):
                self.write_corpus("ordinary", f"第一条 旧文如下：{opener}\n\n"
                                  f"第二条 依照{REFERENCE}处理。\n\n"
                                  f"第三条 原文结束。{closer}\n")
                self.assertEqual(self.query(), [])

    def test_split_article_files_cannot_certify_context(self):
        directory = self.root / "corpus/ordinary"
        directory.mkdir()
        pins = {}
        for label, text in (("第一条", "旧文如下：“"), ("第二条", f"依照{REFERENCE}处理。"),
                            ("第三条", "”")):
            path = directory / f"{label}.md"
            data = f"{label} {text}\n".encode("utf-8")
            path.write_bytes(data)
            pins[path.name] = hashlib.sha256(data).hexdigest()
        self.entries["ordinary"] = {
            "id": "ordinary", "local_file": "corpus/ordinary", "format": "per_article_dir",
            "sha256": article_directory_digest(pins), "files_sha256": pins,
            "effective_date": "2021-01-01", "source_url": "https://example.org/ordinary",
        }
        self.assertEqual(self.query(), [])
        index = CorpusIndex(self.root)
        self.assertTrue(any(r.source_law_id == "ordinary" and r.source_article == 2 and r.resolved
                            for r in extract_refs_for_corpus(index.current_statutes)))

    def test_real_consumer_rights_citation_with_simulated_repeal(self):
        entries = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))["corpora"]
        for entry in entries:
            if entry["id"] in {"consumer_protection_law", "consumer_protection_impl"}:
                file = entry["local_file"]
                (self.root / file).write_bytes((ROOT / file).read_bytes())
                self.entries[entry["id"]] = entry
        self.write_corpus("authority", "第二十一条 消费者权益保护法第五十五条第一款同时废止。\n")
        self.entries["consumer_protection_law"]["repealed_paragraphs"] = [dict(REPEAL, article=55)]
        self.assertEqual(self.query("2025-08-31"), [])
        row, = self.query()
        self.assertEqual(row["source"]["corpus"], "consumer_protection_impl")
        self.assertEqual((row["source"]["article"], row["source"]["path"], row["source"]["line"]),
                         (49, [1], 167))
        self.assertEqual(row["target"]["corpus"], "consumer_protection_law")
        self.assertEqual((row["target"]["article"], row["target"]["path"]), (55, [1]))
        index = CorpusIndex(self.root)
        refs = extract_refs_for_corpus(index.current_statutes)
        negative, = (r for r in refs if
                     (r.source_law_id, r.source_article, r.source_para, r.target_law_id,
                      r.target_article, r.target_para) == (
                         "consumer_protection_impl", 49, 2, "consumer_protection_law", 55, 1)
                     and r.resolved)
        source = (negative.source_law_id, *article_parts(negative.source_article))
        self.assertIsNone(citation_location(index, source, negative.source_para, negative.words))

    def test_real_authority_exists_and_does_not_become_a_candidate(self):
        index = CorpusIndex(ROOT)
        refs = extract_refs_for_corpus(index.current_statutes)
        self.assertTrue(any(
            (r.source_law_id, r.source_article, r.target_law_id, r.target_article, r.target_para)
            == ("labor_dispute_interp2", 21, "labor_dispute_interp1", 32, 1)
            and r.resolved and not r.is_external for r in refs
        ))
        self.assertEqual(json.loads(self.run_cli(root=ROOT).stdout)["candidates"], [])

    def test_invalid_calendar_date_and_unverified_corpus(self):
        self.write_config()
        for day in ("2025-02-29", "20250901"):
            invalid = self.run_cli(day, check=False)
            self.assertEqual(invalid.returncode, 2)
            self.assertEqual(invalid.stdout, b"")
        (self.root / "corpus/authority.md").write_bytes(b"tampered")
        invalid = self.run_cli(check=False)
        self.assertEqual(invalid.returncode, 2)
        self.assertIn(b"Checksum mismatch", invalid.stderr)
