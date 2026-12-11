"""Reflow the official employee pension schedule and generate its Lean data."""

import hashlib
import re

from court_sources import official_paragraphs

CORPUS_ID = "employee_pension_decision"
SOURCE_URL = "https://hrss.zs.gov.cn/zcfg/shbx/content/post_1192715.html"
TITLE = "个人账户养老金计发月数表"
APPENDIX_START = f"## 附件：\n\n{TITLE}\n\n"
HEADER = "| 退休年龄 | 计发月数 |\n| --- | --- |\n"
APPENDIX_SHA256 = "df9bacdf98569b75c163a1a91b01afc5de9f53e052084cc375120325de6db199"


def _validate_rows(rows: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if [age for age, _ in rows] != list(range(40, 71)):
        raise ValueError("Expected each pension schedule age from 40 through 70 exactly once")
    if any(months <= 0 for _, months in rows):
        raise ValueError("Pension schedule divisors must be positive")
    return rows


def extract_appendix(html: str) -> str:
    """Use the Guangdong implementing notice's text table, checked against the State Council image."""
    lines = official_paragraphs(html, "class:det_article")
    if lines.count(TITLE) != 1:
        raise ValueError("Expected one pension schedule title in official HTML")
    pos = lines.index(TITLE)
    first_cell = pos + 5
    after_table = first_cell + 2 * len(range(40, 71))
    if (pos == 0 or lines[pos - 1] != "附件1" or
            lines[pos + 1:first_cell] != ["退休年龄", "计发月数"] * 2 or
            lines[after_table:after_table + 1] != ["附件2"]):
        raise ValueError("Unexpected official pension schedule boundaries or header")
    cells = lines[first_cell:after_table]
    if not all(re.fullmatch(r"[1-9][0-9]*", cell) for cell in cells):
        raise ValueError("Non-positive or malformed official pension schedule cell")
    pairs = [(int(cells[i]), int(cells[i + 1])) for i in range(0, len(cells), 2)]
    # Original layout is read down the left column, then down the right.
    rows = _validate_rows(pairs[::2] + pairs[1::2])
    appendix = APPENDIX_START + HEADER + "".join(f"| {age} | {months} |\n" for age, months in rows)
    verify_appendix(appendix)
    return appendix


def verify_appendix(appendix: str) -> list[tuple[int, int]]:
    """Fail closed even if the whole-corpus manifest checksum was recomputed."""
    if hashlib.sha256(appendix.encode("utf-8")).hexdigest() != APPENDIX_SHA256:
        raise ValueError("Pinned official pension schedule does not match")
    prefix = APPENDIX_START + HEADER
    if not appendix.startswith(prefix):
        raise ValueError("Missing pension schedule headers")
    rows = []
    for line in appendix[len(prefix):].splitlines():
        row = re.fullmatch(r"\| ([1-9][0-9]*) \| ([1-9][0-9]*) \|", line)
        if row is None:
            raise ValueError("Malformed pension schedule row")
        rows.append((int(row[1]), int(row[2])))
    return _validate_rows(rows)


def split_appendix(body: str) -> tuple[str, str]:
    prefix, marker, tail = body.partition("\n" + APPENDIX_START)
    if not marker:
        raise ValueError("Missing pinned official pension schedule")
    return prefix, marker[1:] + tail


def lean_schedule(body: str) -> list[str]:
    _, appendix = split_appendix(body)
    rows = verify_appendix(appendix)
    months = ", ".join(str(months) for _, months in rows)
    return [
        "/-- 附件《个人账户养老金计发月数表》，按 40 至 70 周岁排列。 -/",
        "def paymentMonthsByAge : List Nat :=",
        f"  [{months}]",
        "",
    ]
