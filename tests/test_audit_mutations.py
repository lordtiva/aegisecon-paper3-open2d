"""Adversarial mutation tests for P3 (`auditor/audit_standalone.py`).

All tests run exclusively against the frozen archive `certificates/cegis_certificates.json.xz`
(zero synthesis/VFI calls).
"""

from __future__ import annotations

import copy
import hashlib
import json
import lzma
from pathlib import Path
import subprocess
import sys
import pytest

from auditor.audit_standalone import audit_archive


ROOT = Path(__file__).resolve().parent.parent
ARCHIVE_PATH = ROOT / "certificates" / "cegis_certificates.json.xz"
AUDITOR_SCRIPT = ROOT / "auditor" / "audit_standalone.py"


def _write_mutated_archive(
    tmp_path: Path,
    name: str,
    models_dict: dict,
    corrupt_sha: bool = False,
) -> Path:
    sha = hashlib.sha256(json.dumps(models_dict, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()
    if corrupt_sha:
        sha = ("0" if sha[0] != "0" else "1") + sha[1:]
    env = {
        "schema_version": "aegisecon-p3-open2d",
        "sha256_models": sha,
        "models": models_dict,
    }
    out = tmp_path / f"{name}.json.xz"
    with lzma.open(out, "wb", preset=1) as fh:
        fh.write(json.dumps(env, separators=(",", ":")).encode("utf-8"))
    return out


def _assert_rejected(archive: Path, model_name: str, both_modes: bool = True) -> None:
    ok_rust, res_rust = audit_archive(archive, pure_python=False, model_name=model_name)
    assert ok_rust is False, f"Rust auditor unexpectedly passed {model_name}: {res_rust}"
    if both_modes:
        ok_py, res_py = audit_archive(archive, pure_python=True, model_name=model_name)
        assert ok_py is False, f"Pure-Python auditor unexpectedly passed {model_name}: {res_py}"


@pytest.fixture(scope="module")
def base_models() -> dict:
    assert ARCHIVE_PATH.exists(), f"Missing archive: {ARCHIVE_PATH}"
    with lzma.open(ARCHIVE_PATH, "rb") as fh:
        return json.loads(fh.read().decode("utf-8"))["models"]


def test_clean_cli_both_modes():
    for extra in ([], ["--pure-python"]):
        proc = subprocess.run(
            [sys.executable, str(AUDITOR_SCRIPT), str(ARCHIVE_PATH), "--model", "autarky_regression", *extra],
            capture_output=True,
            text=True,
            check=False,
        )
        assert proc.returncode == 0, f"Clean audit failed ({extra}): {proc.stdout}\n{proc.stderr}"
        assert "[PASS]" in proc.stdout


def test_mutations_m1_to_m9(tmp_path: Path, base_models: dict):
    c1a = copy.deepcopy(base_models["case1a_mvs_open_th150"])
    c3 = copy.deepcopy(base_models["case3_markov_ss_th150"])
    caut = copy.deepcopy(base_models["autarky_regression"])

    # M1: SHA-256 corruption
    p_m1 = _write_mutated_archive(tmp_path, "m1_sha", {"autarky_regression": copy.deepcopy(caut)}, corrupt_sha=True)
    ok_r, _ = audit_archive(p_m1, pure_python=False)
    ok_p, _ = audit_archive(p_m1, pure_python=True)
    assert not ok_r and not ok_p

    # M2: Non-increasing j_psi slope
    m2 = copy.deepcopy(c1a)
    m2["j_psi"][0][4] = m2["j_psi"][0][3]
    p_m2 = _write_mutated_archive(tmp_path, "m2_j_slope", {"case1a_mvs_open_th150": m2})
    _assert_rejected(p_m2, "case1a_mvs_open_th150", both_modes=True)

    # M3: Stage 1 violation (lower j_psi below beta * E[Psi] while keeping positive slopes)
    m3 = copy.deepcopy(c1a)
    m3["j_psi"][0] = [float(x) - 5.0 for x in m3["j_psi"][0]]
    p_m3 = _write_mutated_archive(tmp_path, "m3_stage1", {"case1a_mvs_open_th150": m3})
    _assert_rejected(p_m3, "case1a_mvs_open_th150", both_modes=False)

    # M4: Stage 2 violation (lower psi_vals[0] sharply)
    m4 = copy.deepcopy(c1a)
    m4["psi_vals"][0] = [float(x) - 2.0 for x in m4["psi_vals"][0]]
    p_m4 = _write_mutated_archive(tmp_path, "m4_stage2", {"case1a_mvs_open_th150": m4})
    _assert_rejected(p_m4, "case1a_mvs_open_th150", both_modes=False)

    # M5: 2-slope tail violation (raise tail C)
    m5 = copy.deepcopy(c1a)
    m5["tail"]["C"] = float(m5["tail"]["C"]) + 50.0
    p_m5 = _write_mutated_archive(tmp_path, "m5_tail", {"case1a_mvs_open_th150": m5})
    _assert_rejected(p_m5, "case1a_mvs_open_th150", both_modes=True)

    # M6: Witness W <= psi_def violation
    m6 = copy.deepcopy(c1a)
    mid = len(m6["w_vals"][0]) // 2
    m6["w_vals"][0][mid] = float(m6["psi_def"]["psi_def_mesh"][0][mid]) - 0.5
    p_m6 = _write_mutated_archive(tmp_path, "m6_w_def", {"case1a_mvs_open_th150": m6})
    _assert_rejected(p_m6, "case1a_mvs_open_th150", both_modes=True)

    # M7: Markov Doob E_tau_ub tampering in case3
    m7 = copy.deepcopy(c3)
    m7["doob"]["E_tau_ub"] = 1.0
    p_m7 = _write_mutated_archive(tmp_path, "m7_markov_doob", {"case3_markov_ss_th150": m7})
    _assert_rejected(p_m7, "case3_markov_ss_th150", both_modes=True)

    # M8: Autarky 1D T_cert tampering
    m8 = copy.deepcopy(caut)
    m8["T_cert"] = 1
    p_m8 = _write_mutated_archive(tmp_path, "m8_autarky", {"autarky_regression": m8})
    _assert_rejected(p_m8, "autarky_regression", both_modes=True)

    # M9: Clean negative control (unmodified case1a passes both modes)
    p_m9 = _write_mutated_archive(tmp_path, "m9_clean", {"case1a_mvs_open_th150": copy.deepcopy(c1a)})
    ok_r9, res_r9 = audit_archive(p_m9, pure_python=False, model_name="case1a_mvs_open_th150")
    ok_p9, res_p9 = audit_archive(p_m9, pure_python=True, model_name="case1a_mvs_open_th150")
    assert ok_r9, f"Clean control failed Rust: {res_r9}"
    assert ok_p9, f"Clean control failed Python: {res_p9}"
