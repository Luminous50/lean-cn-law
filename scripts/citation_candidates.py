"""List ordinary citations to expressly repealed provisions for review on a given day."""
import argparse
import json
from pathlib import Path
import re
import sys

from dated_references import day_key
from norm_sources import CorpusIndex, Position, Rejection, ROOT
from parsers import ITEM_LABEL, NUMERAL, article_parts, extract_refs_for_corpus


ITEM_OR_SUBITEM = re.compile(rf"{ITEM_LABEL}|第{NUMERAL}目")
DOCUMENT_NUMBER = re.compile(r"（(法释〔[0-9]{4}〕[0-9]+号)）")
APPLICATION_PREFIX = re.compile(
    r"(?:人民法院|劳动争议仲裁机构|仲裁机构|当事人|用人单位|劳动者|行政机关)?"
    r"(?:应当|可以)?\s*(?:按照|依照|根据|适用|参照)"
)
APPLICATION_SUFFIX = re.compile(
    r"(?:的规定)?(?:办理|处理|执行|认定|计算|确定|缴纳|承担|支付|审查)?[。；]"
)
RIGHT_PREFIX = re.compile(
    r"(?:[\u3400-\u9fff]+有[\u3400-\u9fff]+行为的，)?"
    r"(?:消费者|当事人|劳动者|权利人|申请人)有权(?:根据|依照|按照)"
)
RIGHT_SUFFIX = re.compile(r"的规定(?:要求|请求)[\u3400-\u9fff]+。")
EXCEPTION = re.compile(r"但是，[\u3400-\u9fff、，]+的除外。")
REPORTED_OR_HISTORICAL = re.compile(
    r"转述|引述|原文|原先|先前|曾经|过去|以前|当时|旧版|年版|(?:修订|修正|修改)前|废止|不适用"
)
PARAGRAPH_COMMENT = re.compile(r"(?:前款|第一款|上述|上文)[^。；\n]*(?:转述|引述|原文|旧案|旧版|示例|例示)")
DELIMITERS = dict(zip("“‘「『〝（(【［[《〈", "”’」』〞）)】］]》〉"))
CLOSERS = set(DELIMITERS.values())
SYMMETRIC_QUOTES = {'"', '＂'}


def outside_delimiters(text):
    expected = []
    for char in text:
        if expected and char == expected[-1]:
            expected.pop()
        elif char in DELIMITERS:
            expected.append(DELIMITERS[char])
        elif char in SYMMETRIC_QUOTES:
            expected.append(char)
        elif char in CLOSERS:
            return False
    return not expected


def citation_location(index, key, paragraph, words):
    """Locate a direct application in the opening paragraph of a numbered article."""
    article = index.articles[key]
    if (index.meta[key[0]].get("format", "single_md") != "single_md"
            or not key[1] or not article.paragraphs or ITEM_OR_SUBITEM.search(words)):
        return None
    para = article.paragraphs[0]
    if para.para_no != paragraph or para.items or "\n" in para.text or para.text.count(words) != 1:
        return None
    prefix, _, suffix = para.text.partition(words)
    simple = (len(article.paragraphs) == 1
              and APPLICATION_PREFIX.fullmatch(prefix) and APPLICATION_SUFFIX.fullmatch(suffix))
    if not simple:
        action, period, remaining = suffix.partition("。")
        if (not RIGHT_PREFIX.fullmatch(prefix) or REPORTED_OR_HISTORICAL.search(prefix)
                or not RIGHT_SUFFIX.fullmatch(action + period)
                or (remaining and (not EXCEPTION.fullmatch(remaining) or PARAGRAPH_COMMENT.search(remaining)))
                or any(PARAGRAPH_COMMENT.search(text)
                       for later in article.paragraphs[1:] for text in (later.text, *later.items))):
            return None
    try:
        ranges = index.excerpts(key).get((paragraph,), [])
    except ValueError:
        return None
    if len(ranges) != 1:
        return None
    (start, end), = ranges
    raw = index.raw[article.source_file]
    if raw[start:end] != para.text:
        return None
    info_end = raw.find("<!-- INFO END -->", 0, start)
    if not outside_delimiters(raw[max(0, info_end):start]):
        return None
    return (paragraph,), para.line_no


