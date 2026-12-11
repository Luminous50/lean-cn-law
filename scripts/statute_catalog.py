"""Compare a dated official directory with a content-addressed local china-law snapshot."""
from __future__ import annotations
import argparse
from collections import Counter, defaultdict
import csv
from datetime import date
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import sys

from npc_catalog import AS_OF, compact, validate

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "corpus/catalog/npc_20260312.csv"
MIRROR = ROOT / "corpus/catalog/mirror_8cfb75c.json"
LOCK = ROOT / "corpus/catalog/sources.json"
COMMIT = "8cfb75cfc5f3fb8a27e225d57c8d5203f5c9c90f"
ARTICLE = re.compile(r"第[0-9]+条(?:之[一二三四五六七八九十百零〇0-9]+)?\.md")
REPORT = ROOT / "reports/statute_catalog_20260312.json"

def encode(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")

def load_catalog(path):
    with path.open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    validate(rows)
    return rows

def key(title):
    """Only the conventional PRC prefix and typographical spacing are normalised."""
    return compact(title).removeprefix("中华人民共和国")

def instrument_body_digest(body):
    return sha256(encode(body)).hexdigest() if body else None

def read_instrument(root, directory, files):
    readme = directory / "README.md"
    body = []
    title = directory.name
    effective = ""
    repealed = False
    num = 0
    for path in sorted(files):
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"missing regular mirror input: {path.relative_to(root)}")
        if path == readme:
            metadata = path.read_text(encoding="utf-8")
            heading = re.search(r"^#\s+(.+)$", metadata, re.MULTILINE)
            if heading:
                title = heading[1].strip()
            last = re.search(r"\(the last from (\d{4}-\d{2}-\d{2})\)", metadata)
            if last:
                effective = date.fromisoformat(last[1]).isoformat()
            repealed = bool(re.search(r"^已废止。|^Repealed from ", metadata, re.MULTILINE))
        elif path.name != "目录.md":
            num += int(bool(ARTICLE.fullmatch(path.name)))
            body.append((path.name, sha256(path.read_bytes()).hexdigest()))
    if repealed:
        state = "repealed_text" if body else "repeal_notice"
    else:
        state = "text" if body else "no_text"
    return dict(path=directory.relative_to(root).as_posix(), title=title, effective=effective,
                articles=num, state=state, sha256=instrument_body_digest(body))

def read_decision(root, path):
    """Decisions are full texts stored as one Markdown file per instrument."""
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"missing regular mirror input: {path.relative_to(root)}")
    text = path.read_bytes()
    opening, separator, remainder = text.partition(b"\n")
    metadata, end, body = remainder.partition(b"\n---\n")
    if opening != b"---" or not separator or not end:
        raise ValueError(f"missing decision metadata: {path.relative_to(root)}")
    fields = dict(re.findall(r'^([a-z_]+): "([^"\n]*)"$', metadata.decode("utf-8"), re.MULTILINE))
    title = fields.get("title", path.stem)
    effective = fields.get("in_force", "")
    if effective:
        effective = date.fromisoformat(effective).isoformat()
    state = "repealed_text" if fields.get("status") == "已废止" else "text"
    return dict(path=path.relative_to(root).as_posix(), title=title, effective=effective,
                articles=0, state=state if body.strip() else "no_text",
                sha256=sha256(body).hexdigest() if body.strip() else None)


def inventory(root):
    root = root.resolve()
    def git(*args):
        return subprocess.check_output(["git", "-C", str(root), *args])
    if git("rev-parse", "HEAD").decode().strip() != COMMIT:
        raise ValueError(f"expected china-law commit {COMMIT}")
    dirty = git("-c", "core.quotepath=false", "status", "--porcelain", "--untracked-files=all",
                "--", "法律", "宪法", "决定")
    if dirty:
        raise ValueError("modified mirror input: " + dirty.decode().splitlines()[0])
    paths = git("ls-tree", "-r", "-z", "--name-only", COMMIT, "--", "法律", "宪法", "决定")
    groups = defaultdict(list)
    decisions = []
    for raw in paths.split(b"\x00"):
        if not raw:
            continue
        path = Path(raw.decode("utf-8"))
        if path.parts[0] == "决定":
            if len(path.parts) != 3 or not path.parts[1].isdecimal() or path.suffix != ".md":
                raise ValueError(f"unrecognised layout: {path}")
            decisions.append(read_decision(root, root / path))
            continue
        if ((path.parts[0] == "法律" and len(path.parts) != 3)
                or (path.parts[0] == "宪法" and len(path.parts) != 2)):
            raise ValueError(f"unrecognised layout: {path}")
        groups[path.parent].append(root / path)
    laws = [read_instrument(root, root / directory, files) for directory, files in groups.items()]
    return sorted(laws + decisions, key=lambda item: item["path"])

