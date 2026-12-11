"""Printed subdivision headings must not manufacture paragraph item paths."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

from civil_sources import civil_section_headings
from parsers import (
    ARTICLE_RE, SECTION_HEADINGS, child_paths, parse_article_label,
    parse_china_law_dir, parse_single_markdown,
)


LAW = "civil_code_security_interp"
SOURCE = ROOT / "corpus" / f"{LAW}.md"
HEADINGS = SECTION_HEADINGS[LAW]


class SectionHeadingTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.directory = Path(directory.name)
        self.raw = SOURCE.read_text(encoding="utf-8")

    def parse(self, text, *, directory=False, law_id=LAW):
        if directory:
            # Keep inter-article headings at the end of the preceding file. This
            # exercises the same boundary in a format that stores articles apart.
            blocks = {}
            article = None
            for line in text.splitlines():
                match = ARTICLE_RE.fullmatch(line)
                if match:
                    article = parse_article_label(match["label"])
                    blocks[article] = []
                if article is not None:
                    blocks[article].append(line)
            for old in self.directory.glob("*.md"):
                old.unlink()
            for number, lines in blocks.items():
                (self.directory / f"第{number:03}条.md").write_text("\n".join(lines), encoding="utf-8")
            articles = parse_china_law_dir(law_id, self.directory)
        else:
            path = self.directory / "text.md"
            path.write_text(text, encoding="utf-8")
            articles = parse_single_markdown(law_id, path, path.name)
        return {article.article_no: article for article in articles}

    def test_real_heading_paths_removed_and_nearby_items_preserved(self):
        for directory in (False, True):
            with self.subTest(directory=directory):
                articles = self.parse(self.raw, directory=directory)
                self.assertEqual(list(articles), list(range(1, 72)))
                for number, count, false_path in ((36, 4, [4, 1]), (45, 3, [3, 2]), (52, 2, [2, 3])):
                    self.assertEqual(len(articles[number].paragraphs), count)
                    self.assertFalse(articles[number].paragraphs[-1].items)
                    self.assertNotIn(false_path, child_paths(articles[number]))
                self.assertEqual(child_paths(articles[45]), [[2, 1], [2, 2], [2, 3]])
                self.assertEqual(child_paths(articles[54]), [[1, 1], [1, 2], [1, 3], [1, 4]])
                for heading in HEADINGS:
                    self.assertTrue(all(heading not in article.full_text for article in articles.values()))

    def test_source_bytes_still_match_manifest_and_independent_body_pin(self):
        raw = SOURCE.read_bytes()
        manifest = json.loads((ROOT / "corpus/manifest.json").read_text(encoding="utf-8"))
        entry = next(row for row in manifest["corpora"] if row["id"] == LAW)
        specs = json.loads((ROOT / "scripts/civil_source_specs.json").read_text(encoding="utf-8"))
        spec = next(row for row in specs if row["id"] == LAW)
        self.assertEqual(hashlib.sha256(raw).hexdigest(), entry["sha256"])
        body = raw.split(b"<!-- INFO END -->\n\n", 1)[1]
        self.assertEqual(hashlib.sha256(body).hexdigest(), spec["official_source"]["expected_text_sha256"])

    def test_short_unpunctuated_items_are_not_heading_heuristics(self):
        text = "第一条 包括以下类型：\n（一）短项\n（二）不动产抵押\n第二条 下一条。\n"
        for directory in (False, True):
            with self.subTest(directory=directory):
                article = self.parse(text, directory=directory, law_id="other_law")[1]
                self.assertEqual(article.paragraphs[0].items, ["（一）短项", "（二）不动产抵押"])
                self.assertEqual(child_paths(article), [[1, 1], [1, 2]])

    def test_markdown_marked_headings_are_validated_too(self):
        text = self.raw
        for heading in HEADINGS:
            text = text.replace(heading, "### " + heading)
        for directory in (False, True):
            with self.subTest(directory=directory):
                self.assertEqual(child_paths(self.parse(text, directory=directory)[36]), [])

    def test_missing_heading_in_whole_source_fails_closed(self):
        for heading in HEADINGS:
            with self.subTest(heading=heading), self.assertRaisesRegex(ValueError, "occurs 0 times"):
                self.parse(self.raw.replace(heading, ""))

    def test_duplicate_and_misplaced_heading_fail_in_both_formats(self):
        for heading, following in HEADINGS.items():
            variants = (
                (self.raw.replace(heading, heading + "\n\n" + heading), "occurs 2 times"),
                (self.raw.replace(heading, "").replace("第七十一条", heading + "\n\n第七十一条"),
                 "must immediately precede"),
                (self.raw.replace(heading, heading + "\n\n插入的条内正文。"), "must immediately precede"),
                (self.raw.replace(following + " ", following + "之一 "), "must immediately precede"),
            )
            for directory in (False, True):
                for text, error in variants:
                    with self.subTest(heading=heading, directory=directory, error=error):
                        # The inserted-article variant is checked in one file;
                        # its directory filename is already tested separately.
                        if directory and following + "之一 " in text:
                            continue
                        with self.assertRaisesRegex(ValueError, error):
                            self.parse(text, directory=directory)

    def test_directory_may_omit_document_headings(self):
        for omitted in (list(HEADINGS), [next(iter(HEADINGS))]):
            text = self.raw
            for heading in omitted:
                text = text.replace(heading, "")
            articles = self.parse(text, directory=True)
            self.assertEqual(len(articles), 71)
            self.assertEqual(child_paths(articles[36]), [])

    def test_directory_heading_at_following_article_start(self):
        self.parse(self.raw, directory=True)
        for heading, label in HEADINGS.items():
            following = parse_article_label(label)
            previous = self.directory / f"第{following - 1:03}条.md"
            previous.write_text(previous.read_text(encoding="utf-8").replace(heading, ""), encoding="utf-8")
            path = self.directory / f"第{following:03}条.md"
            path.write_text(f"{heading}\n\n" + path.read_text(encoding="utf-8"), encoding="utf-8")
        articles = {a.article_no: a for a in parse_china_law_dir(LAW, self.directory)}
        self.assertEqual(child_paths(articles[36]), [])
        self.assertEqual(child_paths(articles[45]), [[2, 1], [2, 2], [2, 3]])

    def test_directory_boundary_checks_complete_inserted_article_identity(self):
        heading = "（一）测试标题"
        with patch("parsers.SECTION_HEADINGS", {"fixture": {heading: "第三十七条"}}):
            (self.directory / "第036条.md").write_text(f"第三十六条 正文。\n{heading}\n", encoding="utf-8")
            (self.directory / "第037条之一.md").write_text("第三十七条之一 增设条。\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "must immediately precede"):
                parse_china_law_dir("fixture", self.directory)

    def test_heading_metadata_rejects_duplicates_and_invalid_records(self):
        row = {"text": "（一）测试标题", "before_article": "第一条"}
        for rows in ([row, row], "invalid", [{"text": "标题"}],
                     [{**row, "text": ""}], [{**row, "before_article": 1}]):
            with self.subTest(rows=rows), patch("civil_sources._entries", return_value=[
                {"id": "fixture", "section_headings": rows}
            ]), self.assertRaises(ValueError):
                civil_section_headings()


if __name__ == "__main__":
    unittest.main()
