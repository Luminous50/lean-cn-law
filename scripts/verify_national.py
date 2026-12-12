#!/usr/bin/env python3
"""Pure-kernel verification suite for `CnLawNational` (300-Statute Layer-1 & Layer-2 library).

Runs:
1. Balanced lexer scan for zero `sorry`, `admit`, `native_decide`, custom `axiom`,
   and `maxRecDepth` overrides across every `.lean` file in `CnLawNational/`.
2. Full Lean 4.36.0 compilation (`lake build CnLawNational`).
3. Complete declaration inventory verifying every public `theorem` in `CnLawNational`
   is audited by `CnLawNational/AxiomAudit.lean`.
4. Strict `#print axioms` allowlist check (`{propext, Classical.choice, Quot.sound}`).
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from verify import (  # noqa: E402
    lean_cmd,
    run_cmd,
    strip_lean_comments_and_strings,
    verify_axiom_output_allowlist,
)


def national_lean_files() -> list[pathlib.Path]:
    files = sorted((ROOT / "CnLawNational").rglob("*.lean"))
    root_file = ROOT / "CnLawNational.lean"
    if root_file.is_file():
        files.append(root_file)
    return files


def check_purity(files: list[pathlib.Path]) -> None:
    bad: list[str] = []
    forbid_pat = re.compile(r"\b(sorry|admit|native_decide|maxRecDepth)\b")
    axiom_pat = re.compile(r"(?:^|\s)(?:(?:private|protected|noncomputable|@\[[^\]]*\])\s+)*axiom\s+")
    for path in files:
        cleaned = strip_lean_comments_and_strings(path.read_text(encoding="utf-8"))
        if forbid_pat.search(cleaned):
            bad.append(f"{path.relative_to(ROOT)}: contains forbidden token (sorry/admit/native_decide/maxRecDepth)")
        if axiom_pat.search(cleaned):
            bad.append(f"{path.relative_to(ROOT)}: contains custom axiom declaration")
    if bad:
        raise RuntimeError("Purity check failed for CnLawNational:\n  " + "\n  ".join(bad))
    print(f"Purity check passed across {len(files)} CnLawNational Lean files (0 sorry/admit/native_decide/axiom/maxRecDepth).")


def collect_declared_theorems(files: list[pathlib.Path]) -> set[str]:
    """Collect fully qualified public theorem names from generated/authored CnLawNational modules."""
    ns_re = re.compile(r"^\s*namespace\s+([A-Za-z0-9_.]+)\s*$")
    end_re = re.compile(r"^\s*end\s+([A-Za-z0-9_.]+)\s*$")
    thm_re = re.compile(r"^\s*(?:(?:protected|noncomputable|@\[[^\]]*\])\s+)*theorem\s+([A-Za-z_][A-Za-z0-9_']*)\b")
    found: set[str] = set()
    for path in files:
        if path.name == "AxiomAudit.lean":
            continue
        cleaned = strip_lean_comments_and_strings(path.read_text(encoding="utf-8"))
        ns_stack: list[str] = []
        for line in cleaned.splitlines():
            m_ns = ns_re.match(line)
            if m_ns:
                ns_stack.append(m_ns.group(1))
                continue
            m_end = end_re.match(line)
            if m_end and ns_stack:
                ns_stack.pop()
                continue
            m_thm = thm_re.match(line)
            if m_thm:
                prefix = ".".join(ns_stack)
                name = f"{prefix}.{m_thm.group(1)}" if prefix else m_thm.group(1)
                found.add(name)
    return found


def parse_audit_file(audit_path: pathlib.Path) -> set[str]:
    pat = re.compile(r"^\s*#print\s+axioms\s+([A-Za-z0-9_.']+)\s*$")
    audited: set[str] = set()
    for line in audit_path.read_text(encoding="utf-8").splitlines():
        m = pat.match(line)
        if m:
            audited.add(m.group(1))
    return audited


def main() -> int:
    files = national_lean_files()
    if not files:
        raise RuntimeError("No CnLawNational Lean files found.")
    check_purity(files)

    declared = collect_declared_theorems(files)
    audit_path = ROOT / "CnLawNational" / "AxiomAudit.lean"
    audited = parse_audit_file(audit_path)
    missing = sorted(declared - audited)
    if missing:
        raise RuntimeError(
            f"{len(missing)} CnLawNational theorems missing from CnLawNational/AxiomAudit.lean:\n  "
            + "\n  ".join(missing[:20])
        )
    print(f"Verified CnLawNational/AxiomAudit.lean covers all {len(declared)} declared public theorems.")

    run_cmd(lean_cmd("lake build CnLawNational"))
    audit_out = run_cmd(lean_cmd("lake env lean CnLawNational/AxiomAudit.lean"), display_output=False)
    if "sorryAx" in audit_out or "error:" in audit_out:
        print(audit_out)
        raise RuntimeError("CnLawNational axiom audit reported sorryAx or errors!")
    verify_axiom_output_allowlist(audit_out, audited)
    print(f"CnLawNational full kernel build & axiom audit PASSED ({len(audited)} theorems, standard axioms only).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
