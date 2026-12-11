"""Pinned Supreme People's Court texts selected in issue #3."""
from __future__ import annotations

import json
from pathlib import Path

from court_sources import OfficialSource


def _entries() -> list[dict]:
    path = Path(__file__).with_name("civil_source_specs.json")
    return json.loads(path.read_text(encoding="utf-8"))


def civil_specs(spec_class):
    """Use the shared CorpusSpec without introducing a circular import."""
    return [
        spec_class(
            id=entry["id"],
            local_file=f'{entry["id"]}.md',
            lawrefbook_path="",
            china_law_path="",
            title_zh=entry["title_zh"],
            title_en=entry["title_en"],
            norm_level="judicialInterpretation",
            enacted_date=entry["enacted_date"],
            amended_date=entry["amended_date"],
            effective_date=entry["effective_date"],
            expected_start_article=1,
            document_number=entry["document_number"],
            official_source=OfficialSource(**entry["official_source"]),
        )
        for entry in _entries()
    ]


def civil_modules() -> dict[str, str]:
    return {item["id"]: item["module"] for item in _entries()}


def civil_article_counts() -> dict[str, int]:
    return {item["id"]: item["expected_articles"] for item in _entries()}


def civil_self_scopes() -> dict[str, str | list[str]]:
    return {item["id"]: item["self_scope"] for item in _entries()}


def civil_section_headings() -> dict[str, dict[str, str]]:
    """Explicit printed headings that resemble items, with their following article."""
    result = {}
    for entry in _entries():
        rows = entry.get("section_headings", [])
        if not isinstance(rows, list):
            raise ValueError(f'{entry["id"]}: section_headings must be a list')
        headings = {}
        for row in rows:
            if not isinstance(row, dict) or set(row) != {"text", "before_article"}:
                raise ValueError(f'{entry["id"]}: invalid section heading metadata')
            text, before = row["text"], row["before_article"]
            if any(not isinstance(value, str) or not value or value != value.strip()
                   or "\n" in value or "\r" in value for value in (text, before)):
                raise ValueError(f'{entry["id"]}: invalid section heading text or article')
            if text in headings:
                raise ValueError(f'{entry["id"]}: duplicate section heading {text!r}')
            headings[text] = before
        if headings:
            result[entry["id"]] = headings
    return result


def verify_civil_corpus(root: Path, manifest_entries: list[dict]) -> None:
    """Fail closed on lost records, title/version drift or changed official paragraphs."""
    import hashlib

    entries = _entries()
    specs = {entry["id"]: entry for entry in entries}
    if len(entries) != 26 or len(specs) != len(entries):
        raise ValueError("Issue #3 requires exactly 26 distinct new interpretations")
    counts = civil_article_counts()
    by_id = {entry["id"]: entry for entry in manifest_entries}
    if len(by_id) != len(manifest_entries):
        raise ValueError("Duplicate corpus IDs in manifest")
    if "civil_code_succession_interp1" not in by_id or "civil_code_succession_interp2" in by_id:
        raise ValueError("Existing Succession I must remain; draft Succession II is not registered")
    for corpus_id, spec in specs.items():
        if corpus_id not in by_id:
            raise ValueError(f"{corpus_id}: missing from manifest")
        meta = by_id[corpus_id]
        for key in ("title_zh", "enacted_date", "amended_date", "effective_date", "document_number"):
            if meta[key] != spec[key]:
                raise ValueError(f"{corpus_id}: manifest does not match pinned {key}")
        if meta["norm_level"] != "judicialInterpretation" or meta["source_url"] != spec["official_source"]["url"]:
            raise ValueError(f"{corpus_id}: unexpected normative level or source")
        if meta["local_file"] != f"corpus/{corpus_id}.md":
            raise ValueError(f"{corpus_id}: unexpected corpus path")
        raw = (root / meta["local_file"]).read_text(encoding="utf-8")
        _info, sep, body = raw.partition("<!-- INFO END -->\n\n")
        if not sep or hashlib.sha256(body.encode("utf-8")).hexdigest() != spec["official_source"]["expected_text_sha256"]:
            raise ValueError(f"{corpus_id}: pinned official text does not match")
    print(f"Verified {len(specs)} civil interpretation editions and pinned source bodies ({sum(counts.values())} articles).")
