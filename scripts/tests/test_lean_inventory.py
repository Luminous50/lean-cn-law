#!/usr/bin/env python3
"""Compile real Lean fixtures to test the authoritative theorem inventory."""

from __future__ import annotations

import contextlib
import io
import os
import shlex
import shutil
import sys
import tempfile
import unittest
from pathlib import Path, PurePosixPath, PureWindowsPath
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import verify  # noqa: E402


@unittest.skipUnless(shutil.which("lake") or (Path.home() / ".elan/bin/lake").exists(), "Lean toolchain required")
class NativeTheoremInventoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.directory = tempfile.TemporaryDirectory()
        cls.root = Path(cls.directory.name)
        (cls.root / "CnLaw").mkdir()
        cls.module = "InventoryFixture"
        cls.source = cls.root / "InventoryFixture.lean"
        cls.source.write_text("""namespace InventoryOuter
section
theorem
  multiline : True := True.intro
@[simp] theorem α : True := True.intro
theorem «中文定理» : True := True.intro
theorem «a.b» : True := True.intro
theorem a.b : True := True.intro
theorem «a b'» : True := True.intro
theorem «plain» : True := True.intro
theorem _root_.InventoryRoot : True := True.intro
private theorem hidden : True := True.intro
structure Evidence where
  proof : True
def count : Nat → Nat
  | 0 => 0
  | n + 1 => count n + 1
end
end InventoryOuter
""", encoding="utf-8", newline="\r\n")
        cls.expected = {
            "InventoryOuter.multiline", "InventoryOuter.α", "InventoryOuter.«中文定理»",
            "InventoryOuter.«a.b»", "InventoryOuter.a.b", "InventoryOuter.«a b'»",
            "InventoryOuter.plain", "InventoryRoot",
        }
        cls.audit = cls.root / "CnLaw" / "AxiomAudit.lean"
        cls.audit.write_text(
            "\n".join(f"#print axioms {name}" for name in sorted(cls.expected)) + "\n",
            encoding="utf-8",
        )
        command = (
            f"lake env lean -R {shlex.quote(verify.lean_file_path(cls.root))} "
            f"-o {shlex.quote(verify.lean_file_path(cls.source.with_suffix('.olean')))} "
            f"{shlex.quote(verify.lean_file_path(cls.source))}"
        )
        with contextlib.redirect_stdout(io.StringIO()):
            verify.run_cmd(verify.lean_cmd(command))
        cls.orphan = cls.root / "CnLaw" / "Orphan.lean"
        cls.orphan.write_text("theorem Orphan.required : True := True.intro\n", encoding="utf-8")
        with contextlib.redirect_stdout(io.StringIO()):
            verify.run_cmd(verify.lean_cmd(
                f"lake env lean -R {shlex.quote(verify.lean_file_path(cls.root))} "
                f"-o {shlex.quote(verify.lean_file_path(cls.orphan.with_suffix('.olean')))} "
                f"{shlex.quote(verify.lean_file_path(cls.orphan))}"
            ))

    @classmethod
    def tearDownClass(cls) -> None:
        cls.directory.cleanup()

    def fixture_runner(self):
        # Put the fixture package before the real project's CnLaw package.
        # Lake normally prepends the real package to an inherited LEAN_PATH.
        return verify.lean_cmd(
            "lake env env LEAN_PATH=" + shlex.quote(verify.lean_file_path(self.root)) + " lean --stdin"
        )

    def collect(self, modules=None):
        search_path = str(self.root) + os.pathsep + os.environ.get("LEAN_PATH", "")
        command = self.fixture_runner()
        with (
            patch.object(verify, "ROOT", self.root),
            patch.dict(os.environ, {"LEAN_PATH": search_path}),
            patch.object(verify, "lean_cmd", return_value=command),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            return verify.collect_native_theorems(modules or [self.module])

    def test_real_compiled_names_match_explicit_public_theorems(self) -> None:
        public, by_file, audited = self.collect()
        self.assertEqual(set(public), self.expected)
        self.assertEqual(by_file, {"InventoryFixture.lean": self.expected})
        self.assertEqual(audited, self.expected)

    def test_omitted_escaped_theorem_is_rejected(self) -> None:
        original = self.audit.read_text(encoding="utf-8")
        try:
            self.audit.write_text(original.replace("#print axioms InventoryOuter.«a.b»\n", ""), encoding="utf-8")
            public, by_file, audited = self.collect()
            with patch("build_skeleton.SEMANTIC_FAULTS", []), self.assertRaisesRegex(RuntimeError, "missing"):
                verify.verify_axiom_audit_and_fault_decls(public, by_file, audited)
        finally:
            self.audit.write_text(original, encoding="utf-8")

    def test_real_audit_output_matches_canonical_names(self) -> None:
        _, _, audited = self.collect()
        source = "import InventoryFixture\n" + self.audit.read_text(encoding="utf-8")
        with contextlib.redirect_stdout(io.StringIO()):
            output = verify.run_cmd(self.fixture_runner(), input_text=source)
        verify.verify_axiom_output_allowlist(output, audited)

    def test_module_missing_from_root_imports_is_still_enumerated(self) -> None:
        # The temporary root contains no CnLaw.lean importing this module.
        # Source enumeration and explicit inventory imports still find it.
        (self.root / "CnLaw.lean").write_text("", encoding="utf-8")
        (self.root / "Main.lean").write_text("", encoding="utf-8")
        with patch.object(verify, "ROOT", self.root):
            self.assertIn("CnLaw.Orphan", verify.project_lean_modules())
        public, by_file, audited = self.collect([self.module, "CnLaw.Orphan"])
        self.assertEqual(set(public), self.expected | {"Orphan.required"})
        with patch("build_skeleton.SEMANTIC_FAULTS", []), self.assertRaisesRegex(RuntimeError, "Orphan.required"):
            verify.verify_axiom_audit_and_fault_decls(public, by_file, audited)

    def test_unsupported_command_cannot_be_silently_skipped(self) -> None:
        original = self.source.read_text(encoding="utf-8")
        try:
            self.source.write_text(original + "\nrun_cmd pure ()\n", encoding="utf-8")
            with self.assertRaises(RuntimeError):
                self.collect()
        finally:
            self.source.write_text(original, encoding="utf-8")

    def test_uncompiled_explicit_theorem_is_not_treated_as_auxiliary(self) -> None:
        original = self.source.read_text(encoding="utf-8")
        try:
            self.source.write_text(original + "\ntheorem Uncompiled : True := True.intro\n", encoding="utf-8")
            with self.assertRaises(RuntimeError):
                self.collect()
        finally:
            self.source.write_text(original, encoding="utf-8")


class NativeInventoryPayloadTests(unittest.TestCase):
    def test_windows_paths_are_translated_for_wsl(self) -> None:
        self.assertEqual(
            verify.lean_file_path(PureWindowsPath(r"C:\Users\Example User\repo\CnLaw\AxiomAudit.lean"), platform="nt"),
            "/mnt/c/Users/Example User/repo/CnLaw/AxiomAudit.lean",
        )
        self.assertEqual(
            verify.lean_file_path(PurePosixPath("/tmp/audit.lean"), platform="posix"),
            "/tmp/audit.lean",
        )
        with self.assertRaises(RuntimeError):
            verify.lean_file_path(PureWindowsPath(r"\\server\share\audit.lean"), platform="nt")

    def test_missing_or_malformed_inventory_is_rejected(self) -> None:
        payloads = (
            {},
            {"theorems": [], "audited": []},
            {"theorems": [{"name": "Example.t", "module": "Other"}], "audited": []},
            {"theorems": [{"name": "Example.t", "module": "CnLaw.Example"}], "audited": [None]},
        )
        for payload in payloads:
            with self.subTest(payload=payload), patch.object(verify, "run_native_inventory_query", return_value=payload):
                with self.assertRaises(RuntimeError):
                    verify.collect_native_theorems(["CnLaw.Example"])


if __name__ == "__main__":
    unittest.main()
