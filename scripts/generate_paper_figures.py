#!/usr/bin/env python3
"""Generate publication-grade deterministic vector SVG figures for the academic paper.

Reads verified repository outputs (`reports/national_310_benchmarks.json`,
`reports/legislative_predictive_power.json`, `results/summary.json`,
`results/norm_pilot/compiler_report.json`, and `results/national_310/faults.jsonl`)
and writes four clean, zero-dependency, deterministic SVG figures under `paper/figures/`:

  1. fig1_architecture.svg          — Four-Layer Zero-Trust Legal Formalization Pipeline
  2. fig2_national_310_breakdown.svg — 310-Statute National Static Audit & Cross-Jurisdiction Profile
  3. fig3_predictive_power.svg      — Git-History Legislative Predictive Power Backtest
  4. fig4_flagship_cliffs.svg       — Executable Lean 4 Counterexamples (Art. 47(2) Cliff & Art. 252 Inversion)

Usage:
  python scripts/generate_paper_figures.py
  python scripts/generate_paper_figures.py --check
"""

from __future__ import annotations

import argparse
import collections
import html
import json
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
FIG_DIR = ROOT / "paper" / "figures"

# Colorblind-safe academic palette (Nature / Okabe-Ito inspired)
NAVY = "#1B365D"
BLUE = "#2A6F97"
TEAL = "#1F8A70"
AMBER = "#D97706"
CORAL = "#C84B31"
PURPLE = "#6D597A"
SLATE = "#4A5568"
MUTED = "#718096"
LIGHT_BG = "#F8FAFC"
BORDER = "#CBD5E1"
GRID = "#E2E8F0"
WHITE = "#FFFFFF"

FONT_SANS = "Inter, 'Segoe UI', 'Helvetica Neue', Arial, sans-serif"
FONT_MONO = "'JetBrains Mono', Consolas, 'Courier New', monospace"


def esc(text: str) -> str:
    return html.escape(str(text), quote=True)


def svg_header(w: int, h: int, title: str) -> list[str]:
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-label="{esc(title)}">',
        f"  <title>{esc(title)}</title>",
        "  <defs>",
        '    <marker id="arrow" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">',
        f'      <path d="M 0 1.2 L 9 5 L 0 8.8 z" fill="{SLATE}"/>',
        "    </marker>",
        '    <marker id="arrow-teal" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">',
        f'      <path d="M 0 1.2 L 9 5 L 0 8.8 z" fill="{TEAL}"/>',
        "    </marker>",
        '    <filter id="card-shadow" x="-4%" y="-6%" width="108%" height="116%">',
        '      <feDropShadow dx="0" dy="1.5" stdDeviation="2" flood-color="#0F172A" flood-opacity="0.06"/>',
        "    </filter>",
        "  </defs>",
        f'  <rect x="0" y="0" width="{w}" height="{h}" fill="{WHITE}"/>',
    ]