def index_by_path(rows):
    indexed = {}
    for row in rows:
        path = row["path"]
        if path in indexed:
            raise ValueError(f"duplicate mirror path: {path}")
        indexed[path] = row
    return indexed

def validate_mirror(expected, actual):
    left, right = index_by_path(expected), index_by_path(actual)
    changed = sorted(p for p in left.keys() | right.keys() if left.get(p) != right.get(p))
    if changed:
        raise ValueError("mirror lock differs: " + ", ".join(changed))

def dated_report(official, instruments, aliases=None):
    by_path = index_by_path(instruments)
    by_title = defaultdict(set)
    for path, item in by_path.items():
        by_title[key(item["title"])].add(path)
    official_names = {r["title"] for r in official}
    if len(official_names) != len(official):
        raise ValueError("duplicate official title")
    for name, entry in (aliases or {}).items():
        if name not in official_names or entry["path"] not in by_path or not entry["source"].startswith("https://"):
            raise ValueError(f"unverified alias: {name}")
        by_title[key(name)].add(entry["path"])
    covered = set()
    laws = []
    for row in official:
        paths = sorted(by_title[key(row["title"])])
        covered.update(paths)
        if not paths:
            status = "official_only"
        elif len(paths) != 1:
            status = "ambiguous"
        else:
            target = by_path[paths[0]]
            if target["state"] != "text":
                status = target["state"]
            elif not target["effective"] or not row["effective"]:
                status = "date_unknown"
            else:
                status = "same_effective_date" if target["effective"] == row["effective"] else "version_review"
        laws.append(dict(title=row["title"], department=row["department"], serial=int(row["serial"]),
                         catalog_effective=row["effective"], catalog_repeal=row.get("repeal", ""),
                         status=status, candidates=paths))
    return dict(catalog_date=AS_OF, mirror_commit=COMMIT, counts=dict(sorted(Counter(
        law["status"] for law in laws).items())), laws=laws,
        mirror_only=[by_path[p] for p in sorted(set(by_path) - covered)])

def checked_snapshot():
    meta = json.loads(LOCK.read_text(encoding="utf-8"))
    for path in (CATALOG, MIRROR):
        if sha256(path.read_bytes()).hexdigest() != meta["sha256"][path.name]:
            raise ValueError(f"snapshot checksum differs: {path.name}")
    mirror = json.loads(MIRROR.read_text(encoding="utf-8"))
    if mirror["commit"] != COMMIT:
        raise ValueError("unexpected mirror revision")
    return load_catalog(CATALOG), mirror["instruments"], meta.get("aliases", {})

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mirror", type=Path, help="verify the law, constitution and decision directories of the pinned checkout")
    parser.add_argument("--emit-inventory", type=Path, metavar="CHECKOUT", help="write the inventory to stdout")
    parser.add_argument("--check", action="store_true", help="compare the offline report with its committed copy")
    options = parser.parse_args()
    if options.emit_inventory:
        sys.stdout.buffer.write(encode(dict(commit=COMMIT, instruments=inventory(options.emit_inventory))))
        return 0
    official, saved, aliases = checked_snapshot()
    if options.mirror:
        validate_mirror(saved, inventory(options.mirror))
    output = encode(dated_report(official, saved, aliases))
    if options.check:
        if REPORT.read_bytes() != output:
            raise ValueError(f"out-of-date report: {REPORT.name}")
        print(f"Catalogue sync passed ({len(official)} official entries, {len(saved)} mirror instruments).")
    else:
        sys.stdout.buffer.write(output)
    return 0

if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
