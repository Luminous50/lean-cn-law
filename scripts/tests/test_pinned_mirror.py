"""Regression coverage for the pinned batch and its publication boundary."""
from dataclasses import replace
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import fetch_corpus
import pinned_mirror
from corpus_checksums import article_directory_digest
from corpus_publish import publish_batch
from corpus_sources import verify_official_corpus
from fetch_corpus import CorpusSpec
from pinned_mirror import PinnedSource
from statute_catalog import encode


class PinnedMirrorTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.mirror = self.root / "mirror"
        self.mirror.mkdir()
        self.git("init", "--quiet")
        self.git("config", "core.autocrlf", "false")
        self.specs = [self.fixture_law("first"), self.fixture_law("second")]
        self.git("add", "--", "first", "second")
        self.git("-c", "user.name=Test", "-c", "user.email=test@example.org",
                 "commit", "--quiet", "-m", "Pinned law fixtures")
        self.commit = self.git("rev-parse", "HEAD").decode("ascii").strip()
        self.existing = replace(self.specs[0], id="existing", local_file="existing.md", pinned_source=None,
                                corpus_format="single_md", lawrefbook_path="old")
        self.matches = {
            spec.title_zh: {
                "candidates": [spec.china_law_path], "status": "same_effective_date",
                "catalog_effective": spec.effective_date, "catalog_repeal": "",
                "instruments": [{"articles": 1, "sha256": sha256(encode([
                    ("第001条.md", sha256(self.article(spec).read_bytes()).hexdigest())
                ])).hexdigest()}],
            }
            for spec in self.specs
        }
        for target, attrs in (
            (pinned_mirror, {"COMMIT": self.commit}),
            (fetch_corpus, {"COMMIT": self.commit, "SPECS": [self.existing, *self.specs]}),
        ):
            patcher = patch.multiple(target, **attrs)
            patcher.start()
            self.addCleanup(patcher.stop)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.mirror), *args])

    def article(self, spec):
        return self.mirror / spec.china_law_path / "第001条.md"

    def fixture_law(self, name):
        directory = self.mirror / name
        directory.mkdir()
        docs = {"README.md": b"# Test\n", "目录.md": "# 目录\n".encode()}
        for path, data in docs.items():
            (directory / path).write_bytes(data)
        body = "测试正文。\n（一）测试项。"
        (directory / "第001条.md").write_bytes(
            ("# 第一条\n\n" + body.replace("\n", "\n\n") + "\n").encode()
        )
        return CorpusSpec(
            id=name, local_file=name, lawrefbook_path="", china_law_path=name,
            title_zh=name, title_en=name, norm_level="nationalLaw",
            enacted_date="2020-01-01", amended_date="2020-01-01", effective_date="2020-02-01",
            expected_start_article=1, corpus_format="per_article_dir",
            pinned_source=PinnedSource("https://example.org/" + name,
                                       (("第一条", sha256(body.encode()).hexdigest()),),
                                       {key: sha256(value).hexdigest() for key, value in docs.items()}),
        )

    def fresh_corpus(self, name):
        root = self.root / name
        directory = root / "corpus"
        directory.mkdir(parents=True)
        data = b"existing content\n"
        (directory / "existing.md").write_bytes(data)
        entry = fetch_corpus.entry_metadata(self.existing, "https://example.org/old",
                                            sha256=sha256(data).hexdigest(), bytes=len(data), lines=1)
        (directory / "manifest.json").write_bytes(encode({"corpora": [entry], "historical_editions": []}))
        return root

    def refresh(self, root, selected, mirror=True):
        with (patch.multiple(fetch_corpus, ROOT=root, CORPUS_DIR=root / "corpus"),
              patch.object(fetch_corpus, "catalog_matches", return_value=self.matches),
              patch.object(fetch_corpus, "fetch_markdown", return_value=("existing content\n",
                                                                        "https://example.org/old"))):
            fetch_corpus.refresh_corpus(set(selected), self.mirror if mirror else None, None)

    def snapshot(self, root):
        return {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob("*") if p.is_file()}

    def test_import_reads_pinned_objects_and_is_reproducible_across_checkout_settings(self):
        first, second = (self.fresh_corpus(name) for name in ("left", "right"))
        self.refresh(first, ["first", "second"])
        before = self.snapshot(first)
        self.git("config", "core.autocrlf", "true")
        (self.mirror / ".git/info/attributes").write_bytes(b"*.md export-ignore\n")
        self.article(self.specs[0]).write_bytes(b"locally modified article\n")
        self.refresh(second, ["second", "first"])
        self.assertEqual(self.snapshot(second), before)
        self.refresh(first, ["first", "second"])
        self.assertEqual(self.snapshot(first), before)

    def test_full_and_unrelated_selective_refresh_keep_verified_pinned_corpora(self):
        root = self.fresh_corpus("hydrate")
        self.refresh(root, [])
        before = self.snapshot(root)
        self.refresh(root, [], mirror=False)
        self.refresh(root, ["existing"], mirror=False)
        self.assertEqual(self.snapshot(root), before)
        with self.assertRaisesRegex(ValueError, "first: --mirror"):
            self.refresh(root, ["first"], mirror=False)
        self.assertEqual(self.snapshot(root), before)

    def test_rejects_ambiguous_candidate_unverified_version_and_body_drift_without_publishing(self):
        root = self.fresh_corpus("failure")
        before = self.snapshot(root)
        match = self.matches["second"]
        for field, value, message in (
            ("candidates", ["second", "other"], "second: expected unique candidate"),
            ("status", "version_review", "second: version requires review"),
            ("instruments", [{"articles": 1, "sha256": "0" * 64}], "second: #225 mirror body fingerprint"),
        ):
            with self.subTest(field=field), patch.dict(match, {field: value}):
                with self.assertRaisesRegex(ValueError, message):
                    self.refresh(root, ["first", "second"])
                self.assertEqual(self.snapshot(root), before)

        second = replace(self.specs[1], pinned_source=replace(
            self.specs[1].pinned_source, article_sha256=(("第一条", "0" * 64),),
        ))
        with patch.object(fetch_corpus, "SPECS", [self.existing, self.specs[0], second]):
            with self.assertRaisesRegex(ValueError, r"second/第001条\.md: official article body"):
                self.refresh(root, ["first", "second"])
        self.assertEqual(self.snapshot(root), before)

    def test_rejects_wrong_checkout_and_ignores_replace_objects(self):
        self.git("update-ref", "refs/heads/pinned", self.commit)
        self.article(self.specs[0]).write_bytes("# 第一条\n\n改变。\n".encode())
        self.git("add", "--", "first")
        self.git("-c", "user.name=Test", "-c", "user.email=test@example.org",
                 "commit", "--quiet", "-m", "Different blob")
        alternate = self.git("rev-parse", "HEAD").decode("ascii").strip()
        root = self.fresh_corpus("alternate")
        with self.assertRaisesRegex(ValueError, "expected china-law commit"):
            self.refresh(root, ["first", "second"])
        self.git("checkout", "--quiet", "pinned")
        self.git("replace", self.commit, alternate)
        self.refresh(root, ["first", "second"])
        self.assertIn("测试正文。".encode(), (root / "corpus/first/第001条.md").read_bytes())

    def test_verifier_rejects_rehashed_official_body_and_import_preserves_edited_directory(self):
        root = self.fresh_corpus("rehashed")
        self.refresh(root, ["first", "second"])
        directory = root / "corpus"
        manifest_path = directory / "manifest.json"
        manifest = json.loads(manifest_path.read_bytes())
        entry = next(row for row in manifest["corpora"] if row["id"] == "first")
        article = directory / "first/第001条.md"
        article.write_bytes(article.read_bytes().replace("测试正文".encode(), "改过正文".encode()))
        before = self.snapshot(root)
        with self.assertRaisesRegex(ValueError, "Checksum mismatch"):
            self.refresh(root, ["first", "second"])
        self.assertEqual(self.snapshot(root), before)

        entry["files_sha256"][article.name] = sha256(article.read_bytes()).hexdigest()
        entry["sha256"] = article_directory_digest(entry["files_sha256"])
        with (patch("corpus_sources.catalog_matches", return_value=self.matches),
              self.assertRaisesRegex(ValueError, "first/第001条.md: official article body")):
            verify_official_corpus(root, manifest, self.specs)

    def test_verifier_rejects_rehashed_layout_and_extra_files(self):
        root = self.fresh_corpus("layout")
        self.refresh(root, ["first", "second"])
        directory = root / "corpus"
        manifest = json.loads((directory / "manifest.json").read_bytes())
        entry = next(row for row in manifest["corpora"] if row["id"] == "first")
        article = directory / "first/第001条.md"
        original = article.read_bytes()
        for path, data, message in (
            (article, original + b"\n", "first: #225 mirror body fingerprint"),
            (directory / "first/extra.md", b"unregistered file\n", "first: mirror file inventory differs"),
        ):
            with self.subTest(path=path):
                path.write_bytes(data)
                entry["files_sha256"][path.name] = sha256(data).hexdigest()
                entry["sha256"] = article_directory_digest(entry["files_sha256"])
                with (patch("corpus_sources.catalog_matches", return_value=self.matches),
                      self.assertRaisesRegex(ValueError, message)):
                    verify_official_corpus(root, manifest, self.specs)
                article.write_bytes(original)
                entry["files_sha256"][article.name] = sha256(original).hexdigest()


