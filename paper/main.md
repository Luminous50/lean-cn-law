# Machine-Checked Legislation at National Scale: Formal Verification, Fail-Closed Rule Compilation, and Doctrinal Restraint for Chinese Statutory Law

**Authors**: Yin-Kai Yu and the `lean-cn-law` Contributors  
**Status**: Working Paper Draft (December 2026) · **Authoritative LaTeX Source**: [`paper/main.tex`](main.tex) · **Bibliography**: [`paper/refs.bib`](refs.bib)  
**Repository**: <https://github.com/lean-cn-law/lean-cn-law> (Apache-2.0; PRC statutory texts are public domain under PRC Copyright Law Art. 5(1))

---

## Abstract

Large-scale statutory codes govern billions of citizens yet rarely undergo machine-checked verification prior to enactment or across successive codifications. Prior efforts in computational law face a persistent trilemma: hand-crafted formalizations deliver airtight proofs on narrow statutory fragments but do not scale to national statute books; pure static parsers scale broadly but miss semantic paradoxes such as non-monotone economic cliffs; and unconstrained large language models (LLMs) read legal prose at high throughput but hallucinate statutory citations and distort legal terms.

We present **`lean-cn-law`**, an open-source, four-layer zero-trust verification framework for statutory law of the People's Republic of China (PRC) built on **Lean 4.36.0** and **Z3**. Our architecture separates (i) SHA-256-pinned verbatim corpus ingestion, (ii) zero-LLM deterministic national static auditing, (iii) fail-closed LLM compilation into an ASCII-keyed, verbatim-Chinese typed norm intermediate representation (`Norm` IR), and (iv) pure-kernel executable Lean 4 modeling equipped with explicit jurisprudential safeguards: open-texture tagging, multi-interpretation robustness checks, and type-checked interpretive authority.

Across all **310 national statutes** in the National People's Congress (NPC) catalogue (**300 live statutes, 10 repealed on August 15, 2026 by the *Ecological Environment Code*, 23,257 articles, 37,866 paragraphs, 3,503 explicit cross-references, and 611 extracted definitions**), our deterministic static engine proves **0 dangling article references** and **0 numbering gaps**, yet uncovers **137 high-signal defects**: **23 live statutory citations to expressly repealed laws**, **1 delimiter typo**, **15 cross-statute divergent definitions**, and **98 stale pre-2018/2023 state-organ names**, backed by kernel-checked Lean 4 proofs and **100.0% recall (250/250)** on seeded-fault mutation benchmarks. Alongside this national scan, 72 curated official corpora (3,919 articles) host **1,806 kernel-audited public theorems** with zero `sorry` and only standard Lean axioms, uncovering severe semantic anomalies—including a 240,000 RMB severance cliff, six annual-bonus cliffs up to 87,999.45 RMB, an exact-50% controlling-shareholder gap, a disjoint statutory penalty inversion, and a 150% bankruptcy voting-ratio mismatch—together with pre-enactment Lean 4 verification of the August 2026 *Enterprise Bankruptcy Law* Second-Reading Draft. Our fail-closed `Norm` IR pilot compiles **39/39 rules (100%)** into 117 kernel-checked Lean 4 `by decide` proofs (`example` declarations) while deterministically rejecting **6/6 (100%)** adversarial hallucinations. Finally, a historical backtest over the NPC statutory Git timeline (*letting the legislature act as referee*) shows that machine-flagged statutes were amended at **3.95×** the baseline rate within one year of the 2018 institutional reform (odds ratio 4.59, exact one-sided Fisher $p = 0.0081$), and whenever flagged statutes were subsequently amended, the NPC directly repaired **61.1%–80.0%** of the exact tokens flagged by our verifier.

---

## 1. Introduction & Four-Layer Zero-Trust Architecture

![Four-Layer Zero-Trust Legal Formalization Pipeline](figures/fig1_architecture.svg)

`lean-cn-law` resolves the scale-versus-trust and formal-versus-doctrinal tensions through four cleanly separated layers:

