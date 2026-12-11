"""Offline checks of source scoping and legal version regression boundaries."""
import hashlib
import json
import pathlib
import unittest

from court_sources import OfficialSource, _OfficialRedirectHandler, _validate_url, extract_official_text
from fetch_corpus import SPECS
from parsers import child_paths, extract_refs_for_corpus, parse_single_markdown, parse_unnumbered_reply

ROOT = pathlib.Path(__file__).resolve().parents[1]


class CourtSourceTests(unittest.TestCase):
    def test_scoped_content(self):
        raw = (
            '<p>第一条 本页为新闻稿。</p><div class="txt_txt">'
            '<p>为准确审理案件。</p><p><b>第一条</b>依法&nbsp;审理。</p>'
            '<p>第二条 不改变［括号］。</p><p>下一案</p><p>第一条 下一案正文。</p>'
            '</div>'
        )
        source = OfficialSource("https://www.court.gov.cn/test", "为准确",
                                "第二条不改变")
        self.assertEqual(
            extract_official_text(source, raw),
            "为准确审理案件。\n\n第一条 依法 审理。\n\n第二条 不改变［括号］。\n",
        )
        ambiguous = OfficialSource("https://www.court.gov.cn/test", "第一条", "第二条")
        with self.assertRaisesRegex(ValueError, "matches 2"):
            extract_official_text(ambiguous, raw)
        drift = OfficialSource("https://www.court.gov.cn/test", "为准确", "第二条",
                               expected_text_sha256="0" * 64)
        with self.assertRaisesRegex(ValueError, "text drift"):
            extract_official_text(drift, raw)

    def test_url_redirect_and_html_edge_cases(self):
        for bad_url in (
            "http://www.court.gov.cn/test",
            "https://example.com/test",
            "https://www.court.gov.cn:8443/test",
            "https://user@www.court.gov.cn/test",
        ):
            with self.assertRaisesRegex(ValueError, "Unsupported official source URL"):
                _validate_url(bad_url)
        handler = _OfficialRedirectHandler()
        with self.assertRaisesRegex(ValueError, "Unsupported official source URL"):
            handler.redirect_request(None, None, 302, "Found", {}, "https://evil.example/x")

        with self.assertRaisesRegex(ValueError, "Unclosed body selector"):
            extract_official_text(
                OfficialSource("https://www.court.gov.cn/test", "第一条", "第一条"),
                '<div class="txt_txt"><p>第一条 文本。</p>',
            )
        with self.assertRaisesRegex(ValueError, "Non-unique official body selector"):
            extract_official_text(
                OfficialSource("https://www.court.gov.cn/test", "第一条", "第一条"),
                '<div class="txt_txt"><p>第一条 文本。</p></div><div class="txt_txt"><p>二</p></div>',
            )

        rich_html = (
            '<div class="txt_txt">'
            '<script>var x = 1;</script><style>.a{}</style><noscript>skip</noscript>'
            '<p>一、总则<br/>第一条 甲。</p><p>二、分则</p><p>第二条 乙。</p>'
            '</div>'
        )
        source = OfficialSource(
            "https://www.court.gov.cn/test",
            "一、总则",
            "第二条",
            start_occurrence=1,
            end_occurrence=1,
        )
        self.assertEqual(
            extract_official_text(source, rich_html),
            "## 一、总则\n\n第一条 甲。\n\n## 二、分则\n\n第二条 乙。\n",
        )


