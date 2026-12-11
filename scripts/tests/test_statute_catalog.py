"""Coverage and content locks must remain meaningful without a live GitHub service."""
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from statute_catalog import (CATALOG, REPORT, checked_snapshot, dated_report, encode,
                            load_catalog, read_instrument, validate_mirror)

class CatalogTests(unittest.TestCase):
    def test_official_totals_and_subordinate_texts(self):
        rows = load_catalog(CATALOG)
        self.assertEqual(len(rows), 310)
        constitution = next(r for r in rows if r["title"] == "中华人民共和国宪法")
        self.assertEqual(constitution["related"].count("宪法修正案"), 5)
        flag = next(r for r in rows if r["title"] == "中华人民共和国国旗法")
        self.assertIn("国旗制法说明", flag["related"])

    def test_repeal_footnote_stays_with_its_ten_laws(self):
        rows = load_catalog(CATALOG)
        flagged = [r for r in rows if r["repeal"]]
        self.assertEqual([int(r["serial"]) for r in flagged], list(range(27, 37)))
        self.assertEqual({r["department"] for r in flagged}, {"生态环境法"})
        self.assertEqual({r["repeal"] for r in flagged}, {"2026-08-15"})
        self.assertTrue(all("*" not in r["history"] + r["related"] for r in rows))
        criminal = next(r for r in rows if r["title"] == "中华人民共和国刑法")
        self.assertEqual(criminal["repeal"], "")
        self.assertIn("刑法修正案（十二）", criminal["related"])
        self.assertNotIn("8月15日", criminal["related"])

    def test_missing_surplus_and_ambiguity(self):
        def row(title, day="2020-01-01"):
            return dict(title=title, effective=day, department="demo", serial=1)
        def item(title, path, day="2020-01-01"):
            return dict(title=title, path=path, effective=day, state="text", sha256="0"*64, articles=2)
        mirror = [item("甲", "法律/A"),item("甲","法律/B"),item("外","法律/C"),item("乙","法律/D","2024-01-01")]
        r = dated_report([row("甲"),row("乙"),row("缺")], mirror)
        self.assertEqual([i["status"] for i in r["laws"]], ["ambiguous","version_review","official_only"])
        self.assertEqual([i["path"] for i in r["mirror_only"]], ["法律/C"])

    def test_changed_article_changes_its_instrument_digest(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); directory=root/"法律/示例法"; directory.mkdir(parents=True)
            for name in ["第001条.md","第001条之一.md"]:
                (directory/name).write_text("正文\n", encoding="utf-8")
            files=sorted(directory.iterdir())
            before=read_instrument(root, directory, files)
            (directory/"第001条之一.md").write_text("变更\n", encoding="utf-8")
            after=read_instrument(root, directory, list(reversed(files)))
            self.assertEqual(after["articles"],2)
            self.assertNotEqual(after["sha256"], before["sha256"])
            with self.assertRaisesRegex(ValueError, "法律/示例法"):
                validate_mirror([before],[after])
            with self.assertRaisesRegex(ValueError, "duplicate"):
                validate_mirror([before,before],[after])

    def test_contents_and_archived_text(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp) / "宪法"
            directory.mkdir()
            files = {name: directory / name for name in ("README.md", "目录.md", "序言.md", "第001条.md")}
            for name, path in files.items():
                path.write_text(name + "\n", encoding="utf-8")

            def read():
                return read_instrument(directory.parent, directory, list(directory.iterdir()))

            original = read()
            files["目录.md"].write_text("另一份目录\n", encoding="utf-8")
            self.assertEqual(read()["sha256"], original["sha256"])
            files["序言.md"].write_text("另一份序言\n", encoding="utf-8")
            self.assertNotEqual(read()["sha256"], original["sha256"])
            files["README.md"].write_text("已废止。\n", encoding="utf-8")
            self.assertEqual(read()["state"], "repealed_text")
            files["序言.md"].unlink()
            files["第001条.md"].unlink()
            self.assertEqual(read()["state"], "repeal_notice")

    def test_documented_alias_and_states(self):
        def law(title):
            return dict(title=title, effective="2020-01-01", department="demo", serial=1)

        def instrument(path, state="text"):
            return dict(title=path, path=path, state=state, effective="")

        laws = [law("全国示例法"), law("撤销通告"), law("空目录")]
        rows = [instrument("示例简称"), instrument("撤销通告", "repeal_notice"), instrument("空目录", "no_text")]
        alias = {"全国示例法": {"path": "示例简称", "source": "https://example.org/approved-name"}}
        matches = dated_report(laws, rows, alias)["laws"]
        self.assertEqual([r["status"] for r in matches], ["date_unknown", "repeal_notice", "no_text"])
        self.assertEqual(matches[0]["candidates"], ["示例简称"])
        with self.assertRaisesRegex(ValueError, "unverified alias"):
            dated_report(laws, rows, {"全国示例法": {"path": "示例简称", "source": ""}})

    def test_committed_inputs_reproduce_report(self):
        laws, instruments, aliases = checked_snapshot()
        constitution = next(row for row in instruments if row["path"] == "宪法")
        self.assertEqual(constitution["articles"], 143)
        output = encode(dated_report(laws, instruments, aliases))
        self.assertEqual(output, REPORT.read_bytes())
        self.assertEqual(output, encode(dated_report(laws, list(reversed(instruments)), aliases)))
