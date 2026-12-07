"""
End-to-end verification pipeline for Paper 3 (Open2D Auditable Public Layer).

Verifies:
1. Rust TCB unit tests (`cargo test`) & zero-libm check (`build.py --check-only`)
2. Standalone zero-dependency auditor (`auditor/audit_standalone.py`) on `certificates/cegis_certificates.json.xz`
   in both Rust DLL and Pure-Python Decimal 50d modes
3. Adversarial mutation suite (`pytest tests/test_audit_mutations.py`)
4. Lean 4.36.0 formal proofs & axiom check (`lake build` + `CheckAxioms.lean`)
5. Bilingual figure/table generation (--lang all) & Typst manuscript compilation (ES + EN)
"""

from __future__ import annotations

import argparse
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parent


def _run(cmd: list[str], cwd: Path = ROOT, label: str = "") -> None:
    print(f"=== {label or ' '.join(cmd)} ===", flush=True)
    proc = subprocess.run(cmd, cwd=str(cwd), check=False)
    if proc.returncode != 0:
        raise SystemExit(f"Step failed ({proc.returncode}): {label or ' '.join(cmd)}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Paper 3 end-to-end verification")
    parser.add_argument("--skip-lean", action="store_true", help="Skip Lean 4 build & axiom verification")
    parser.add_argument("--skip-paper", action="store_true", help="Skip figure/table generation & Typst compile")
    args = parser.parse_args()

    _run(["cargo", "test"], cwd=ROOT / "rust_verifier", label="Rust TCB cargo test")
    _run([sys.executable, str(ROOT / "rust_verifier" / "build.py"), "--check-only"], label="Verify zero-libm TCB")

    archive = ROOT / "certificates" / "cegis_certificates.json.xz"
    _run([sys.executable, str(ROOT / "auditor" / "audit_standalone.py"), str(archive)], label="Audit archive (Rust DLL)")
    _run([sys.executable, str(ROOT / "auditor" / "audit_standalone.py"), str(archive), "--pure-python"], label="Audit archive (Pure-Python Decimal 50d)")

    _run([sys.executable, "-m", "pytest", "tests/test_audit_mutations.py", "-v"], cwd=ROOT, label="Adversarial mutations")

    if not args.skip_lean:
        _run(["lake", "build"], cwd=ROOT / "lean", label="Lean 4 lake build")
        _run(["lake", "env", "lean", "CheckAxioms.lean"], cwd=ROOT / "lean", label="Lean 4 CheckAxioms")

    if not args.skip_paper:
        _run([sys.executable, str(ROOT / "paper" / "generate_figures.py"), "--lang", "all"], cwd=ROOT, label="Generate Paper 3 figures (ES/EN)")
        _run([sys.executable, str(ROOT / "paper" / "generate_tables.py"), "--lang", "all"], cwd=ROOT, label="Generate Paper 3 tables (ES/EN)")
        _run(
            [
                sys.executable,
                "-c",
                "import typst; typst.compile('paper/main_es.typ', output='paper/main_es.pdf'); typst.compile('paper/main_en.typ', output='paper/main_en.pdf')",
            ],
            cwd=ROOT,
            label="Compile Typst manuscripts (ES + EN)",
        )

    print("\n[OK] Paper 3 end-to-end verification PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