def build_fig1_architecture(bench: dict[str, Any], summary: dict[str, Any], norm_rpt: dict[str, Any], audited_theorems: int) -> str:
    w, h = 980, 440
    out = svg_header(w, h, "Four-Layer Zero-Trust Legal Formalization Architecture")

    # Title banner
    out.append(f'  <text x="28" y="34" font-family="{FONT_SANS}" font-size="16" font-weight="700" fill="{NAVY}">Four-Layer Zero-Trust Statutory Formalization &amp; Doctrinal Restraint Pipeline</text>')
    out.append(f'  <text x="28" y="54" font-family="{FONT_SANS}" font-size="11.5" fill="{MUTED}">Separating deterministic national static auditing from fail-closed LLM reading and pure Lean 4.36.0 kernel verification</text>')

    layers = [
        {
            "x": 28, "w": 212, "color": NAVY, "bg": "#EFF6FF",
            "tag": "LAYER 0 · VERBATIM PIN",
            "title": "Official Statutory Sources",
            "bullets": [
                "72 curated deep corpora",
                "  (3,919 arts · 35 JIs · SHA-256)",
                "310 NPC catalog national laws",
                "  pinned @ china-law 8cfb75c",
                "2 historical law editions",
                "Zero copyrighted monographs",
            ],
        },
        {
            "x": 266, "w": 212, "color": BLUE, "bg": "#F0F9FF",
            "tag": "LAYER 1 · ZERO-LLM AUDIT",
            "title": "Deterministic Compiler",
            "bullets": [
                f"{bench['live_laws_scanned']} live laws · {bench['total_articles_scanned']:,} articles",
                f"{bench['total_references_checked']:,} refs · {bench['total_definitions_extracted']} definitions",
                f"{bench['total_faults']} findings ({bench['fault_counts_by_basis']['proved']} proved)",
                "250/250 (100%) mutation recall",
                "NationalAudit310.lean proofs",
                "9 dept review packets (77 top)",
            ],
        },
        {
            "x": 504, "w": 212, "color": AMBER, "bg": "#FFFBEB",
            "tag": "LAYER 2 · FAIL-CLOSED IR",
            "title": "Norm IR &amp; Screening",
            "bullets": [
                "ASCII schema + verbatim ZH",
                "3 fail-closed anti-hallucination",
                "  gates (path, quote, date)",
                f"Pilot: {norm_rpt['counts']['accepted']}/{norm_rpt['counts']['accepted']+norm_rpt['counts']['rejected']} (117 Lean proofs)",
                "6/6 adversarial drops (100%)",
                "screen_logic.py + Z3 search",
            ],
        },
        {
            "x": 742, "w": 210, "color": TEAL, "bg": "#ECFDF5",
            "tag": "LAYER 3 · PURE KERNEL",
            "title": "Lean 4 &amp; Doctrinal Funnel",
            "bullets": [
                f"{audited_theorems:,} audited public theorems",
                "0 sorry · standard axioms only",
                "Multi-interpretation kernel",
                "InterpretiveAuthority (v3)",
                "Open-texture tags (34.9%)",
                f"{summary['total_registered']} deep findings (3-way tax.)",
            ],
        },
    ]

    top_y = 76
    box_h = 248
    for idx, ly in enumerate(layers):
        x, bw = ly["x"], ly["w"]
        out.append(f'  <rect x="{x}" y="{top_y}" width="{bw}" height="{box_h}" rx="10" fill="{ly["bg"]}" stroke="{ly["color"]}" stroke-width="1.6" filter="url(#card-shadow)"/>')
        out.append(f'  <rect x="{x}" y="{top_y}" width="{bw}" height="32" rx="10" fill="{ly["color"]}"/>')
        out.append(f'  <rect x="{x}" y="{top_y+20}" width="{bw}" height="12" fill="{ly["color"]}"/>')
        out.append(f'  <text x="{x+12}" y="{top_y+21}" font-family="{FONT_MONO}" font-size="9.5" font-weight="700" fill="{WHITE}">{ly["tag"]}</text>')
        out.append(f'  <text x="{x+12}" y="{top_y+56}" font-family="{FONT_SANS}" font-size="13.5" font-weight="700" fill="{NAVY}">{ly["title"]}</text>')
        out.append(f'  <line x1="{x+12}" y1="{top_y+66}" x2="{x+bw-12}" y2="{top_y+66}" stroke="{BORDER}" stroke-width="1"/>')
        by = top_y + 88
        for line in ly["bullets"]:
            is_sub = line.startswith("  ")
            txt = line.strip()
            if is_sub:
                out.append(f'  <text x="{x+22}" y="{by}" font-family="{FONT_SANS}" font-size="10.0" fill="{MUTED}">{esc(txt)}</text>')
            else:
                out.append(f'  <circle cx="{x+16}" cy="{by-4}" r="2.2" fill="{ly["color"]}"/>')
                out.append(f'  <text x="{x+24}" y="{by}" font-family="{FONT_SANS}" font-size="10.4" fill="{SLATE}">{esc(txt)}</text>')
            by += 23
        if idx < len(layers) - 1:
            ax1 = x + bw + 2
            ax2 = layers[idx + 1]["x"] - 4
            ay = top_y + box_h // 2
            out.append(f'  <line x1="{ax1}" y1="{ay}" x2="{ax2}" y2="{ay}" stroke="{SLATE}" stroke-width="1.8" marker-end="url(#arrow)"/>')

    # Bottom governance & structural repair feedback loop
    fb_y = 352
    out.append(f'  <rect x="28" y="{fb_y}" width="924" height="64" rx="8" fill="{LIGHT_BG}" stroke="{TEAL}" stroke-width="1.3" stroke-dasharray="5,3"/>')
    out.append(f'  <text x="44" y="{fb_y+22}" font-family="{FONT_SANS}" font-size="11.5" font-weight="700" fill="{TEAL}">Structural Doctrinal Feedback Loop (Anti-Patch Principle)</text>')
    out.append(f'  <text x="44" y="{fb_y+41}" font-family="{FONT_SANS}" font-size="10.8" fill="{SLATE}">Legal scholar reviews (e.g., SAMR [2026] No. 5, SPC 2025 Labor Interp. II, Legislative Authority checks) upgrade shared kernel &amp; compiler</text>')
    out.append(f'  <text x="44" y="{fb_y+56}" font-family="{FONT_SANS}" font-size="10.8" fill="{SLATE}">abstractions (Interpretation, InterpretiveAuthority, repeal-clause filters) to eliminate entire classes of false positives—never single-article hacks.</text>')
    # Feedback vertical arrows
    out.append(f'  <path d="M 847 {top_y+box_h} L 847 {fb_y}" fill="none" stroke="{TEAL}" stroke-width="1.6" marker-end="url(#arrow-teal)"/>')
    out.append(f'  <path d="M 372 {fb_y} L 372 {top_y+box_h+3}" fill="none" stroke="{TEAL}" stroke-width="1.6" marker-end="url(#arrow-teal)"/>')
    out.append(f'  <path d="M 610 {fb_y} L 610 {top_y+box_h+3}" fill="none" stroke="{TEAL}" stroke-width="1.6" marker-end="url(#arrow-teal)"/>')

    out.append("</svg>")
    return "\n".join(out) + "\n"


