"""Import per-article documents from the pinned china-law Git tree."""
from __future__ import annotations

from dataclasses import dataclass
from hashlib import sha256
from io import BytesIO
import json
import os
from pathlib import Path
import re
import subprocess

from corpus_checksums import article_directory_digest
from statute_catalog import ARTICLE, COMMIT, checked_snapshot, dated_report, index_by_path, instrument_body_digest


@dataclass(frozen=True)
class PinnedSource:
    url: str
    article_sha256: tuple[tuple[str, str], ...]
    metadata_sha256: dict[str, str]


def pinned_specs(spec_type):
    path = Path(__file__).with_name("pinned_mirror_specs.json")
    rows = json.loads(path.read_text(encoding="utf-8"))
    return [
        spec_type(
            **{key: value for key, value in row.items() if key not in {"official_url", "article_sha256", "metadata_sha256"}},
            lawrefbook_path="",
            norm_level="nationalLaw",
            expected_start_article=1,
            corpus_format="per_article_dir",
            pinned_source=PinnedSource(row["official_url"], tuple(row["article_sha256"].items()), row["metadata_sha256"]),
        )
        for row in rows
    ]


def catalog_matches() -> dict[str, dict]:
    official, mirror, aliases = checked_snapshot()
    by_path = index_by_path(mirror)
    return {
        row["title"]: {**row, "instruments": [by_path[path] for path in row["candidates"]]}
        for row in dated_report(official, mirror, aliases)["laws"]
    }


def validate_candidate(spec, matches: dict[str, dict]) -> dict:
    match = matches.get(spec.title_zh, {})
    candidates = match.get("candidates", [])
    if candidates != [spec.china_law_path]:
        raise ValueError(f"{spec.id}: expected unique candidate {spec.china_law_path}; found {candidates}")
    if (
        match["status"] != "same_effective_date"
        or match["catalog_effective"] != spec.effective_date
        or match["catalog_repeal"]
    ):
        raise ValueError(f"{spec.id}: version requires review for {spec.china_law_path}: {match}")
    return match["instruments"][0]


def article_body_digest(text: str) -> str:
    """Hash paragraph and item blocks, allowing whitespace at their edges."""
    body = "\n".join(block.strip() for block in re.split(r"\n[^\S\n]*\n", text.strip()))
    return sha256(body.encode("utf-8")).hexdigest()


def verify_article_bodies(spec, files: dict[str, bytes]) -> None:
    """Check all numbered bodies against separately transcribed official pins."""
    pins = spec.pinned_source.article_sha256
    if not pins or any(re.fullmatch(r"[a-f0-9]{64}", pin) is None for _, pin in pins):
        raise ValueError(f"{spec.id}: missing or invalid official article pins")
    expected = {f"第{number:03d}条.md": proof for number, proof in enumerate(pins, 1)}
    if expected.keys() != files.keys():
        missing = sorted(expected.keys() - files.keys())
        extra = sorted(files.keys() - expected.keys())
        raise ValueError(f"{spec.id}: article inventory differs; missing {missing}, unexpected {extra}")
    for name, (heading, pin) in expected.items():
        data = files[name]
        label = f"{spec.id}/{name}"
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError as error:
            raise ValueError(f"{label}: expected UTF-8") from error
        header, _, body = text.partition("\n")
        if header != f"# {heading}":
            raise ValueError(f"{label}: article heading differs from its official number")
        if "\r" in text or not text.endswith("\n"):
            raise ValueError(f"{label}: expected LF line endings and a final newline")
        if article_body_digest(body) != pin:
            raise ValueError(f"{label}: official article body SHA-256 mismatch")


def read_pinned_directory(mirror: Path, spec) -> dict[str, bytes]:
    """Read immutable Git blobs, independent of checkout filters and working-tree edits."""
    git = ["git", "-C", str(mirror.resolve())]
    env = {**os.environ, "GIT_NO_LAZY_FETCH": "1", "GIT_NO_REPLACE_OBJECTS": "1"}
    try:
        head = subprocess.check_output([*git, "rev-parse", "HEAD"], env=env).decode("ascii").strip()
        if head != COMMIT:
            raise ValueError(f"expected china-law commit {COMMIT}, found {head}")
        tree = subprocess.check_output(
            [*git, "ls-tree", "-z", f"{COMMIT}:{spec.china_law_path}"], env=env,
        )
        objects = {}
        for record in tree.rstrip(b"\x00").split(b"\x00") if tree else []:
            header, raw_name = record.split(b"\t", 1)
            mode, kind, oid = header.split()
            name = raw_name.decode("utf-8")
            if (
                mode not in {b"100644", b"100755"} or kind != b"blob"
                or not (name in {"README.md", "目录.md"} or ARTICLE.fullmatch(name))
            ):
                raise ValueError(f"unsupported mirror member: {name}")
            if name in objects:
                raise ValueError(f"duplicate mirror member: {name}")
            objects[name] = oid

        stream = BytesIO(subprocess.check_output(
            [*git, "cat-file", "--batch"], input=b"".join(oid + b"\n" for oid in objects.values()), env=env,
        ))
        files = {}
        for name, oid in objects.items():
            header = stream.readline().split()
            if len(header) != 3 or header[:2] != [oid, b"blob"]:
                raise ValueError(f"missing regular Git blob: {name}")
            files[name] = stream.read(int(header[2]))
            if stream.read(1) != b"\n":
                raise ValueError(f"incomplete Git blob: {name}")
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise ValueError(f"{spec.id}: {spec.china_law_path}: {error}") from error
    return dict(sorted(files.items()))


def verify_mirror_files(spec, pins: dict[str, str], candidate: dict) -> None:
    expected = spec.pinned_source.metadata_sha256
    article_names = {f"第{number:03d}条.md" for number in range(1, len(spec.pinned_source.article_sha256) + 1)}
    missing = (article_names | expected.keys()) - pins.keys()
    unexpected = pins.keys() - (article_names | expected.keys())
    if missing or unexpected:
        raise ValueError(f"{spec.id}: mirror file inventory differs; missing {sorted(missing)}, unexpected {sorted(unexpected)}")
    for name, metadata_pin in expected.items():
        if pins[name] != metadata_pin:
            raise ValueError(f"{spec.id}/{name}: pinned mirror metadata SHA-256 mismatch")


    inventoried = [(name, pins[name]) for name in sorted(article_names)]
    if (len(inventoried) != candidate["articles"]
            or instrument_body_digest(inventoried) != candidate["sha256"]):
        raise ValueError(f"{spec.id}: #225 mirror body fingerprint differs for {spec.china_law_path}")


def prepare_pinned_entry(mirror: Path, spec, matches: dict[str, dict]) -> tuple[dict, dict[str, bytes]]:
    candidate = validate_candidate(spec, matches)
    files = read_pinned_directory(mirror, spec)
    article_files = {name: data for name, data in files.items() if ARTICLE.fullmatch(name)}
    verify_article_bodies(spec, article_files)
    pins = {name: sha256(data).hexdigest() for name, data in files.items()}
    verify_mirror_files(spec, pins, candidate)
    return {
        "mirror_commit": COMMIT,
        "files_sha256": pins,
        "sha256": article_directory_digest(pins),
        "bytes": sum(len(data) for data in files.values()),
        "lines": sum(data.count(b"\n") for data in files.values()),
    }, files