def registered_scope(row):
    return (
        row["law_id"], *article_parts(row["article"]), tuple(row.get("path", (row["paragraph"],))),
    )


def describe(index, key, path, line=None):
    corpus, article, suffix = key
    art = index.articles[key]
    if line is None:
        line = next(p.line_no for p in art.paragraphs if p.para_no == path[0]) if path else art.line_no
    return {
        "corpus": corpus, "sha256": index.meta[corpus]["sha256"], "article": article,
        "suffix": suffix, "path": list(path), "file": art.source_file, "line": line,
    }


def candidates_at(index, as_of):
    day = day_key(as_of)
    registrations = {registered_scope(row): row for row in index.repeal_rows}
    authority_scopes = {}
    for (corpus, base, suffix, path), row in registrations.items():
        if row.get("end_reason", "repealed") == "repealed":
            authority = (row["authority_id"], *article_parts(row["authority_article"]))
            authority_scopes.setdefault((authority, (corpus, base, suffix)), []).append(path)

    candidates = []
    for ref in extract_refs_for_corpus(index.current_statutes):
        if not ref.resolved or ref.is_external:
            continue
        source = (ref.source_law_id, *article_parts(ref.source_article))
        target = (ref.target_law_id, *article_parts(ref.target_article))
        target_path = () if ref.target_para is None else (ref.target_para,)
        # Use the narrowest covering rule, even if it ends for another reason.
        scope = (*target, target_path)
        if scope not in registrations:
            scope = (*target, ())
        if scope not in registrations:
            continue
        corp, base, suffix, path = scope
        _, ending = index.windows[(corp, 1, base, suffix, path)]
        change, reason = ending
        if reason != "repealed" or day < change:
            continue
        # A registered authority article can contain the repeal reference. A
        # paragraph-level edge alone cannot rule that out, even with optional
        # evidence from a newer manifest.
        if any(p[:len(target_path)] == target_path or target_path[:len(p)] == p
               for p in authority_scopes.get((source, target), ())):
            continue
        source_start, _ = index.windows[(source[0], 0, 0, 0, ())]
        target_start, target_end = index.windows[(target[0], 0, 0, 0, ())]
        # The resolver's named endpoints are snapshot IDs. Do not bind an older
        # source to a target edition that only commenced later.
        if target_start > source_start or (target_end is not None and target_end[0] <= source_start):
            continue
        document_number = DOCUMENT_NUMBER.search(ref.words)
        if document_number and document_number[1] != index.meta[target[0]].get("document_number"):
            continue
        occurrence = citation_location(index, source, ref.source_para, ref.words)
        if occurrence is None:
            continue
        source_path, line = occurrence
        row = registrations[scope]
        authority = (row["authority_id"], *article_parts(row["authority_article"]))
        try:
            for (corpus, base, suffix), position_path, when in ((source, source_path, day), (authority, (), change)):
                position = Position(corpus, index.meta[corpus]["sha256"], base, suffix, position_path)
                index.evidence(position, when, "citation")
        except Rejection:
            continue
        candidates.append({
            "source": describe(index, source, source_path, line),
            "target": describe(index, target, target_path),
            "words": ref.words,
            "repeal": {
                "effective_date": row["effective_date"],
                "scope": describe(index, target, path),
                "authority": describe(index, authority, ()),
                "source_url": index.meta[authority[0]]["source_url"],
            },
        })

    def order(row):
        return tuple(
            (p["corpus"], p["article"], p["suffix"], p["path"], p["line"])
            for p in (row["source"], row["target"])
        ) + (row["words"],)

    return {"as_of": as_of, "candidates": sorted(candidates, key=order)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--as-of", required=True, metavar="YYYY-MM-DD")
    parser.add_argument("--root", type=Path, default=ROOT, help="checkout with a pinned corpus (default: this checkout)")
    args = parser.parse_args()
    try:
        day_key(args.as_of)
        report = candidates_at(CorpusIndex(args.root), args.as_of)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    sys.stdout.buffer.write((json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8"))


if __name__ == "__main__":
    main()