class LaborSnapshotTests(unittest.TestCase):
    counts = {
        "labor_dispatch_interim_rules": 29,
        "labor_dispute_interp1": 54,
        "labor_dispute_interp2": 21,
        "public_institution_service_reply": 0,
        "trade_union_law_interp": 8,
        "work_injury_admin_interp": 10,
        "occupational_annuity_measures": 17,
        "public_institution_personnel_interp": 3,
        "enterprise_annuity_measures": 32,
    }

    def test_occupational_annuity_paragraph_boundaries_and_dates(self):
        id_ = "occupational_annuity_measures"
        relpath = f"corpus/{id_}.md"
        articles = {a.article_no: a for a in parse_single_markdown(id_, ROOT / relpath, relpath)}
        for number in (4, 6, 7):
            with self.subTest(article=number):
                self.assertEqual([p.para_no for p in articles[number].paragraphs], [1, 2])
        self.assertIn("2014年10月1日起实施", articles[16].paragraphs[0].text)
        manifest = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))
        record = next(c for c in manifest["corpora"] if c["id"] == id_)
        self.assertEqual(record["enacted_date"], "2015-03-27")
        self.assertEqual(record["effective_date"], "2014-10-01")
        self.assertEqual(record["document_number"], "国办发〔2015〕18号")

    def test_pinned_official_bodies_and_numbering(self):
        manifest = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))
        specs = {s.id: s for s in SPECS}
        ids = set()
        for record in manifest["corpora"]:
            id_ = record["id"]
            if id_ not in self.counts:
                continue
            ids.add(id_)
            spec = specs[id_]
            local = ROOT / record["local_file"]
            _, body = local.read_text(encoding="utf-8").split("<!-- INFO END -->\n\n", 1)
            self.assertEqual(record["source_url"], spec.official_source.url)
            self.assertEqual(hashlib.sha256(body.encode()).hexdigest(),
                             spec.official_source.expected_text_sha256)
            if self.counts[id_]:
                parsed = parse_single_markdown(id_, local, record["local_file"])
                self.assertEqual([a.article_no for a in parsed], list(range(1, self.counts[id_]+1)))
            else:
                (body_section,) = parse_unnumbered_reply(id_, local, record["local_file"])
                self.assertEqual(body_section.article_no, 0)
                self.assertEqual([p.text.partition("、")[0] for p in body_section.paragraphs],
                                 ["一", "二"])
        self.assertEqual(ids, set(self.counts))

    def test_dispatch_quota_paragraphs_and_references(self):
        statute_ids = ("labor_dispatch_interim_rules", "labor_contract_law")
        articles = {
            statute_id: {
                article.article_no: article
                for article in parse_single_markdown(
                    statute_id, ROOT / "corpus" / f"{statute_id}.md", f"corpus/{statute_id}.md",
                )
            }
            for statute_id in statute_ids
        }
        dispatch, labor = statute_ids
        self.assertEqual(
            [len(articles[dispatch][n].paragraphs) for n in (4, 25, 27, 28, 29)], [3, 1, 1, 3, 1],
        )
        self.assertEqual(len(articles[labor][66].paragraphs), 3)
        resolved = {(r.source_article, r.source_para, r.target_law_id, r.target_article, r.target_para)
                    for r in extract_refs_for_corpus(articles)
                    if r.source_law_id == dispatch and r.resolved and not r.is_external}
        self.assertIn((4, 2, dispatch, 4, 1), resolved)
        self.assertIn((13, 1, dispatch, 12, 1), resolved)
        self.assertIn((24, 1, labor, 92, 2), resolved)

    def test_enterprise_annuity_positions_and_termination_reference(self):
        law = "enterprise_annuity_measures"
        relative = f"corpus/{law}.md"
        articles = {a.article_no: a for a in parse_single_markdown(law, ROOT / relative, relative)}
        self.assertEqual([len(articles[n].paragraphs) for n in range(19, 23)], [2, 1, 2, 2])
        self.assertEqual(child_paths(articles[20]), [[1, n] for n in range(1, 6)])
        self.assertEqual(len(articles[32].paragraphs), 2)
        self.assertIn((20, 1, 12, None), [
            (r.source_article, r.source_para, r.target_article, r.target_para)
            for r in extract_refs_for_corpus({law: articles})
            if r.resolved and r.target_law_id == law
        ])

    def test_partial_repeal_is_structural_and_historical(self):
        snapshot = json.loads((ROOT / "reports/skeleton_audit.json").read_text(encoding="utf-8"))
        expected = {"law_id": "labor_dispute_interp1", "article": 32, "paragraph": 1,
                    "effective_date": "2025-09-01", "authority_id": "labor_dispute_interp2",
                    "authority_article": 21}
        self.assertIn(expected, snapshot["repealed_paragraphs"])
        self.assertFalse(any(r["law_id"] == expected["law_id"] and r["article"] == 32
                             and r["paragraph"] != 1 for r in snapshot["repealed_paragraphs"]))
        self.assertIn(("labor_dispute_interp2#art21p1", "labor_dispute_interp1#art32p1"),
                      [(r["source"], r["target"]) for r in snapshot["historical_ref_details"]])
        self.assertGreaterEqual(snapshot["totals"]["in_scope_resolved_refs"], 171)


if __name__ == "__main__":
    unittest.main()