1. **Layer 0 (Verbatim SHA-256 Pinning & Scheme-A External Mirror Hygiene)**: 72 curated official corpora (`corpus/manifest.json`: 22 national laws, 35 judicial interpretations—including 26 civil judicial interpretations totaling 753 articles—and 15 administrative/departmental/tax instruments; 3,919 numbered articles) plus 2 historical editions locked by SHA-256, paired with pinned commit `lexifina/china-law@8cfb75cfc5` for all 310 NPC national statutes without bloating Git with 23,000+ loose Markdown files. Commercial treatises are strictly excluded via `.gitignore` (`local_refs/`).
2. **Layer 1 (Zero-LLM Deterministic National Static Compiler)**: Pure Python parsers and sharded Lean generators check article/paragraph hierarchy, cross-statute citations, explicit statutory definitions (`本法所称……是指……`), delimiter balance, citations to expressly repealed laws, and abolished pre-2018/2023 agency titles—with sentence-level repeal/transitional-clause filters and kernel-checked proofs in [`CnLaw/Generated/NationalAudit310.lean`](../CnLaw/Generated/NationalAudit310.lean).
3. **Layer 2 (Fail-Closed Chinese `Norm` IR & Deterministic Screening)**: Parallel LLM reading outputs typed deontic rules (`cnlaw.norm.v1`) keeping **ASCII English schema keys** while preserving **100% original verbatim Chinese** in all substantive fields (`who`, `what`, `when`, `amt`, `scope`, `cond`, `exc`, `quote`). Three deterministic fail-closed gates (`scripts/norm_batch.py`) reject any rule with a bad digest/path, a single-character quote mismatch, or an unindexed/inactive citation before generating Lean 4 coverage proofs, complemented by `scripts/screen_logic.py` and Z3 boundary search.
4. **Layer 3 (Pure Lean 4.36.0 Kernel & Jurisprudential Restraint)**: 1,806 audited public theorems (zero `sorry`, zero custom axioms, `{propext, Classical.choice, Quot.sound}` only) reinforced by four doctrinal safeguards: explicit `OpenTextureTag` markers (preserving human judicial discretion on 1,367/3,919 = 34.9% of curated articles, 29.9% in the Phase 1 pilot), three-tier normative taxonomy (`legislativeDefect` / `interpretiveGap` / `constructiveLeave`), multi-interpretation robustness (`CnLaw/Kernel/Interpretation.lean`), and orthogonal type-checked interpretive authority (`CnLaw/Kernel/InterpretiveAuthority.lean`).

---

## 2. Empirical Audit of All 310 PRC National Statutes

![310-Statute National Static Audit Breakdown and Cross-Jurisdictional Profile](figures/fig2_national_310_breakdown.svg)

Reconciling all 310 statutes in the March 12, 2026 NPC Catalogue against `lexifina/china-law@8cfb75cfc5` (using Git commit-date fallback across 138 single-edition directories and honoring official NPC repeal dates) yields **292 exact live effective-date matches**, **10 laws repealed on August 15, 2026 by *Ecological Environment Code* Art. 1242** (including 2 still unmarked in the upstream mirror), **3 newer post-March 2026 revisions**, and **5 upstream date discrepancies** (all 10 items logged in [`reports/china_law_upstream_errata.md`](../reports/china_law_upstream_errata.md)).

| Family | Kind | Basis | Count | Summary / Kernel Certificate |
|---|---|---|---:|---|
| `reference` | `refToInactive` | `proved` | **23** | Live citations to repealed laws (14 post-Civil Code, 9 post-2026 Eco Code) |
| `reference` | `danglingRef` | `proved` | **0** | Checked across 3,503 explicit article/paragraph references |
| `numbering` | `designationGap` | `proved` | **0** | Checked across 23,257 numbered articles |
| `numbering` | `duplicateDesignation` | `proved` | **0** | Checked across 300 live national statutes |
| `wording` | `punctuation` | `proved` | **1** | Mixed fullwidth/halfwidth parenthesis `（一)` in *Compulsory Education Law* Art. 53 |
| `logic` | `conflictingDefinition` | `mechanical` | **15** | Divergent statutory definitions across $\ge 2$ live national laws (out of 611 defs) |
| `outdated` | `staleName` | `mechanical` | **98** | Pre-2018/2023 abolished state-organ titles still present in operative text |
| **Total** | **24 Lean-proved, 113 mechanical** | — | **137** | **6 theorems in `NationalAudit310.lean` (26 repeal/transition clauses filtered)** |

**Cross-Jurisdictional Insight**: Unlike the decentralized U.S. federal baseline reported by `lexifina/lean-us-law@07d1dc15` (Dec 10, 2026: 65,233 total faults, including 16,422 dangling references, 9,753 `refToInactive`, 263 numbering faults, 1,525 proved punctuation errors, and 1,445 stale names), centralized NPC editorial consolidation achieves **zero** dangling article references and **zero** numbering gaps across 23,257 articles—yet centralized mega-codifications (2020 *Civil Code*, 2026 *Ecological Environment Code*) and ministerial reorganizations (2018/2023) leave synchronized **cross-statute residual lag** across specialized laws awaiting future revision.

---

## 3. Deep Executable Semantic Proofs & Pre-Enactment Verification

![Executable Lean 4 Counterexamples: Severance Cliff and Penalty Inversion](figures/fig4_flagship_cliffs.svg)