def build_fig2_national_310(bench: dict[str, Any], faults: list[dict[str, Any]]) -> str:
    w, h = 980, 445
    out = svg_header(w, h, "310-Statute National Static Audit Breakdown and Cross-Jurisdictional Profile")

    out.append(f'  <text x="28" y="34" font-family="{FONT_SANS}" font-size="16" font-weight="700" fill="{NAVY}">Empirical Profile of the 310-Statute PRC National Deterministic Audit</text>')
    out.append(f'  <text x="28" y="54" font-family="{FONT_SANS}" font-size="11.5" fill="{MUTED}">{bench["live_laws_scanned"]} live national statutes scanned ({bench["total_articles_scanned"]:,} articles, {bench["total_paragraphs_scanned"]:,} paragraphs, {bench["total_references_checked"]:,} refs, {bench["total_definitions_extracted"]} definitions; pinned @ china-law 8cfb75c)</text>')

    # Compute exact dept x kind matrix from faults.jsonl
    dept_map_en = {
        "民法商法": "Civil & Commercial",
        "经济法": "Economic Law",
        "行政法": "Administrative Law",
        "生态环境法": "Ecological & Env.",
        "社会法": "Social Law",
    }
    dept_order = sorted(dept_map_en.keys(), key=lambda d: -bench["fault_counts_by_department"].get(d, 0))
    kinds = [
        ("staleName", "Stale organ name (mechanical)", BLUE),
        ("refToInactive", "Ref to repealed law (proved)", CORAL),
        ("conflictingDefinition", "Divergent definition (mechanical)", AMBER),
        ("punctuation", "Delimiter typo (proved)", PURPLE),
    ]
    mat: dict[str, dict[str, int]] = {d: collections.Counter() for d in dept_order}
    for f in faults:
        d = f.get("department", "")
        if d in mat:
            mat[d][f["kind"]] += 1

    # Left panel container
    out.append(f'  <rect x="28" y="72" width="548" height="346" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="46" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">A. High-Signal Findings by PRC Legal Branch (N = {bench["total_faults"]})</text>')

    # Legend inside panel A
    lx, ly = 46, 114
    for idx, (k, lbl, col) in enumerate(kinds):
        cx = lx + (idx % 2) * 255
        cy = ly + (idx // 2) * 18
        out.append(f'  <rect x="{cx}" y="{cy-9}" width="11" height="11" rx="2" fill="{col}"/>')
        out.append(f'  <text x="{cx+16}" y="{cy}" font-family="{FONT_SANS}" font-size="10.2" fill="{SLATE}">{esc(lbl)}: {bench["fault_counts_by_kind"].get(k, 0)}</text>')

    # Horizontal stacked bar chart
    chart_x = 180
    chart_w = 345
    max_val = 65
    bar_y0 = 166
    bar_step = 42
    bar_h = 24

    # Vertical gridlines
    for tick in (0, 20, 40, 60):
        tx = chart_x + (tick / max_val) * chart_w
        out.append(f'  <line x1="{tx:.1f}" y1="{bar_y0-10}" x2="{tx:.1f}" y2="{bar_y0 + len(dept_order)*bar_step - 8}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'  <text x="{tx:.1f}" y="{bar_y0 + len(dept_order)*bar_step + 8}" text-anchor="middle" font-family="{FONT_MONO}" font-size="9.5" fill="{MUTED}">{tick}</text>')

    for idx, d_zh in enumerate(dept_order):
        y = bar_y0 + idx * bar_step
        total = sum(mat[d_zh].values())
        out.append(f'  <text x="{chart_x-10}" y="{y+16}" text-anchor="end" font-family="{FONT_SANS}" font-size="11.2" font-weight="600" fill="{NAVY}">{esc(dept_map_en[d_zh])}</text>')
        cur_x = chart_x
        for k, _, col in kinds:
            v = mat[d_zh].get(k, 0)
            if v <= 0:
                continue
            seg_w = (v / max_val) * chart_w
            out.append(f'  <rect x="{cur_x:.1f}" y="{y}" width="{seg_w:.1f}" height="{bar_h}" fill="{col}" rx="2"/>')
            if seg_w >= 20:
                out.append(f'  <text x="{cur_x + seg_w/2:.1f}" y="{y+15.5}" text-anchor="middle" font-family="{FONT_MONO}" font-size="9.5" font-weight="700" fill="{WHITE}">{v}</text>')
            cur_x += seg_w
        out.append(f'  <text x="{cur_x + 7:.1f}" y="{y+16}" font-family="{FONT_MONO}" font-size="10.5" font-weight="700" fill="{NAVY}">{total}</text>')

    filtered_total = sum(bench.get("filter_stats", {}).values())
    out.append(f'  <text x="46" y="395" font-family="{FONT_SANS}" font-size="9.6" fill="{MUTED}">Note: Constitution, Constitutional-Related, Criminal, and Procedural branches had 0 static hits;</text>')
    out.append(f'  <text x="46" y="409" font-family="{FONT_SANS}" font-size="9.6" fill="{MUTED}">{filtered_total} repeal/transitional clauses filtered; 10 Eco-Code repealed laws excluded from live counts.</text>')

    # Right panel container: Panel B (Mutation Recall + US vs CN contrast)
    rx = 594
    rw = 358
    out.append(f'  <rect x="{rx}" y="72" width="{rw}" height="158" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="{rx+16}" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">B. Seeded-Fault Mutation Recall</text>')
    mut = bench["seeded_mutation_recall"]
    out.append(f'  <text x="{rx+16}" y="114" font-family="{FONT_SANS}" font-size="10.5" fill="{TEAL}" font-weight="700">Overall: {mut["total_caught"]}/{mut["total_seeded"]} caught ({mut["overall_recall"]*100:.1f}%) across 5 families</text>')

    mut_rows = [
        ("refToInactive", "Repealed-law citation"),
        ("danglingRef", "Dangling article ref"),
        ("designationGap", "Article numbering gap"),
        ("punctuation", "Delimiter imbalance"),
        ("staleName", "Stale state-organ name"),
    ]
    my = 132
    for key, label in mut_rows:
        info = mut["by_kind"][key]
        out.append(f'  <text x="{rx+16}" y="{my+9}" font-family="{FONT_SANS}" font-size="10.2" fill="{SLATE}">{label}</text>')
        out.append(f'  <rect x="{rx+160}" y="{my}" width="132" height="11" rx="3" fill="{TEAL}"/>')
        out.append(f'  <text x="{rx+300}" y="{my+9}" font-family="{FONT_MONO}" font-size="9.5" font-weight="700" fill="{TEAL}">{info["caught"]}/{info["seeded"]}</text>')
        my += 18

    # Panel C: Structural Contrast CN vs US (lean-us-law baseline)
    cy = 246
    out.append(f'  <rect x="{rx}" y="{cy}" width="{rw}" height="172" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="{rx+16}" y="{cy+24}" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">C. Structural Contrast: PRC vs. US Code</text>')
    out.append(f'  <text x="{rx+16}" y="{cy+41}" font-family="{FONT_SANS}" font-size="9.8" fill="{MUTED}">Centralized NPC codification vs. decentralized US federal baseline</text>')

    # Mini table inside Panel C
    headers_y = cy + 62
    out.append(f'  <text x="{rx+16}" y="{headers_y}" font-family="{FONT_SANS}" font-size="10" font-weight="700" fill="{NAVY}">Fault Category</text>')
    out.append(f'  <text x="{rx+225}" y="{headers_y}" text-anchor="end" font-family="{FONT_SANS}" font-size="10" font-weight="700" fill="{TEAL}">PRC ({bench["live_laws_scanned"]} laws)</text>')
    out.append(f'  <text x="{rx+342}" y="{headers_y}" text-anchor="end" font-family="{FONT_SANS}" font-size="10" font-weight="700" fill="{SLATE}">US (lean-us-law)</text>')
    out.append(f'  <line x1="{rx+16}" y1="{headers_y+6}" x2="{rx+rw-16}" y2="{headers_y+6}" stroke="{BORDER}" stroke-width="1"/>')

    bk = bench["fault_counts_by_kind"]
    comp_rows = [
        ("Dangling article refs", str(bk.get("danglingRef", 0)), "16,422"),
        ("Numbering gaps / dups", str(bk.get("designationGap", 0) + bk.get("duplicateDesignation", 0)), "263"),
        ("Citations to repealed law", str(bk.get("refToInactive", 0)), "9,753"),
        ("Delimiter typos (proved)", str(bk.get("punctuation", 0)), "1,525"),
        ("Stale organ names", str(bk.get("staleName", 0)), "1,445"),
    ]
    ry = headers_y + 22
    for lbl, cn_v, us_v in comp_rows:
        out.append(f'  <text x="{rx+16}" y="{ry}" font-family="{FONT_SANS}" font-size="10.2" fill="{SLATE}">{lbl}</text>')
        cn_col = TEAL if cn_v == "0" else CORAL
        out.append(f'  <text x="{rx+225}" y="{ry}" text-anchor="end" font-family="{FONT_MONO}" font-size="10.2" font-weight="700" fill="{cn_col}">{cn_v}</text>')
        out.append(f'  <text x="{rx+342}" y="{ry}" text-anchor="end" font-family="{FONT_MONO}" font-size="10.2" fill="{SLATE}">{us_v}</text>')
        ry += 19

    out.append("</svg>")
    return "\n".join(out) + "\n"


def build_fig3_predictive_power(pred: dict[str, Any]) -> str:
    w, h = 980, 420
    out = svg_header(w, h, "Git-History Legislative Predictive Power Backtest")

    out.append(f'  <text x="28" y="34" font-family="{FONT_SANS}" font-size="16" font-weight="700" fill="{NAVY}">Legislative Predictive Power: Letting the NPC Act as Referee</text>')
    out.append(f'  <text x="28" y="54" font-family="{FONT_SANS}" font-size="11.5" fill="{MUTED}">Historical backtest on lexifina/china-law statutory commit history (N = 215 live statutes per anchor; STANDARDS.md Section 5)</text>')

    a2019 = pred["anchors"][0]
    a2021 = pred["anchors"][1]

    # Panel A: Grouped bar chart for 2019-01-01 anchor across 1y, 3y, 5y
    out.append(f'  <rect x="28" y="72" width="520" height="322" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="46" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">A. Subsequent NPC Amendment Rate (2019-01-01 Cohort)</text>')
    out.append(f'  <text x="46" y="113" font-family="{FONT_SANS}" font-size="10.2" fill="{MUTED}">Post-2018 Institutional Reform: Flagged (n={a2019["flagged_statutes"]}) vs. Unflagged (n={a2019["unflagged_statutes"]})</text>')

    # Legend
    out.append(f'  <rect x="46" y="124" width="12" height="12" rx="2" fill="{CORAL}"/>')
    out.append(f'  <text x="63" y="134" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}">Machine-flagged at T0</text>')
    out.append(f'  <rect x="210" y="124" width="12" height="12" rx="2" fill="{BLUE}"/>')
    out.append(f'  <text x="227" y="134" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}">Unflagged baseline at T0</text>')

    gx, gy, gw, gh = 86, 158, 434, 186
    max_pct = 40.0
    for pct in (0, 10, 20, 30, 40):
        yy = gy + gh - (pct / max_pct) * gh
        out.append(f'  <line x1="{gx}" y1="{yy:.1f}" x2="{gx+gw}" y2="{yy:.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'  <text x="{gx-8}" y="{yy+3.5:.1f}" text-anchor="end" font-family="{FONT_MONO}" font-size="9.5" fill="{MUTED}">{pct}%</text>')
    out.append(f'  <line x1="{gx}" y1="{gy+gh}" x2="{gx+gw}" y2="{gy+gh}" stroke="{SLATE}" stroke-width="1.2"/>')

    horizons = [("1y", "1-Year (2020)"), ("3y", "3-Year (2022)"), ("5y", "5-Year (2024)")]
    bw = 42
    gap = 10
    for idx, (hk, hlbl) in enumerate(horizons):
        hs = a2019["horizons"][hk]
        cx = gx + 74 + idx * 142
        fp = hs["flagged_rate"] * 100.0
        up = hs["unflagged_rate"] * 100.0
        fh = (fp / max_pct) * gh
        uh = (up / max_pct) * gh
        fx = cx - bw - gap / 2
        ux = cx + gap / 2

        out.append(f'  <rect x="{fx:.1f}" y="{gy+gh-fh:.1f}" width="{bw}" height="{fh:.1f}" rx="3" fill="{CORAL}"/>')
        out.append(f'  <text x="{fx+bw/2:.1f}" y="{gy+gh-fh-6:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="10" font-weight="700" fill="{CORAL}">{fp:.1f}%</text>')

        out.append(f'  <rect x="{ux:.1f}" y="{gy+gh-uh:.1f}" width="{bw}" height="{uh:.1f}" rx="3" fill="{BLUE}"/>')
        out.append(f'  <text x="{ux+bw/2:.1f}" y="{gy+gh-uh-6:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="10" font-weight="700" fill="{BLUE}">{up:.1f}%</text>')

        out.append(f'  <text x="{cx:.1f}" y="{gy+gh+18}" text-anchor="middle" font-family="{FONT_SANS}" font-size="11" font-weight="600" fill="{NAVY}">{hlbl}</text>')
        sig = " (p=0.0081**)" if hk == "1y" else f" (p={hs['fisher_p_one_sided']:.2f})"
        col_rr = CORAL if hk == "1y" else MUTED
        out.append(f'  <text x="{cx:.1f}" y="{gy+gh+34}" text-anchor="middle" font-family="{FONT_MONO}" font-size="9.5" font-weight="700" fill="{col_rr}">RR={hs["relative_risk"]:.2f}x{sig}</text>')

    # Callout pill on 1y bar
    out.append(f'  <rect x="92" y="156" width="150" height="32" rx="6" fill="#FEF2F2" stroke="{CORAL}" stroke-width="1"/>')
    out.append(f'  <text x="167" y="170" text-anchor="middle" font-family="{FONT_SANS}" font-size="9.8" font-weight="700" fill="{CORAL}">3.95x higher 1-yr rate</text>')
    out.append(f'  <text x="167" y="182" text-anchor="middle" font-family="{FONT_MONO}" font-size="9" fill="{SLATE}">OR=4.59 · Fisher p=0.0081</text>')

    # Panel B: Word-level repair rate among amended flagged statutes
    bx = 570
    bw_p = 382
    out.append(f'  <rect x="{bx}" y="72" width="{bw_p}" height="322" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="{bx+16}" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">B. Exact Word-Level NPC Repair Rate</text>')
    out.append(f'  <text x="{bx+16}" y="113" font-family="{FONT_SANS}" font-size="10.2" fill="{MUTED}">When a flagged statute IS amended, does the NPC fix flagged tokens?</text>')

    r19 = a2019["word_level_repair_in_amended_flagged"]
    r21 = a2021["word_level_repair_in_amended_flagged"]
    cohorts = [
        ("2019-01-01 Anchor (Post-Reform)", r19["repair_rate"]*100.0, f"{r19['repaired_or_repealed_defect_types']}/{r19['total_flagged_defect_types']} tokens ({r19['amended_flagged_statutes']} laws)", BLUE),
        ("2021-01-02 Anchor (Post-Civil Code)", r21["repair_rate"]*100.0, f"{r21['repaired_or_repealed_defect_types']}/{r21['total_flagged_defect_types']} tokens ({r21['amended_flagged_statutes']} laws)", TEAL),
    ]
    bar_x = bx + 18
    bar_full_w = 344
    cy = 136
    for lbl, pct, sub, col in cohorts:
        out.append(f'  <text x="{bar_x}" y="{cy}" font-family="{FONT_SANS}" font-size="11" font-weight="700" fill="{NAVY}">{lbl}</text>')
        out.append(f'  <rect x="{bar_x}" y="{cy+8}" width="{bar_full_w}" height="24" rx="4" fill="{GRID}"/>')
        fw = (pct / 100.0) * bar_full_w
        out.append(f'  <rect x="{bar_x}" y="{cy+8}" width="{fw:.1f}" height="24" rx="4" fill="{col}"/>')
        out.append(f'  <text x="{bar_x+10}" y="{cy+24}" font-family="{FONT_MONO}" font-size="11" font-weight="700" fill="{WHITE}">{pct:.1f}% repaired by NPC</text>')
        out.append(f'  <text x="{bar_x+bar_full_w}" y="{cy+46}" text-anchor="end" font-family="{FONT_SANS}" font-size="9.8" fill="{MUTED}">{sub}</text>')
        cy += 68

    # Verified historical repairs box
    ex_y = 276
    out.append(f'  <rect x="{bx+16}" y="{ex_y}" width="{bw_p-32}" height="104" rx="7" fill="{WHITE}" stroke="{BORDER}" stroke-width="1"/>')
    out.append(f'  <text x="{bx+26}" y="{ex_y+19}" font-family="{FONT_SANS}" font-size="10.5" font-weight="700" fill="{NAVY}">Confirmed Historical Machine Prediction -&gt; NPC Repair:</text>')
    examples = [
        "Copyright Law (2021-06): fixed 3/3 obsolete civil citations",
        "Civil Procedure Law (2022-01): removed repealed Property Law",
        "Work Safety Law (2021-09): fixed repealed Supervision Law + org",
        "Civil Servant Law (2019-06): removed repealed law + SAIC name",
    ]
    ey = ex_y + 37
    for ex in examples:
        out.append(f'  <text x="{bx+26}" y="{ey}" font-family="{FONT_SANS}" font-size="9.8" fill="{SLATE}">&#x2022; {esc(ex)}</text>')
        ey += 16

    out.append("</svg>")
    return "\n".join(out) + "\n"


def build_fig4_flagship_cliffs() -> str:
    w, h = 980, 435
    out = svg_header(w, h, "Executable Lean 4 Counterexamples: Severance Cliff and Penalty Inversion")

    out.append(f'  <text x="28" y="34" font-family="{FONT_SANS}" font-size="16" font-weight="700" fill="{NAVY}">Executable Lean 4 Semantic Proofs: Mathematical Counterexamples &amp; Patch Verification</text>')
    out.append(f'  <text x="28" y="54" font-family="{FONT_SANS}" font-size="11.5" fill="{MUTED}">Exact integer/rational statutory models proved in Lean 4.36.0 with zero sorry and zero custom axioms</text>')

    # ---------------- Panel A: Labor Contract Law Art. 47(2) Severance Double-Cap Cliff ----------------
    out.append(f'  <rect x="28" y="72" width="452" height="338" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="46" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">A. Labor Contract Law Art. 47(2) Double-Cap Cliff</text>')
    out.append(f'  <text x="46" y="113" font-family="{FONT_SANS}" font-size="10.2" fill="{MUTED}">20-year tenure, local avg wage = 10k RMB/mo (3x cap = 30k RMB/mo)</text>')

    px, py, pw, ph = 90, 140, 368, 200
    x_min, x_max = 10.0, 45.0   # monthly wage in k RMB
    y_min, y_max = 0.0, 700.0   # severance in k RMB

    def tx_a(val: float) -> float:
        return px + ((val - x_min) / (x_max - x_min)) * pw

    def ty_a(val: float) -> float:
        return py + ph - ((val - y_min) / (y_max - y_min)) * ph

    # Gridlines Panel A
    for yv in (0, 200, 400, 600):
        yy = ty_a(yv)
        out.append(f'  <line x1="{px}" y1="{yy:.1f}" x2="{px+pw}" y2="{yy:.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'  <text x="{px-7}" y="{yy+3.5:.1f}" text-anchor="end" font-family="{FONT_MONO}" font-size="9.5" fill="{MUTED}">{yv}k</text>')
    for xv in (10, 20, 30, 40):
        xx = tx_a(xv)
        out.append(f'  <line x1="{xx:.1f}" y1="{py}" x2="{xx:.1f}" y2="{py+ph}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'  <text x="{xx:.1f}" y="{py+ph+15}" text-anchor="middle" font-family="{FONT_MONO}" font-size="9.5" fill="{MUTED}">{xv}k</text>')

    out.append(f'  <line x1="{px}" y1="{py+ph}" x2="{px+pw}" y2="{py+ph}" stroke="{SLATE}" stroke-width="1.2"/>')
    out.append(f'  <line x1="{px}" y1="{py}" x2="{px}" y2="{py+ph}" stroke="{SLATE}" stroke-width="1.2"/>')
    out.append(f'  <text x="{px+pw/2:.1f}" y="{py+ph+34}" text-anchor="middle" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}">Monthly Wage (thousand RMB)</text>')
    out.append(f'  <text x="46" y="{py+ph/2:.1f}" text-anchor="middle" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}" transform="rotate(-90 46 {py+ph/2:.1f})">Severance (k RMB)</text>')

    # Monotone patch curve (emerald dashed): stays flat at 600k (or caps wage only without sudden 12y drop)
    # Wait: exact Lean patch in LaborContract.lean caps wage at 3x avg without cutting tenure, or caps tenure continuously -> flat at 600k for >=30k!
    out.append(f'  <polyline points="{tx_a(10):.1f},{ty_a(200):.1f} {tx_a(30):.1f},{ty_a(600):.1f} {tx_a(45):.1f},{ty_a(600):.1f}" fill="none" stroke="{TEAL}" stroke-width="2.4" stroke-dasharray="6,4"/>')

    # Statutory Art. 47(2) curve (coral solid): linear 20*w up to 30k (=600k), then discontinuous drop to 360k for w > 30k
    out.append(f'  <polyline points="{tx_a(10):.1f},{ty_a(200):.1f} {tx_a(30):.1f},{ty_a(600):.1f}" fill="none" stroke="{CORAL}" stroke-width="2.8"/>')
    out.append(f'  <line x1="{tx_a(30):.1f}" y1="{ty_a(600):.1f}" x2="{tx_a(30):.1f}" y2="{ty_a(360):.1f}" stroke="{CORAL}" stroke-width="1.8" stroke-dasharray="3,3"/>')
    out.append(f'  <polyline points="{tx_a(30.05):.1f},{ty_a(360):.1f} {tx_a(45):.1f},{ty_a(360):.1f}" fill="none" stroke="{CORAL}" stroke-width="2.8"/>')
    out.append(f'  <circle cx="{tx_a(30):.1f}" cy="{ty_a(600):.1f}" r="4.5" fill="{CORAL}"/>')
    out.append(f'  <circle cx="{tx_a(30):.1f}" cy="{ty_a(360):.1f}" r="4.5" fill="{WHITE}" stroke="{CORAL}" stroke-width="2.2"/>')

    # Cliff drop annotation
    out.append(f'  <rect x="{tx_a(30.6):.1f}" y="{ty_a(545):.1f}" width="146" height="46" rx="6" fill="#FEF2F2" stroke="{CORAL}" stroke-width="1"/>')
    out.append(f'  <text x="{tx_a(30.6)+73:.1f}" y="{ty_a(545)+16:.1f}" text-anchor="middle" font-family="{FONT_SANS}" font-size="9.8" font-weight="700" fill="{CORAL}">+1 RMB wage -&gt; -240k</text>')
    out.append(f'  <text x="{tx_a(30.6)+73:.1f}" y="{ty_a(545)+30:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="8.8" fill="{SLATE}">600k -&gt; 360k (2N: -480k)</text>')
    out.append(f'  <text x="{tx_a(30.6)+73:.1f}" y="{ty_a(545)+41:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="7.4" fill="{MUTED}">severance_non_monotone_cliff</text>')

    # Legend Panel A
    out.append(f'  <line x1="94" y1="395" x2="116" y2="395" stroke="{CORAL}" stroke-width="2.8"/>')
    out.append(f'  <text x="122" y="399" font-family="{FONT_SANS}" font-size="9.5" fill="{SLATE}">Current Art. 47(2)</text>')
    out.append(f'  <line x1="218" y1="395" x2="240" y2="395" stroke="{TEAL}" stroke-width="2.4" stroke-dasharray="5,3"/>')
    out.append(f'  <text x="246" y="399" font-family="{FONT_SANS}" font-size="9.5" fill="{SLATE}">Lean patch (wage cap only)</text>')

    # ---------------- Panel B: Company Law Art. 252 Statutory Penalty Inversion ----------------
    bx = 500
    out.append(f'  <rect x="{bx}" y="72" width="452" height="338" rx="10" fill="{LIGHT_BG}" stroke="{BORDER}" stroke-width="1.2"/>')
    out.append(f'  <text x="{bx+18}" y="96" font-family="{FONT_SANS}" font-size="13" font-weight="700" fill="{NAVY}">B. Company Law Art. 252 Penalty Range Inversion</text>')
    out.append(f'  <text x="{bx+18}" y="113" font-family="{FONT_SANS}" font-size="10.2" fill="{MUTED}">Ordinary default (50k–200k) vs. &quot;Serious&quot; default (5%–15%, unfloored)</text>')

    qx, qy, qw, qh = bx + 62, 140, 368, 200
    u_min, u_max = 0.0, 2000.0   # unpaid capital in k RMB
    f_min, f_max = 0.0, 300.0    # fine in k RMB

    def tx_b(val: float) -> float:
        return qx + ((val - u_min) / (u_max - u_min)) * qw

    def ty_b(val: float) -> float:
        return qy + qh - ((val - f_min) / (f_max - f_min)) * qh

    # Gridlines Panel B
    for fv in (0, 50, 100, 200, 300):
        yy = ty_b(fv)
        out.append(f'  <line x1="{qx}" y1="{yy:.1f}" x2="{qx+qw}" y2="{yy:.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'  <text x="{qx-7}" y="{yy+3.5:.1f}" text-anchor="end" font-family="{FONT_MONO}" font-size="9.5" fill="{MUTED}">{fv}k</text>')
    for uv in (0, 333, 1000, 1333, 2000):
        xx = tx_b(uv)
        out.append(f'  <line x1="{xx:.1f}" y1="{qy}" x2="{xx:.1f}" y2="{qy+qh}" stroke="{GRID}" stroke-width="1"/>')
        lbl = f"{uv/1000:.2f}M" if uv >= 1000 else f"{uv}k"
        out.append(f'  <text x="{xx:.1f}" y="{qy+qh+15}" text-anchor="middle" font-family="{FONT_MONO}" font-size="9" fill="{MUTED}">{lbl}</text>')

    # Shaded disjoint inversion region (0 to 333.33k)
    out.append(f'  <rect x="{tx_b(0):.1f}" y="{qy}" width="{tx_b(333.33)-tx_b(0):.1f}" height="{qh}" fill="#FEE2E2" opacity="0.65"/>')

    # Ordinary range band (50k to 200k): blue translucent band
    out.append(f'  <rect x="{tx_b(0):.1f}" y="{ty_b(200):.1f}" width="{qw}" height="{ty_b(50)-ty_b(200):.1f}" fill="{BLUE}" opacity="0.16"/>')
    out.append(f'  <line x1="{tx_b(0):.1f}" y1="{ty_b(200):.1f}" x2="{tx_b(2000):.1f}" y2="{ty_b(200):.1f}" stroke="{BLUE}" stroke-width="1.8" stroke-dasharray="5,3"/>')
    out.append(f'  <line x1="{tx_b(0):.1f}" y1="{ty_b(50):.1f}" x2="{tx_b(2000):.1f}" y2="{ty_b(50):.1f}" stroke="{BLUE}" stroke-width="1.8"/>')

    # Serious range wedge (5% to 15% of unpaid capital): coral translucent polygon
    pts_serious = f"{tx_b(0):.1f},{ty_b(0):.1f} {tx_b(2000):.1f},{ty_b(300):.1f} {tx_b(2000):.1f},{ty_b(100):.1f}"
    out.append(f'  <polygon points="{pts_serious}" fill="{CORAL}" opacity="0.28"/>')
    out.append(f'  <line x1="{tx_b(0):.1f}" y1="{ty_b(0):.1f}" x2="{tx_b(2000):.1f}" y2="{ty_b(300):.1f}" stroke="{CORAL}" stroke-width="2.4"/>')
    out.append(f'  <line x1="{tx_b(0):.1f}" y1="{ty_b(0):.1f}" x2="{tx_b(2000):.1f}" y2="{ty_b(100):.1f}" stroke="{CORAL}" stroke-width="2.0" stroke-dasharray="4,2"/>')

    # Threshold vertical dashed line at 333.33k
    out.append(f'  <line x1="{tx_b(333.33):.1f}" y1="{qy}" x2="{tx_b(333.33):.1f}" y2="{qy+qh}" stroke="{CORAL}" stroke-width="1.4" stroke-dasharray="3,3"/>')
    out.append(f'  <circle cx="{tx_b(333.33):.1f}" cy="{ty_b(50):.1f}" r="4" fill="{CORAL}"/>')

    # Axes Panel B
    out.append(f'  <line x1="{qx}" y1="{qy+qh}" x2="{qx+qw}" y2="{qy+qh}" stroke="{SLATE}" stroke-width="1.2"/>')
    out.append(f'  <line x1="{qx}" y1="{qy}" x2="{qx}" y2="{qy+qh}" stroke="{SLATE}" stroke-width="1.2"/>')
    out.append(f'  <text x="{qx+qw/2:.1f}" y="{qy+qh+34}" text-anchor="middle" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}">Unpaid / Fictitious Capital (RMB)</text>')
    out.append(f'  <text x="{bx+18}" y="{qy+qh/2:.1f}" text-anchor="middle" font-family="{FONT_SANS}" font-size="10.5" fill="{SLATE}" transform="rotate(-90 {bx+18} {qy+qh/2:.1f})">Statutory Fine (k RMB)</text>')

    # Callout in Panel B
    out.append(f'  <rect x="{tx_b(380):.1f}" y="{ty_b(292):.1f}" width="186" height="46" rx="6" fill="#FEF2F2" stroke="{CORAL}" stroke-width="1"/>')
    out.append(f'  <text x="{tx_b(380)+93:.1f}" y="{ty_b(292)+16:.1f}" text-anchor="middle" font-family="{FONT_SANS}" font-size="9.8" font-weight="700" fill="{CORAL}">Disjoint Inversion (&lt;333.3k)</text>')
    out.append(f'  <text x="{tx_b(380)+93:.1f}" y="{ty_b(292)+30:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="8.8" fill="{SLATE}">100k: serious 5k–15k &lt; ord 50k</text>')
    out.append(f'  <text x="{tx_b(380)+93:.1f}" y="{ty_b(292)+41:.1f}" text-anchor="middle" font-family="{FONT_MONO}" font-size="8.2" fill="{MUTED}">art252_disjoint_penalty_inversion</text>')

    # Legend Panel B
    out.append(f'  <rect x="{qx+4}" y="389" width="12" height="10" rx="2" fill="{BLUE}" opacity="0.45" stroke="{BLUE}"/>')
    out.append(f'  <text x="{qx+21}" y="399" font-family="{FONT_SANS}" font-size="9.8" fill="{SLATE}">Ordinary (50k–200k)</text>')
    out.append(f'  <rect x="{qx+152}" y="389" width="12" height="10" rx="2" fill="{CORAL}" opacity="0.45" stroke="{CORAL}"/>')
    out.append(f'  <text x="{qx+169}" y="399" font-family="{FONT_SANS}" font-size="9.8" fill="{SLATE}">Serious (5%–15%)</text>')

    out.append("</svg>")
    return "\n".join(out) + "\n"


def generate_all(check: bool = False) -> int:
    bench = json.loads((ROOT / "reports" / "national_310_benchmarks.json").read_text(encoding="utf-8"))
    pred = json.loads((ROOT / "reports" / "legislative_predictive_power.json").read_text(encoding="utf-8"))
    summary = json.loads((ROOT / "results" / "summary.json").read_text(encoding="utf-8"))
    norm_rpt = json.loads((ROOT / "results" / "norm_pilot" / "compiler_report.json").read_text(encoding="utf-8"))
    faults = [
        json.loads(ln)
        for ln in (ROOT / "results" / "national_310" / "faults.jsonl").read_text(encoding="utf-8").splitlines()
        if ln.strip()
    ]

    import re as _re

    axiom_txt = (ROOT / "CnLaw" / "AxiomAudit.lean").read_text(encoding="utf-8")
    audited_theorems = len(_re.findall(r"^\s*#print\s+axioms\s+", axiom_txt, _re.MULTILINE))

    outputs = {
        FIG_DIR / "fig1_architecture.svg": build_fig1_architecture(bench, summary, norm_rpt, audited_theorems),
        FIG_DIR / "fig2_national_310_breakdown.svg": build_fig2_national_310(bench, faults),
        FIG_DIR / "fig3_predictive_power.svg": build_fig3_predictive_power(pred),
        FIG_DIR / "fig4_flagship_cliffs.svg": build_fig4_flagship_cliffs(),
    }

    ok = True
    for path, content in outputs.items():
        if check:
            cur = path.read_text(encoding="utf-8") if path.exists() else ""
            if cur != content:
                print(f"OUT OF SYNC: {path.relative_to(ROOT).as_posix()}", file=sys.stderr)
                ok = False
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8", newline="\n")
            print(f"Wrote {path.relative_to(ROOT).as_posix()} ({len(content):,} bytes)")

    if check:
        if ok:
            print(f"Paper figures sync check passed ({len(outputs)} SVGs up to date).")
            return 0
        return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if generated SVGs differ from disk")
    args = parser.parse_args()
    return generate_all(check=args.check)


if __name__ == "__main__":
    raise SystemExit(main())
