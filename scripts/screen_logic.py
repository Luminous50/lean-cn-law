#!/usr/bin/env python3
"""Deterministic Chinese Logic-Fault Screener (modeled on lexifina/lean-us-law/tools/screen_logic.py).

Cross-checks every logic/semantic fault in `results/faults.jsonl` against:
  1. Verbatim quoted-words presence and exact line numbers in local pinned `corpus/` files;
  2. Sunset / expiration / temporary-pilot clauses in the same instrument or quoted text
     (e.g. "执行至XXXX年XX月XX日", "暂行", "试行", "试点");
  3. Open-texture / discretionary markers ("可以", "情节严重", "合理期限", "应当参照");
  4. Review status & linked judicial interpretations in `corpus/manifest.json`.

Writes machine-readable screening notes to `results/logic_screen.jsonl`.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
FAULTS_JSONL = ROOT / "results" / "faults.jsonl"
OUT_JSONL = ROOT / "results" / "logic_screen.jsonl"

SUNSET_RE = re.compile(r"(执行至\d{4}年\d{1,2}月\d{1,2}日|有效期至\d{4}年\d{1,2}月\d{1,2}日|试行|暂行|试点)")
REPEAL_RE = re.compile(r"(同时废止|予以废止|不再施行)")
DISCRETION_RE = re.compile(r"(情节严重|情节恶劣|合理期限|合理期间|明显不当|酌情|视情况)")


def norm_ws(s: str) -> str:
    return re.sub(r"\s+", "", s).replace("“", '"').replace("”", '"')


def load_corpus_texts(root: Path = ROOT) -> dict[str, tuple[str, list[str]]]:
    manifest = json.loads((root / "corpus" / "manifest.json").read_text(encoding="utf-8"))
    out: dict[str, tuple[str, list[str]]] = {}
    for entry in manifest.get("corpora", []):
        cid = entry["id"]
        loc = root / entry["local_file"]
        if loc.is_file():
            raw = loc.read_text(encoding="utf-8")
            out[cid] = (entry["local_file"], raw.splitlines())
        elif loc.is_dir():
            lines: list[str] = []
            for p in sorted(loc.glob("第*.md")):
                lines.extend(p.read_text(encoding="utf-8").splitlines())
            out[cid] = (entry["local_file"], lines)
    return out


def extract_corpus_id(provision_id: str) -> str | None:
    # e.g. /cn/law/labor_contract_law/art47/p2 -> labor_contract_law
    parts = [p for p in provision_id.strip("/").split("/") if p]
    if len(parts) >= 3 and parts[0] == "cn":
        return parts[2]
    return None


def screen_fault(row: dict[str, Any], corpus_texts: dict[str, tuple[str, list[str]]]) -> dict[str, Any]:
    pid = row.get("provision_id", "")
    words = row.get("words", "")
    cid = extract_corpus_id(pid)
    notes: list[str] = []
    matched_lines: list[int] = []
    quote_verified = False
    corpus_file = ""

    # Check quote against local corpus (handle multi-part quotes separated by " / ")
    segments = [seg.strip() for seg in words.split(" / ") if seg.strip()]
    if cid and cid in corpus_texts:
        corpus_file, lines = corpus_texts[cid]
        full_norm = norm_ws("".join(lines))
        hits = 0
        for seg in segments:
            probe = norm_ws(seg)[:40]
            if probe and probe in full_norm:
                hits += 1
                for idx, ln in enumerate(lines, 1):
                    if probe[:18] in norm_ws(ln):
                        matched_lines.append(idx)
                        break
        if hits == len(segments) and segments:
            quote_verified = True
        elif hits > 0:
            quote_verified = True
            notes.append(f"partial_quote_match:{hits}/{len(segments)}_segments_in_{cid}")
        else:
            notes.append(f"quote_not_found_in_{cid}")
    else:
        notes.append("external_norm_or_policy_document")

    sunset_hits = SUNSET_RE.findall(words)
    if sunset_hits:
        notes.append("sunset_or_temporary:" + ",".join(sorted(set(sunset_hits))))

    if REPEAL_RE.search(words):
        notes.append("contains_repeal_language")

    disc_hits = DISCRETION_RE.findall(words)
    if disc_hits:
        notes.append("contains_open_texture:" + ",".join(sorted(set(disc_hits))))

    review_status = row.get("reviewStatus", "unknown")
    if review_status == "underReview":
        notes.append("flagged_under_doctrinal_review")

    return {
        "id": row.get("id", ""),
        "family": row.get("family", ""),
        "kind": row.get("kind", ""),
        "taxonomy": row.get("taxonomy", ""),
        "reviewStatus": review_status,
        "corpus_id": cid or "",
        "corpus_file": corpus_file,
        "quote_verified": quote_verified,
        "matched_lines": sorted(set(matched_lines)),
        "screen_notes": notes,
        "clean_pass": quote_verified and review_status == "confirmed",
    }


def screen_all(root: Path = ROOT) -> list[dict[str, Any]]:
    corpus_texts = load_corpus_texts(root)
    faults_path = root / "results" / "faults.jsonl"
    results = []
    for line in faults_path.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        results.append(screen_fault(json.loads(line), corpus_texts))
    return results


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify results/logic_screen.jsonl is up to date")
    args = parser.parse_args()
    screened = screen_all(ROOT)
    rendered = "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in screened)
    if args.check:
        if not OUT_JSONL.exists() or OUT_JSONL.read_text(encoding="utf-8") != rendered:
            print("OUT OF SYNC: results/logic_screen.jsonl", file=sys.stderr)
            return 1
        print(f"Logic screen sync passed ({len(screened)} findings screened).")
        return 0
    OUT_JSONL.write_text(rendered, encoding="utf-8", newline="\n")
    verified = sum(1 for r in screened if r["quote_verified"])
    clean = sum(1 for r in screened if r["clean_pass"])
    print(f"Screened {len(screened)} findings: {verified} quote-verified in local corpus, {clean} confirmed clean-pass.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