| Statute / Provision | Taxonomy | Status | Lean 4 Theorem | Machine-Checked Property |
|---|---|---|---|---|
| *Labor Contract Law* Art. 47(2) | `legislativeDefect` | Confirmed | `severance_non_monotone_cliff` | Universal cliff for all $\text{avg}>0$, tenure $>12$y (+1 RMB $\to$ -240k RMB at 20y); 2 monotone patches proved |
| MOF/STA [2023] No. 30 Art. 1 | `legislativeDefect` | Confirmed | `bonus_all_six_cliffs` | All 6 thresholds (36k–960k) invert net pay (up to -87,999.45 RMB); parent tax table proved strictly monotone |
| *Company Law* (2023) Art. 265(2) | `legislativeDefect` | Confirmed | `art265_non_monotone_at_half` | Prong 1 ($>50\%$) and Prong 2 ($<50\%$) omit exact 50% stake with material voting influence |
| *Company Law* (2023) Art. 252 | `legislativeDefect` | Confirmed | `art252_disjoint_penalty_inversion` | Below 333,333.34 RMB unpaid capital, "serious" 5%–15% ceiling sits strictly below ordinary 50k floor |
| *Bankruptcy Law* Arts. 59(3)/64(1) | `interpretiveGap` | Confirmed | `art64_secured_voter_amount_divergence` | Secured voters over unsecured-only denominator allow 150% ratio & 0% unsecured approval |
| 2026 Bankruptcy Draft Art. 81(1) | Pre-enactment | Verified | `art81_amount_within_electorate`, `art81_absent_eligible_amount_boundary` | Proves draft caps ratio $\le 100\%$, while surfacing absent eligible creditor denominator boundary |
| *Company Law* Arts. 52(2)/66(3) | `interpretiveGap` | Under review | `art52_art66_deadlock_not_robust` | Multi-interpretation model shows deadlock resolves under SAMR [2026] No. 5 (effective May 1, 2026) |

---

## 4. Four-Axis Quantitative Evaluation (`STANDARDS.md`)

![Git-History Legislative Predictive Power Backtest](figures/fig3_predictive_power.svg)

1. **Verbatim Precision & Automated Logic Screening**: 24/24 (100.0%) verbatim precision on Lean-proved national findings; `scripts/screen_logic.py` screens all 22 deep findings (21/22 verify against pinned local corpora; the 1 external tax policy announcement `mof_sta_2023_30` is flagged both as external and for its `2027-12-31` sunset, leaving 15 confirmed clean passes).
2. **Seeded-Fault Mutation Recall**: **250/250 (100.0%)** across all 5 defect families (50/50 each for `refToInactive`, `danglingRef`, `designationGap`, `punctuation`, `staleName`).
3. **Fail-Closed `Norm` IR Compiler**: **39/39 (100.0%)** pilot rules extracted from all 22 articles of the *Individual Income Tax Law* + 5 pillar *Labor Contract Law* articles compile into **117 kernel-checked Lean 4.36.0 `by decide` proofs (`example` declarations)** in 21 seconds; **6/6 (100.0%)** adversarial hallucination injections (tampered SHA-256, 1-char quote change, bad path, invalid kind, dangling ref, broken JSON) rejected fail-closed.
4. **Git-History Legislative Predictive Power (`lexifina/china-law`, $N=215$ live statutes per anchor)**:

| Anchor ($T_0$) | Horizon | Flagged Amended | Unflagged Amended | Relative Risk | Odds Ratio | Fisher $p$ (1-sided) |
|---|---|---:|---:|---:|---:|---:|
| **2019-01-01** | 1-Year (`2020`) | **17.95%** (7/39) | 4.55% (8/176) | **3.95×** | **4.59** | **0.0081** |
| ($n_F=39, n_U=176$) | 3-Year (`2022`) | 28.21% (11/39) | 21.59% (38/176) | 1.31× | 1.43 | 0.2442 |
| | 5-Year (`2024`) | 30.77% (12/39) | 28.98% (51/176) | 1.06× | 1.09 | 0.4819 |
| | All (`to 2026`) | 38.46% (15/39) | 44.32% (78/176) | 0.87× | 0.79 | 0.8008 |
| | **Word-level repair** | **61.1%** (11/18 flagged defect types removed/replaced across 15 amended flagged laws through 2026) | | | | |
| **2021-01-02** | 1-Year (`2022`) | 15.91% (7/44) | 11.70% (20/171) | 1.36× | 1.43 | 0.2999 |
| ($n_F=44, n_U=171$) | 3-Year (`2024`) | 18.18% (8/44) | 19.30% (33/171) | 0.94× | 0.93 | 0.6403 |
| | 5-Year (`2026`) | 25.00% (11/44) | 32.16% (55/171) | 0.78× | 0.70 | 0.8656 |
| | All (`to 2026`) | 25.00% (11/44) | 35.67% (61/171) | 0.70× | 0.60 | 0.9377 |
| | **Word-level repair** | **80.0%** (12/15 flagged defect types removed/replaced across 11 amended flagged laws through 2026) | | | | |

---

## 5. Jurisprudential Discussion, Limitations & Reproducibility

See Sections 7–8 of [`paper/main.tex`](main.tex) for the full jurisprudential discussion covering:
- **The Formal-to-Text Fidelity Gap** (funnel defense + 9 departmental Chinese expert review packets containing 77 prioritized top-20-per-branch samples in [`reports/expert_review_packets/`](../reports/expert_review_packets/));
- **Open Texture & Judicial Discretion** (explicit rejection of "robot judge" overreach; 1,367/3,919 = 34.9% curated open-texture preservation);
- **Sub-Statutory Hygiene & Copyright Firewall** (excluding unverified upstream judicial-interpretation repeal counts across 727 current JI directories / 859 archived records and commercial treatises from public Git);
- **Reproducibility**: All proofs, 308 Python tests, vector figure generation (`python scripts/generate_paper_figures.py --check`), and static/backtest pipelines reproduce deterministically from this repository.