class CorpusPublishTests(unittest.TestCase):
    def test_missing_manifest_or_publish_error_preserves_prior_paths(self):
        with tempfile.TemporaryDirectory() as temp:
            corpus = Path(temp)
            manifest = corpus / "manifest.json"
            manifest.write_bytes(b"baseline")
            present, new = corpus / "present", corpus / "new"
            present.mkdir()
            (present / "article.md").write_bytes(b"prior")
            pending = {present: {"article.md": b"changed"}, new: {"article.md": b"new"}}

            with self.assertRaisesRegex(ValueError, "changed while preparing"):
                publish_batch(corpus, None, b"updated", pending)

            replace_path = Path.replace

            def fail_manifest(path, dest):
                if dest == manifest and path.name.startswith("new-"):
                    raise OSError("manifest publication blocked")
                return replace_path(path, dest)

            with patch.object(Path, "replace", fail_manifest):
                with self.assertRaisesRegex(OSError, "manifest publication blocked"):
                    publish_batch(corpus, b"baseline", b"updated", pending)

            self.assertEqual(manifest.read_bytes(), b"baseline")
            self.assertEqual((present / "article.md").read_bytes(), b"prior")
            self.assertFalse(new.exists())
            self.assertEqual({path.name for path in corpus.iterdir()}, {"present", "manifest.json"})


    def test_interrupt_after_live_directory_rename_restores_backup(self):
        for interrupt_rollback in (False, True):
            with self.subTest(interrupt_rollback=interrupt_rollback), tempfile.TemporaryDirectory() as temp:
                corpus = Path(temp)
                manifest = corpus / "manifest.json"
                manifest.write_bytes(b"baseline")
                present = corpus / "present"
                present.mkdir()
                (present / "article.md").write_bytes(b"prior")
                replace_path = Path.replace

                def interrupt_rename(path, dest):
                    if interrupt_rollback and path.name == "old-0":
                        raise KeyboardInterrupt
                    result = replace_path(path, dest)
                    if path == present and dest.name == "old-0":
                        raise KeyboardInterrupt
                    return result

                with patch.object(Path, "replace", interrupt_rename):
                    if interrupt_rollback:
                        with self.assertRaisesRegex(RuntimeError, "recovery files retained"):
                            publish_batch(corpus, b"baseline", b"updated", {present: {"article.md": b"changed"}})
                    else:
                        with self.assertRaises(KeyboardInterrupt):
                            publish_batch(corpus, b"baseline", b"updated", {present: {"article.md": b"changed"}})

                self.assertEqual(manifest.read_bytes(), b"baseline")
                recovery = list(corpus.glob(".fetch-stage-*"))
                if interrupt_rollback:
                    self.assertEqual(len(recovery), 1)
                    self.assertEqual((recovery[0] / "old-0/article.md").read_bytes(), b"prior")
                else:
                    self.assertEqual((present / "article.md").read_bytes(), b"prior")
                    self.assertEqual(recovery, [])


if __name__ == "__main__":
    unittest.main()
