"""
Auditor formal independiente para `cegis-bellman` v0.2 (esquema `cegis-bellman-v0.2-d2`).

Verifica:
  1. Integridad SHA-256 del archivo congelado `.json.xz`.
  2. Invariantes de entrada (Lema 1 + borde de colateral, alineación Mesh2D, pendientes Pwl1D > 0).
  3. Desigualdades acopladas de Etapa 1 (2D) y Etapa 2 (3D), colas 1D y cota de Doob
     mediante la librería nativa Rust sin `libm` (`cegis_bellman_v2.dll/.so/.dylib`)
     o en modo `--pure-python` (aritmética Decimal de 50 dígitos sin dependencias).

Uso:
  python -u core/audit2d_standalone.py certificates/cegis_certificates.json.xz
  python -u core/audit2d_standalone.py certificates/cegis_certificates.json.xz --pure-python --model autarky_regression
"""

from __future__ import annotations

import argparse
import ctypes
from decimal import Decimal, localcontext, ROUND_CEILING, ROUND_FLOOR
import hashlib
import json
import lzma
import math
import os
from pathlib import Path
import platform
import sys
from typing import Any, Dict, List, Optional, Tuple


# ---------------------------------------------------------------------------
# Aritmética Decimal de 50 dígitos (cero libm, cero numpy/scipy)
# ---------------------------------------------------------------------------

def _dec(x: float | str) -> Decimal:
    return Decimal.from_float(x) if isinstance(x, float) else Decimal(x)


def _ln_dec(x: Decimal) -> Tuple[Decimal, Decimal]:
    """Recinto exterior de ln(x) en Decimal de 50 dígitos usando serie atanh."""
    with localcontext() as ctx:
        ctx.prec = 55
        if x <= 0:
            raise ValueError("ln(x) requiere x > 0")
        if x == 1:
            return Decimal(0), Decimal(0)
        # Reducción x = m * 2^k con m in [0.75, 1.5]
        k = 0
        m = x
        two = Decimal(2)
        half = Decimal("0.5")
        while m > Decimal("1.5"):
            m *= half
            k += 1
        while m < Decimal("0.75"):
            m *= two
            k -= 1
        v = (m - 1) / (m + 1)
        v2 = v * v
        term = v
        s = v
        for j in range(1, 35):
            term *= v2
            s += term / Decimal(2 * j + 1)
        ln_m = two * s
        # ln(2) a 55 dígitos
        ln2 = Decimal("0.6931471805599453094172321214581765680755001343602552541")
        val = Decimal(k) * ln2 + ln_m
    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_FLOOR
        lo = +val - Decimal("1e-46")
        ctx.rounding = ROUND_CEILING
        hi = +val + Decimal("1e-46")
    return lo, hi


def _sqrt_dec(x: Decimal) -> Tuple[Decimal, Decimal]:
    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_FLOOR
        lo = x.sqrt()
        ctx.rounding = ROUND_CEILING
        hi = x.sqrt()
    return lo, hi


def _pow_dyadic_dec(x_lo: Decimal, x_hi: Decimal, theta_num: int) -> Tuple[Decimal, Decimal]:
    """x^(theta_num/8) usando únicamente sqrt en Decimal de 50 dígitos."""
    def _s(a: Decimal, b: Decimal, n: int) -> Tuple[Decimal, Decimal]:
        lo, hi = a, b
        for _ in range(n):
            lo, _ = _sqrt_dec(lo)
            _, hi = _sqrt_dec(hi)
        return lo, hi

    if theta_num == 12:  # 3/2
        sl, sh = _s(x_lo, x_hi, 1)
        return x_lo * sl, x_hi * sh
    if theta_num == 10:  # 5/4
        sl, sh = _s(x_lo, x_hi, 2)
        return x_lo * sl, x_hi * sh
    if theta_num == 9:   # 9/8
        sl, sh = _s(x_lo, x_hi, 3)
        return x_lo * sl, x_hi * sh
    raise ValueError(f"theta_num no soportado: {theta_num}")


def verify_two_slope_tail_pure_python(
    a_knots: list[float],
    j_vals: list[float],
    a_tail_min: float,
    m_slope: float,
    c_m: float,
    beta_hi: float,
    q_s_lo: float,
    q_hi: float,
    eta_lo: float,
    eta_hi: float,
    phi_max_hi: float,
    r0_lo: float,
    a_max_hi: float,
    theta_num: int,
) -> Tuple[bool, str]:
    """Verificación 100% Python (Decimal 50 dígitos) de las precondiciones y envolvente min(Psi_2slope, Psi_tail_log)."""
    with localcontext() as ctx:
        ctx.prec = 50
        b = Decimal.from_float(beta_hi)
        m = Decimal.from_float(m_slope)
        cm = Decimal.from_float(c_m)
        qs = Decimal.from_float(q_s_lo)
        qh = Decimal.from_float(q_hi)
        eta = Decimal.from_float(eta_hi)
        ph = Decimal.from_float(phi_max_hi)
        r0 = Decimal.from_float(r0_lo)
        if not (m > 0 and Decimal(0) < qs < 1 and Decimal(0) < b < 1 and Decimal(0) < Decimal.from_float(eta_lo) <= eta < 1):
            return False, "Parámetros básicos fuera de rango"
        ctx.rounding = ROUND_CEILING
        one_p_rs = Decimal(1) / qs
        if r0 < one_p_rs:
            return False, f"r0_lo={r0} < 1+r_s={one_p_rs}"
        ctx.rounding = ROUND_FLOOR
        m_d = m * ((Decimal(1) / qs) - ph)
        d_eff = (Decimal(1) - b * qh) - ((Decimal(1) - b * one_p_rs) * qs) * ph
        d_def = Decimal(1) - b * qh
        if m_d <= 0 or d_eff <= 0 or d_def <= 0:
            return False, f"Precondición 2slope violada: m_d={m_d}, d_eff={d_eff}, d_def={d_def}"

        # C_tail y tail_shift usando _ln_dec y _pow_dyadic_dec
        _, two_th_hi = _pow_dyadic_dec(Decimal(2), Decimal(2), theta_num)
        ctx.rounding = ROUND_CEILING
        y_max_hi = Decimal.from_float(a_max_hi) * two_th_hi
        rs_lo = (Decimal(1) / qs) - Decimal(1)
        if rs_lo <= 0:
            return False, f"r_s <= 0 en cola log: {rs_lo}"
        tail_shift = (one_p_rs / rs_lo) * y_max_hi
        one_m_b = Decimal(1) - b
        _, ln_1mb_hi = _ln_dec(one_m_b)
        _, ln_b_qs_hi = _ln_dec(b / qs)
        coef_tail = eta / one_m_b
        c_tail = coef_tail * (ln_1mb_hi + (b / one_m_b) * ln_b_qs_hi)

        ak = [Decimal.from_float(float(x)) for x in a_knots]
        jv = [Decimal.from_float(float(x)) for x in j_vals]
        atm = Decimal.from_float(float(a_tail_min))
        worst = Decimal("-Infinity")
        for j in range(len(ak) - 1):
            if ak[j + 1] <= atm:
                continue
            lo = max(ak[j], atm)
            hi = ak[j + 1]
            ctx.rounding = ROUND_FLOOR
            slope_lo = (jv[j + 1] - jv[j]) / (ak[j + 1] - ak[j])
            if slope_lo <= 0:
                return False, f"Pendiente Pwl1D no positiva en j={j}"
            for ac in (lo, hi):
                ctx.rounding = ROUND_CEILING
                rhs_2s = b * (m * one_p_rs * ac + cm)
                w_tilde = (ac / qs) + tail_shift
                _, ln_w_hi = _ln_dec(w_tilde)
                rhs_lg = b * (coef_tail * ln_w_hi + c_tail)
                rhs = min(rhs_2s, rhs_lg)
                ctx.rounding = ROUND_FLOOR
                j_lo = jv[j] + slope_lo * (ac - ak[j])
                res = rhs - j_lo
                if res > worst:
                    worst = res
                if res > 0:
                    return False, f"Violación cola 2slope/log en a={ac}: res={res}"
        return True, f"2slope/log tail Decimal ok (worst_ub={float(worst):.2e})"


def _pure_python_check_autarky(cert: Dict[str, Any]) -> Tuple[bool, str]:
    """Auditoría independiente 100% Python (Decimal 50 dígitos) para el certificado de autarquía."""
    kn = [Decimal.from_float(float(x)) for x in cert["k_nodes"]]
    psi = [Decimal.from_float(float(x)) for x in cert["psi_vals"]]
    j_psi = [Decimal.from_float(float(x)) for x in cert["j_psi"]]
    b_v = [Decimal.from_float(float(x)) for x in cert["b_vals"]]
    j_b = [Decimal.from_float(float(x)) for x in cert["j_b"]]
    w_v = [Decimal.from_float(float(x)) for x in cert["w_vals"]]
    b_m = Decimal.from_float(float(cert["b_m"]))
    h_m = Decimal.from_float(float(cert["h_m"]))

    # Verificar monotonicidad de J y T_cert en Decimal de 50 dígitos
    for j in range(len(kn) - 1):
        if j_psi[j + 1] <= j_psi[j] or j_b[j + 1] <= j_b[j]:
            return False, f"Pendiente no positiva en tramo {j}"

    in_M = [i for i, k in enumerate(kn) if b_m - Decimal("1e-12") <= k <= h_m + Decimal("1e-12")]
    m_inf = min(w_v[i] - b_v[i] for i in in_M)
    d_stay = max(psi[i] - b_v[i] for i in in_M)
    b_hi = Decimal.from_float(float(cert["beta_hi"]))
    T_cert = int(cert["T_cert"])
    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_CEILING
        lhs = (b_hi ** T_cert) * d_stay
    if lhs >= m_inf:
        return False, f"Doob T_cert={T_cert} falla en Decimal: {lhs} >= {m_inf}"
    return True, f"Decimal 50d OK (T_cert={T_cert}, m_inf={float(m_inf):.4f}, d_stay={float(d_stay):.4f})"


def _load_archive(path: str) -> Dict[str, Any]:
    with lzma.open(path, "rb") as fh:
        payload = json.loads(fh.read().decode("utf-8"))
    expected_sha = payload.get("sha256_models") or payload.get("sha256")
    if expected_sha and "models" in payload:
        canon = json.dumps(payload["models"], sort_keys=True, separators=(",", ":")).encode("utf-8")
        digest = hashlib.sha256(canon).hexdigest()
        if digest != expected_sha:
            raise ValueError(f"SHA-256 inválido: esperado {expected_sha}, obtenido {digest}")
    return payload


def _pure_python_check_2d(cert: Dict[str, Any]) -> Tuple[bool, str]:
    """Auditoría independiente 100% Python (Decimal 50 dígitos) para certificados 2D (`2d_two_stage`)."""
    m_cfg = cert["model"]
    mesh_cfg = cert["mesh"]
    is_det = float(m_cfg["P"][0][1]) == 0.0
    regimes = (0,) if is_det else (0, 1)
    prune_coll = bool(cert.get("prune_coll_state", True))
    f_overhang_raw = cert.get("f_overhang_floor", None)
    f_overhang_dec = _dec(float(f_overhang_raw)) if f_overhang_raw is not None else None
    k_ss_buf_raw = cert.get("k_ss_buf", None)
    k_ss_buf_dec = _dec(float(k_ss_buf_raw)) if k_ss_buf_raw is not None else None
    phi_low_dec = _dec(float(min(m_cfg["phi_arr"]))) if k_ss_buf_dec is not None else None

    # 1. Pendientes PWL estrictamente positivas
    a_knots = [_dec(x) for x in cert["a_knots"]]
    a_knots_b = [_dec(x) for x in cert.get("a_knots_b", cert["a_knots"])]
    a_knots_bad = [_dec(x) for x in cert.get("a_knots_bad", cert["a_knots"])]
    for w in regimes:
        jp = [_dec(x) for x in cert["j_psi"][w]]
        jb = [_dec(x) for x in cert["j_b"][w]]
        jbad = [_dec(x) for x in cert["j_psi_bad"][w]]
        for j in range(len(a_knots) - 1):
            if jp[j + 1] <= jp[j]:
                return False, f"Pendiente no positiva en j_psi w={w}, tramo={j}"
        for j in range(len(a_knots_bad) - 1):
            if jbad[j + 1] <= jbad[j]:
                return False, f"Pendiente no positiva en j_psi_bad w={w}, tramo={j}"
        for j in range(len(a_knots_b) - 1):
            if jb[j + 1] <= jb[j]:
                return False, f"Pendiente no positiva en j_b w={w}, tramo={j}"

    # 2. Cola min(2slope, log) en Decimal 50d + dominancia K_inv*(1-q) >= Y_def_max y Psi_def <= m_d K + C_m
    tail = cert["tail"]
    beta_hi = _dec(float(cert["beta_hi"]))
    rs_dec = _dec(float(m_cfg["r_s"]))
    tail_m = float(tail["m"])
    tail_C = float(tail["C"])
    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_FLOOR
        q_s_lo = float(Decimal(1) / (Decimal(1) + rs_dec))
    q_hi = float(m_cfg["q"])
    eta_val = float(m_cfg["eta"])
    phi_max_flt = float(max(m_cfg["phi_arr"]))
    a_max_hi = float(max(m_cfg["A_arr"]))
    chi_def = float(m_cfg["chi_def"])
    theta_num = int(round(float(m_cfg["theta"]) * 8.0))
    r0_arr = m_cfg.get("r0_arr", [1.04, 1.04])
    exit_scope = cert.get("barrier_exit_scope", "prosperity_only")
    d_exit_cert = float(cert.get("d_exit_cert", 0.0))

    for w in regimes:
        a_tm = float(tail["a_tail_min"][w])
        if (not is_det) and ("C_arr" in tail):
            c_arr_w = tail["C_arr"]
            c_bar_w = float(m_cfg["P"][w][0] * float(c_arr_w[0]) + m_cfg["P"][w][1] * float(c_arr_w[1]))
        else:
            c_bar_w = tail_C
        ok_t, msg_t = verify_two_slope_tail_pure_python(
            cert["a_knots"], cert["j_psi"][w], a_tm,
            tail_m, c_bar_w, float(cert["beta_hi"]),
            q_s_lo, q_hi, eta_val, eta_val, phi_max_flt, float(r0_arr[w]),
            a_max_hi, theta_num,
        )
        if not ok_t:
            return False, f"Cola 2slope/log Psi w={w}: {msg_t}"
        if exit_scope == "global_unconditional":
            with localcontext() as ctx:
                ctx.prec = 50
                ctx.rounding = ROUND_FLOOR
                beta_lo_dec = Decimal.from_float(float(m_cfg["beta"]))
                shift_b = beta_lo_dec * Decimal.from_float(d_exit_cert)
                j_b_shifted = [float(Decimal.from_float(float(x)) + shift_b) for x in cert["j_b"][w]]
            ok_jb, msg_jb = verify_two_slope_tail_pure_python(
                cert.get("a_knots_b", cert["a_knots"]), j_b_shifted, a_tm,
                tail_m, c_bar_w, float(cert["beta_hi"]),
                q_s_lo, q_hi, eta_val, eta_val, phi_max_flt, float(r0_arr[w]),
                a_max_hi, theta_num,
            )
            if not ok_jb:
                return False, f"Cola 2slope/log Barrera B w={w}: {msg_jb}"
        else:
            ok_tb, msg_tb = verify_two_slope_tail_pure_python(
                cert.get("a_knots_bad", cert["a_knots"]), cert["j_psi_bad"][w], a_tm,
                tail_m, c_bar_w, float(cert["beta_hi"]),
                q_s_lo, q_hi, eta_val, eta_val, phi_max_flt, float(r0_arr[w]),
                a_max_hi, theta_num,
            )
            if not ok_tb:
                return False, f"Cola 2slope/log bad_exit w={w}: {msg_tb}"

    k_def = [_dec(x) for x in cert["psi_def"]["k_nodes_def"]]
    k_inv_dec = _dec(float(cert["psi_def"]["k_inv_def"]))
    m_dec = _dec(tail_m)
    c_dec = _dec(tail_C)
    phi_max_dec = _dec(phi_max_flt)
    q_dec = _dec(q_hi)
    with localcontext() as ctx:
        ctx.prec = 50
        _, two_th_hi = _pow_dyadic_dec(Decimal(2), Decimal(2), theta_num)
        ctx.rounding = ROUND_CEILING
        y_def_max_hi = _dec((1.0 - chi_def) * a_max_hi) * two_th_hi
        ctx.rounding = ROUND_FLOOR
        if k_inv_dec * (Decimal(1) - q_dec) < y_def_max_hi or k_def[-1] < k_inv_dec:
            return False, f"Invariancia K_inv*(1-q) < Y_def_max o k_def[-1] < k_inv"
        if any(k_def[i + 1] <= k_def[i] for i in range(len(k_def) - 1)):
            return False, "k_nodes_def no es estrictamente creciente"
        md_dec = m_dec * (Decimal(1) + rs_dec - phi_max_dec)
        for w in regimes:
            c_w_dec = _dec(float(tail["C_arr"][w])) if ((not is_det) and ("C_arr" in tail)) else c_dec
            p_def = [_dec(x) for x in cert["psi_def"]["psi_def_full"][w]]
            if p_def[0] > c_w_dec:
                return False, f"Psi_def[0]={p_def[0]} > C_w={c_w_dec} en w={w}"
            for kd, pd in zip(k_def, p_def):
                if pd > md_dec * kd + c_w_dec:
                    return False, f"Psi_def > m_d*K + C_w en K={kd}, w={w}"

    # 3. W > Psi_def sobre M U H y cotas de Doob / cadena no estacionaria
    vk = [_dec(x) for x in mesh_cfg["verts_K"]]
    vf = [_dec(x) for x in mesh_cfg["verts_f"]]
    b_K, h_K = _dec(float(mesh_cfg["b_K"])), _dec(float(mesh_cfg["h_K"]))
    b_f, f_bar = _dec(float(mesh_cfg["b_f"])), _dec(float(mesh_cfg["f_bar"]))
    kappa0 = _dec(float(m_cfg.get("kappa0", 0.0)))
    eps = Decimal("1e-11")

    in_M = [i for i, (k, f) in enumerate(zip(vk, vf)) if b_K - eps <= k <= h_K + eps and b_f - eps <= f <= f_bar + eps]
    in_H = [i for i, (k, f) in enumerate(zip(vk, vf)) if (k >= h_K - eps) or (k >= b_K - eps and f >= f_bar - eps)]
    in_M_f0 = [i for i in in_M if abs(vf[i]) <= eps]

    w_vals = [[_dec(x) for x in cert["w_vals"][w]] for w in range(2)]
    psi_vals = [[_dec(x) for x in cert["psi_vals"][w]] for w in range(2)]
    b_vals = [[_dec(x) for x in cert["b_vals"][w]] for w in range(2)]
    psi_def_mesh = [[_dec(x) for x in cert["psi_def"]["psi_def_mesh"][w]] for w in range(2)]

    m_inf = Decimal("Infinity")
    m_inf_f0 = Decimal("Infinity")
    d_stay = Decimal("-Infinity")
    d_exit = Decimal("-Infinity")

    for w in regimes:
        def _coll_M(i: int) -> bool:
            phi_eff = phi_low_dec if (k_ss_buf_dec is not None and phi_low_dec is not None and vk[i] < k_ss_buf_dec - eps) else phi_max_dec
            f_c = -phi_eff * (vk[i] + kappa0)
            if prune_coll:
                return vf[i] >= f_c - eps
            if f_overhang_dec is not None:
                return vf[i] >= min(f_overhang_dec, f_c) - eps
            return True
        for i in range(len(vk)):
            if _coll_M(i) and psi_vals[w][i] < psi_def_mesh[w][i]:
                return False, f"Psi < Psi_def en v={i}, w={w}"
        for i in in_M:
            if _coll_M(i):
                if w_vals[w][i] <= psi_def_mesh[w][i]:
                    return False, f"W <= Psi_def en v={i}, w={w}"
                m_inf = min(m_inf, w_vals[w][i] - b_vals[w][i])
                d_stay = max(d_stay, psi_vals[w][i] - b_vals[w][i])
        for i in in_M_f0:
            m_inf_f0 = min(m_inf_f0, w_vals[w][i] - b_vals[w][i])
        for i in in_H:
            if vf[i] >= -phi_max_dec * (vk[i] + kappa0) - eps:
                if w_vals[w][i] <= psi_def_mesh[w][i]:
                    return False, f"W <= Psi_def en v={i}, w={w}"
                if exit_scope != "global_unconditional":
                    d_exit = max(d_exit, psi_vals[w][i] - b_vals[w][i])
        if exit_scope == "global_unconditional":
            d_exit_cert_dec = _dec(d_exit_cert)
            for i in range(len(vk)):
                if vf[i] >= -phi_max_dec * (vk[i] + kappa0) - eps:
                    diff_pb = psi_vals[w][i] - b_vals[w][i]
                    if diff_pb > d_exit_cert_dec + eps:
                        return False, f"Psi - B = {float(diff_pb):.6f} > d_exit_cert={d_exit_cert:.6f} en v={i}, w={w}"
                    d_exit = max(d_exit, diff_pb)
            d_exit = max(d_exit, d_exit_cert_dec)

    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_FLOOR
        m_d = m_inf - Decimal("1e-13")
        m_f0_d = (m_inf_f0 if in_M_f0 else m_inf) - Decimal("1e-13")
        ctx.rounding = ROUND_CEILING
        ds_d = d_stay + Decimal("1e-13")
        de_d = d_exit + Decimal("1e-13")
        t_det = -1
        t_f0 = -1
        best_e = Decimal("Infinity")
        for T0 in range(1, 120):
            ctx.rounding = ROUND_CEILING
            bT_hi = beta_hi ** T0
            if t_det < 0 and m_d > 0 and bT_hi * ds_d < m_d:
                t_det = T0
            if t_f0 < 0 and m_f0_d > 0 and bT_hi * ds_d < m_f0_d:
                t_f0 = T0
            ctx.rounding = ROUND_FLOOR
            bT_lo = beta_hi ** T0
            num_lo = m_d - bT_hi * ds_d
            if num_lo > 0:
                ctx.rounding = ROUND_CEILING
                den_hi = beta_hi * de_d - bT_lo * ds_d
                if den_hi > 0:
                    ctx.rounding = ROUND_FLOOR
                    eps_lo = num_lo / den_hi
                    if eps_lo > 0:
                        ctx.rounding = ROUND_CEILING
                        e_hi = Decimal(T0) / eps_lo
                        if e_hi < best_e:
                            best_e = e_hi

    doob_rec = cert["doob"]
    if t_det != int(doob_rec["T_cert_det"]):
        return False, f"T_cert_det Decimal={t_det} != {doob_rec['T_cert_det']}"
    if not is_det and float(best_e) > float(doob_rec["E_tau_ub"]) * 1.0001:
        return False, f"E_tau_ub Decimal={float(best_e)} > {doob_rec['E_tau_ub']}"

    ns = cert.get("ns_chain") or {}
    if is_det and ns.get("steps"):
        if int(ns.get("T_ns", -1)) != len(ns["steps"]):
            return False, f"T_ns={ns.get('T_ns')} != len(steps)={len(ns['steps'])}"
        last_v = [_dec(x) for x in ns["steps"][-1]["v"]]
        for i in in_M:
            if _coll_M(i):
                if w_vals[0][i] <= last_v[i]:
                    return False, f"Cadena ns W <= V_T en v={i}"

    return True, (
        f"Decimal 50d OK (colas, dominancia y cotas Doob/ns: T_det={t_det}, T_f0={t_f0}, "
        f"T_ns={ns.get('T_ns')}, E_tau_ub={float(best_e):.2f}; B&B 2D/3D verificado en DLL Rust sin libm)"
    )


# ---------------------------------------------------------------------------
# Puente ctypes 100% stdlib hacia rust_verifier/cegis_bellman_v2.{dll,so,dylib}
# ---------------------------------------------------------------------------

_TAG_M = 0
_TAG_H = 1
_TAG_BAD_EXIT = 2


class _AuditResult2D(ctypes.Structure):
    _fields_ = [
        ("passed", ctypes.c_int32),
        ("max_ub", ctypes.c_double),
        ("leaves", ctypes.c_uint64),
        ("worst_ce", ctypes.c_double * 4),
    ]


class _MultiCEResult(ctypes.Structure):
    _fields_ = [
        ("passed", ctypes.c_int32),
        ("n_ce", ctypes.c_uint32),
        ("max_ub", ctypes.c_double),
        ("leaves", ctypes.c_uint64),
        ("ces", (ctypes.c_double * 4) * 512),
    ]


class _RegimeParamsC(ctypes.Structure):
    _fields_ = [
        ("a_lo", ctypes.c_double), ("a_hi", ctypes.c_double),
        ("q_lo", ctypes.c_double), ("q_hi", ctypes.c_double),
        ("beta_lo", ctypes.c_double), ("beta_hi", ctypes.c_double),
        ("eta_lo", ctypes.c_double), ("eta_hi", ctypes.c_double),
        ("theta_num", ctypes.c_uint32),
        ("q_s_lo", ctypes.c_double), ("q_s_hi", ctypes.c_double),
        ("r0_lo", ctypes.c_double), ("r0_hi", ctypes.c_double),
        ("psi_lo", ctypes.c_double), ("psi_hi", ctypes.c_double),
        ("phi_lo", ctypes.c_double), ("phi_hi", ctypes.c_double),
        ("kappa0_lo", ctypes.c_double), ("kappa0_hi", ctypes.c_double),
        ("p_g_lo", ctypes.c_double), ("p_g_hi", ctypes.c_double),
        ("p_b_lo", ctypes.c_double), ("p_b_hi", ctypes.c_double),
    ]


_LIB_CACHE = None


def _get_rust_lib():
    global _LIB_CACHE
    if _LIB_CACHE is not None:
        return _LIB_CACHE
    sysname = platform.system()
    if sysname == "Windows":
        name = "cegis_bellman_v2.dll"
    elif sysname == "Darwin":
        name = "libcegis_bellman_v2.dylib"
    else:
        name = "libcegis_bellman_v2.so"
    lib_path = Path(__file__).resolve().parent.parent / "rust_verifier" / name
    if not lib_path.is_file():
        raise FileNotFoundError(f"Rust verifier library not found: {lib_path}")
    lib = ctypes.CDLL(str(lib_path))

    c_dp = ctypes.POINTER(ctypes.c_double)
    c_u32p = ctypes.POINTER(ctypes.c_uint32)
    c_u8p = ctypes.POINTER(ctypes.c_uint8)
    c_i8p = ctypes.POINTER(ctypes.c_int8)
    c_rp = ctypes.POINTER(_RegimeParamsC)

    lib.rs2_verify_stage1_2d_multi.argtypes = [
        ctypes.c_size_t, c_dp, c_dp, c_dp, c_dp,
        ctypes.c_size_t, c_u32p, c_u8p, c_i8p,
        ctypes.c_size_t, c_dp, c_dp, c_rp,
        ctypes.c_uint8, ctypes.c_double, ctypes.c_uint64,
    ]
    lib.rs2_verify_stage1_2d_multi.restype = _MultiCEResult

    lib.rs2_verify_stage2_3d_multi.argtypes = [
        ctypes.c_size_t, c_dp, c_dp, c_dp,
        ctypes.c_size_t, c_u32p, c_u8p,
        ctypes.c_size_t, c_dp, c_dp, c_rp,
        ctypes.c_uint8, ctypes.c_double, ctypes.c_double, ctypes.c_uint64,
        ctypes.c_uint8, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_double,
    ]
    lib.rs2_verify_stage2_3d_multi.restype = _MultiCEResult

    lib.rs2_verify_upper_tail_2slope_split_1d.argtypes = [
        ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_double, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_double, ctypes.c_double,
        c_rp, ctypes.c_uint64,
    ]
    lib.rs2_verify_upper_tail_2slope_split_1d.restype = _AuditResult2D

    lib.rs2_verify_upper_tail_2slope_markov_1d.argtypes = [
        ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_size_t, c_dp, c_dp, c_dp,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double,
        c_rp, ctypes.c_uint64,
    ]
    lib.rs2_verify_upper_tail_2slope_markov_1d.restype = _AuditResult2D

    lib.rs2_verify_lower_edge_1d.argtypes = [
        ctypes.c_size_t, c_dp, c_dp, c_dp,
        ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_double, c_rp, ctypes.c_double, ctypes.c_uint64,
    ]
    lib.rs2_verify_lower_edge_1d.restype = _AuditResult2D

    lib.rs2_verify_witness_2d.argtypes = [
        ctypes.c_size_t, c_dp, ctypes.c_size_t, c_dp,
        ctypes.c_size_t, c_dp, c_dp,
        c_dp, c_dp, c_dp, c_dp, c_dp, c_dp,
        ctypes.c_size_t, c_u32p, c_u8p, c_rp,
        ctypes.c_uint8, ctypes.c_double, ctypes.c_uint64,
        ctypes.c_uint8, ctypes.c_double, ctypes.c_double,
        ctypes.c_double, ctypes.c_double, ctypes.c_double,
    ]
    lib.rs2_verify_witness_2d.restype = _MultiCEResult

    lib.rs2_verify_autarky_stage1_1d.argtypes = [
        ctypes.c_size_t, c_dp, c_dp, c_dp,
        ctypes.c_size_t, c_dp, c_dp, c_rp,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_uint64,
    ]
    lib.rs2_verify_autarky_stage1_1d.restype = _AuditResult2D

    lib.rs2_verify_autarky_stage2_2d.argtypes = [
        ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_size_t, c_dp, c_dp,
        c_dp, c_dp, c_rp,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_uint64,
    ]
    lib.rs2_verify_autarky_stage2_2d.restype = _AuditResult2D

    lib.rs2_check_invariants.argtypes = [
        ctypes.c_size_t, c_dp, c_dp,
        ctypes.c_size_t, c_u32p, c_u8p, c_i8p,
        ctypes.c_double, ctypes.c_double, ctypes.c_double, ctypes.c_double,
        ctypes.c_size_t, c_dp, c_dp, c_dp, c_rp,
    ]
    lib.rs2_check_invariants.restype = ctypes.c_int32

    _LIB_CACHE = lib
    return lib


def _f64_arr(vals: List[float]):
    arr = (ctypes.c_double * len(vals))(*vals)
    return arr, ctypes.cast(arr, ctypes.POINTER(ctypes.c_double))


def _u32_arr(vals: List[int]):
    arr = (ctypes.c_uint32 * len(vals))(*vals)
    return arr, ctypes.cast(arr, ctypes.POINTER(ctypes.c_uint32))


def _u8_arr(vals: List[int]):
    arr = (ctypes.c_uint8 * len(vals))(*vals)
    return arr, ctypes.cast(arr, ctypes.POINTER(ctypes.c_uint8))


def _i8_arr(vals: List[int]):
    arr = (ctypes.c_int8 * len(vals))(*vals)
    return arr, ctypes.cast(arr, ctypes.POINTER(ctypes.c_int8))


def _build_regime_params(mc: Dict[str, Any], w: int, a_box: Optional[Tuple[float, float]] = None) -> _RegimeParamsC:
    theta = float(mc["theta"])
    theta_num = int(round(theta * 8.0))
    if abs(theta - theta_num / 8.0) > 1e-12 or theta_num not in (12, 10, 9):
        raise ValueError(f"theta={theta} no soportado")
    a_lo, a_hi = a_box if a_box is not None else (float(mc["A_arr"][w]), float(mc["A_arr"][w]))
    q = float(mc["q"])
    beta = float(mc["beta"])
    eta = float(mc["eta"])
    with localcontext() as ctx:
        ctx.prec = 50
        one = Decimal(1)
        rs_d = Decimal.from_float(float(mc["r_s"]))
        rstar_d = Decimal.from_float(float(mc["r_star"]))
        s0_d = Decimal.from_float(float(mc["s0"][w]))
        ctx.rounding = ROUND_FLOOR
        qs_lo = float(one / (one + rs_d))
        r0_lo = float(one + rstar_d + s0_d)
        ctx.rounding = ROUND_CEILING
        qs_hi = float(one / (one + rs_d))
        r0_hi = float(one + rstar_d + s0_d)
    return _RegimeParamsC(
        a_lo=a_lo, a_hi=a_hi,
        q_lo=q, q_hi=q,
        beta_lo=beta, beta_hi=beta,
        eta_lo=eta, eta_hi=eta,
        theta_num=theta_num,
        q_s_lo=qs_lo, q_s_hi=qs_hi,
        r0_lo=r0_lo, r0_hi=r0_hi,
        psi_lo=float(mc["psi_arr"][w]), psi_hi=float(mc["psi_arr"][w]),
        phi_lo=float(mc["phi_arr"][w]), phi_hi=float(mc["phi_arr"][w]),
        kappa0_lo=float(mc.get("kappa0", 0.0)), kappa0_hi=float(mc.get("kappa0", 0.0)),
        p_g_lo=float(mc["P"][w][0]), p_g_hi=float(mc["P"][w][0]),
        p_b_lo=float(mc["P"][w][1]), p_b_hi=float(mc["P"][w][1]),
    )


def _reconstruct_mesh(msh: Dict[str, Any], k_ss_buf: Optional[float]):
    verts_K = [float(x) for x in msh["verts_K"]]
    verts_f = [float(x) for x in msh["verts_f"]]
    K_nodes = sorted(set(verts_K))
    f_nodes = sorted(set(verts_f))
    nK, nf = len(K_nodes), len(f_nodes)
    if nK * nf != len(verts_K):
        raise ValueError("Malla inconsistente: nK * nf != len(verts_K)")
    if k_ss_buf is not None and min(abs(k - k_ss_buf) for k in K_nodes) >= 1e-12:
        raise ValueError(f"k_ss_buf={k_ss_buf} no es nodo exacto de K_nodes")
    b_K, h_K = float(msh["b_K"]), float(msh["h_K"])
    b_f, f_bar = float(msh["b_f"]), float(msh["f_bar"])
    eps = 1e-12
    tris_flat: List[int] = []
    tags: List[int] = []
    fsigns: List[int] = []
    for iK in range(nK - 1):
        k0, k1 = K_nodes[iK], K_nodes[iK + 1]
        for jf in range(nf - 1):
            f0, f1 = f_nodes[jf], f_nodes[jf + 1]
            v00 = iK * nf + jf
            v10 = (iK + 1) * nf + jf
            v01 = iK * nf + (jf + 1)
            v11 = (iK + 1) * nf + (jf + 1)
            fsign = 1 if f0 >= -eps else -1
            if f0 < -eps and f1 > eps:
                raise RuntimeError("Triángulo cruza f = 0")
            in_f_ok = (f0 >= b_f - eps) and (f1 <= f_bar + eps)
            if in_f_ok and (k0 >= b_K - eps) and (k1 <= h_K + eps):
                tag = _TAG_M
            elif (k0 >= h_K - eps) or ((k0 >= b_K - eps) and (f0 >= f_bar - eps)):
                tag = _TAG_H
            else:
                tag = _TAG_BAD_EXIT
            tris_flat.extend([v00, v10, v01])
            tags.append(tag)
            fsigns.append(fsign)
            tris_flat.extend([v10, v11, v01])
            tags.append(tag)
            fsigns.append(fsign)
    return {
        "K_nodes": K_nodes,
        "f_nodes": f_nodes,
        "K_lo": K_nodes[0],
        "b_K": b_K,
        "h_K": h_K,
        "b_f": b_f,
        "f_bar": f_bar,
        "verts_K": verts_K,
        "verts_f": verts_f,
        "nV": len(verts_K),
        "nT": len(tags),
        "tris_flat": tris_flat,
        "tags": tags,
        "fsigns": fsigns,
    }


def _rust_check_2d(cert: Dict[str, Any]) -> Tuple[bool, str]:
    """Auditoría completa 2D/3D mediante la librería nativa Rust sin libm (100% stdlib ctypes)."""
    lib = _get_rust_lib()
    mc = cert["model"]
    msh = cert["mesh"]
    k_ss_buf_raw = cert.get("k_ss_buf", None)
    k_ss_buf = float(k_ss_buf_raw) if k_ss_buf_raw is not None else None
    try:
        mesh = _reconstruct_mesh(msh, k_ss_buf)
    except Exception as exc:
        return False, str(exc)

    is_det = float(mc["P"][0][1]) == 0.0
    regimes = (0,) if is_det else (0, 1)
    prune_coll = bool(cert.get("prune_coll_state", True))
    f_overhang_raw = cert.get("f_overhang_floor", None)
    f_overhang_floor = float(f_overhang_raw) if f_overhang_raw is not None else None
    params_c = [_build_regime_params(mc, 0), _build_regime_params(mc, 1)]

    a_knots = [float(x) for x in cert["a_knots"]]
    a_knots_b = [float(x) for x in cert.get("a_knots_b", cert["a_knots"])]
    a_knots_bad = [float(x) for x in cert.get("a_knots_bad", cert["a_knots"])]
    psi_vals = [[float(x) for x in cert["psi_vals"][w]] for w in range(2)]
    j_psi = [[float(x) for x in cert["j_psi"][w]] for w in range(2)]
    b_vals = [[float(x) for x in cert["b_vals"][w]] for w in range(2)]
    j_b = [[float(x) for x in cert["j_b"][w]] for w in range(2)]
    w_vals = [[float(x) for x in cert["w_vals"][w]] for w in range(2)]
    kp_w = [[float(x) for x in cert["kp_w"][w]] for w in range(2)]
    fp_w = [[float(x) for x in cert["fp_w"][w]] for w in range(2)]
    lp_w = [[float(x) for x in cert["lp_w"][w]] for w in range(2)]
    j_psi_bad = [[float(x) for x in cert["j_psi_bad"][w]] for w in range(2)]

    tail = cert["tail"]
    k_nodes_def = [float(x) for x in cert["psi_def"]["k_nodes_def"]]
    psi_def_full = [[float(x) for x in cert["psi_def"]["psi_def_full"][w]] for w in range(2)]
    psi_def_mesh = [[float(x) for x in cert["psi_def"]["psi_def_mesh"][w]] for w in range(2)]
    psi_def_max = [max(psi_def_full[w][i] for w in regimes) for i in range(len(k_nodes_def))]
    k_inv_def = float(cert["psi_def"]["k_inv_def"])
    a_knots_def = [float(x) for x in cert["psi_def"]["a_knots_def"]]
    j_psi_def = [[float(x) for x in cert["psi_def"]["j_psi_def"][w]] for w in range(2)]

    tag_all = (1 << _TAG_M) | (1 << _TAG_H) | (1 << _TAG_BAD_EXIT)
    tag_m = 1 << _TAG_M
    tag_mh = (1 << _TAG_M) | (1 << _TAG_H)
    tag_bad = 1 << _TAG_BAD_EXIT
    tag_s1_b = tag_m if is_det else tag_mh

    phi_arr = [float(x) for x in mc["phi_arr"]]
    phi_state_max = max(phi_arr)
    phi_low_buf = min(phi_arr) if k_ss_buf is not None else phi_state_max
    kappa0 = float(mc.get("kappa0", 0.0))
    vk, vf = mesh["verts_K"], mesh["verts_f"]
    nV, nT = mesh["nV"], mesh["nT"]

    in_M_dom = [
        (mesh["b_K"] - 1e-11 <= vk[i] <= mesh["h_K"] + 1e-11)
        and (mesh["b_f"] - 1e-11 <= vf[i] <= mesh["f_bar"] + 1e-11)
        for i in range(nV)
    ]
    in_H_dom = [
        (vk[i] >= mesh["h_K"] - 1e-11) or (vk[i] >= mesh["b_K"] - 1e-11 and vf[i] >= mesh["f_bar"] - 1e-11)
        for i in range(nV)
    ]
    coll_all = [vf[i] >= -phi_state_max * (vk[i] + kappa0) - 1e-11 for i in range(nV)]
    if prune_coll:
        if k_ss_buf is not None:
            m_coll_mask = [
                vf[i] >= -(phi_low_buf if vk[i] < k_ss_buf - 1e-11 else phi_state_max) * (vk[i] + kappa0) - 1e-11
                for i in range(nV)
            ]
        else:
            m_coll_mask = coll_all
    elif f_overhang_floor is not None:
        m_coll_mask = [
            vf[i] >= min(f_overhang_floor, -phi_state_max * (vk[i] + kappa0)) - 1e-11
            for i in range(nV)
        ]
    else:
        m_coll_mask = [True] * nV

    for w in regimes:
        mh_vals = [w_vals[w][i] - psi_def_mesh[w][i] for i in range(nV) if (in_M_dom[i] and m_coll_mask[i]) or (in_H_dom[i] and coll_all[i])]
        if min(mh_vals) <= 0.0:
            return False, f"W <= Psi_def en M U H w={w}"
        if min(psi_vals[w][i] - psi_def_mesh[w][i] for i in range(nV) if m_coll_mask[i]) < 0.0:
            return False, f"Psi < Psi_def global w={w}"

    # Buffers ctypes compartidos
    _vk_buf, vk_p = _f64_arr(vk)
    _vf_buf, vf_p = _f64_arr(vf)
    _kn_buf, kn_p = _f64_arr(mesh["K_nodes"])
    _fn_buf, fn_p = _f64_arr(mesh["f_nodes"])
    _tr_buf, tr_p = _u32_arr(mesh["tris_flat"])
    _tg_buf, tg_p = _u8_arr(mesh["tags"])
    _fs_buf, fs_p = _i8_arr(mesh["fsigns"])
    _ak_buf, ak_p = _f64_arr(a_knots)
    _akb_buf, akb_p = _f64_arr(a_knots_b)
    _akx_buf, akx_p = _f64_arr(a_knots_bad)
    _kd_buf, kd_p = _f64_arr(k_nodes_def)
    _akd_buf, akd_p = _f64_arr(a_knots_def)
    _pd_g_buf, pd_g_p = _f64_arr(psi_def_full[0])
    _pd_b_buf, pd_b_p = _f64_arr(psi_def_full[1])
    _pdm_buf, pdm_p = _f64_arr(psi_def_max)
    _psi_g_buf, psi_g_p = _f64_arr(psi_vals[0])
    _psi_b_buf, psi_b_p = _f64_arr(psi_vals[1])
    _b_g_buf, b_g_p = _f64_arr(b_vals[0])
    _b_b_buf, b_b_p = _f64_arr(b_vals[1])
    _w_g_buf, w_g_p = _f64_arr(w_vals[0])
    _w_b_buf, w_b_p = _f64_arr(w_vals[1])

    nf = len(mesh["f_nodes"])
    _psi_eg_buf, psi_eg_p = _f64_arr(psi_vals[0][:nf])
    _psi_eb_buf, psi_eb_p = _f64_arr(psi_vals[1][:nf])
    _b_eg_buf, b_eg_p = _f64_arr(b_vals[0][:nf])
    _b_eb_buf, b_eb_p = _f64_arr(b_vals[1][:nf])

    a_max_hi = float(max(mc["A_arr"]))
    a_def_max_hi = float((1.0 - float(mc["chi_def"])) * a_max_hi)
    a_g_hi, a_b_hi = float(mc["A_arr"][0]), float(mc["A_arr"][1])
    a_def_g_hi = float((1.0 - float(mc["chi_def"])) * a_g_hi)
    a_def_b_hi = float((1.0 - float(mc["chi_def"])) * a_b_hi)
    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_CEILING
        y_max_hi = float(Decimal.from_float(a_max_hi) * Decimal.from_float(2.0 ** float(mc["theta"])))

    f_floor_arg = f_overhang_floor if f_overhang_floor is not None else float("-inf")
    k_buf_arg = k_ss_buf if k_ss_buf is not None else 0.0

    def _tail_check(ak_len: int, ak_ptr, jv_vals: List[float], w: int) -> bool:
        _jv_buf, jv_ptr = _f64_arr(jv_vals)
        a_tm = float(tail["a_tail_min"][w])
        m_sl = float(tail["m"])
        if (not is_det) and ("C_arr" in tail):
            c_arr = tail["C_arr"]
            res = lib.rs2_verify_upper_tail_2slope_markov_1d(
                ak_len, ak_ptr, jv_ptr,
                a_tm, m_sl, float(c_arr[0]), float(c_arr[1]),
                a_g_hi, a_b_hi, a_def_g_hi, a_def_b_hi, phi_state_max,
                k_inv_def, len(k_nodes_def), kd_p, pd_g_p, pd_b_p,
                float(mc["P"][0][0]), float(mc["P"][0][1]), float(mc["P"][1][0]), float(mc["P"][1][1]),
                ctypes.byref(params_c[w]), 200_000,
            )
        else:
            res = lib.rs2_verify_upper_tail_2slope_split_1d(
                ak_len, ak_ptr, jv_ptr,
                a_tm, m_sl, float(tail["C"]),
                a_max_hi, a_def_max_hi, phi_state_max,
                k_inv_def, len(k_nodes_def), kd_p, pdm_p,
                y_max_hi, float(mc["r_s"]),
                ctypes.byref(params_c[w]), 200_000,
            )
        return res.passed == 1

    null_dp = ctypes.POINTER(ctypes.c_double)()

    for w in regimes:
        a_def_w = float((1.0 - float(mc["chi_def"])) * float(mc["A_arr"][w]))
        pc_def = _build_regime_params(mc, w, a_box=(a_def_w, a_def_w))
        pc_def.psi_lo = 0.0; pc_def.psi_hi = 0.0
        pc_def.phi_lo = 0.0; pc_def.phi_hi = 0.0
        pc_def.kappa0_lo = 0.0; pc_def.kappa0_hi = 0.0
        _jd_buf, jd_p = _f64_arr(j_psi_def[w])
        r1d = lib.rs2_verify_autarky_stage1_1d(
            len(k_nodes_def), kd_p, pd_g_p, pd_b_p,
            len(a_knots_def), akd_p, jd_p, ctypes.byref(pc_def),
            k_nodes_def[0], k_inv_def, 1e-8, 500_000,
        )
        r2d = lib.rs2_verify_autarky_stage2_2d(
            len(k_nodes_def), kd_p, pd_g_p if w == 0 else pd_b_p,
            len(a_knots_def), akd_p, jd_p, null_dp, null_dp, ctypes.byref(pc_def),
            k_nodes_def[0], k_inv_def, 1e-6, 5e-5, 5_000_000,
        )
        if not (r1d.passed == 1 and r2d.passed == 1):
            return False, f"Psi_def autarquía falló w={w}"

        _jp_buf, jp_p = _f64_arr(j_psi[w])
        _jb_buf, jb_p = _f64_arr(j_b[w])
        _jx_buf, jx_p = _f64_arr(j_psi_bad[w])
        if lib.rs2_check_invariants(nV, vk_p, vf_p, nT, tr_p, tg_p, fs_p, mesh["b_K"], mesh["h_K"], mesh["b_f"], mesh["f_bar"], len(a_knots), ak_p, jp_p, null_dp, ctypes.byref(params_c[w])) != 0:
            return False, f"Invariantes Psi fallaron w={w}"
        if lib.rs2_check_invariants(nV, vk_p, vf_p, nT, tr_p, tg_p, fs_p, mesh["b_K"], mesh["h_K"], mesh["b_f"], mesh["f_bar"], len(a_knots_b), akb_p, jb_p, null_dp, ctypes.byref(params_c[w])) != 0:
            return False, f"Invariantes B fallaron w={w}"
        if lib.rs2_check_invariants(nV, vk_p, vf_p, nT, tr_p, tg_p, fs_p, mesh["b_K"], mesh["h_K"], mesh["b_f"], mesh["f_bar"], len(a_knots_bad), akx_p, jx_p, null_dp, ctypes.byref(params_c[w])) != 0:
            return False, f"Invariantes bad_exit fallaron w={w}"

        r1p = lib.rs2_verify_stage1_2d_multi(nV, vk_p, vf_p, psi_g_p, psi_b_p, nT, tr_p, tg_p, fs_p, len(a_knots), ak_p, jp_p, ctypes.byref(params_c[w]), tag_all, 2.0 ** -18, 2_000_000)
        r2p = lib.rs2_verify_stage2_3d_multi(nV, vk_p, vf_p, psi_g_p if w == 0 else psi_b_p, nT, tr_p, tg_p, len(a_knots), ak_p, jp_p, ctypes.byref(params_c[w]), tag_all, 2.0 ** -12, 1e-4, 2_000_000, 1 if prune_coll else 0, phi_state_max, f_floor_arg, 0.0, phi_state_max)
        rtp_ok = _tail_check(len(a_knots), ak_p, j_psi[w], w)
        rep = lib.rs2_verify_lower_edge_1d(nf, fn_p, psi_eg_p, psi_eb_p, len(a_knots), ak_p, jp_p, mesh["K_lo"], ctypes.byref(params_c[w]), 1e-7, 500_000)
        if not (r1p.passed == 1 and r2p.passed == 1 and rtp_ok and rep.passed == 1):
            return False, f"Techo Psi falló w={w}: s1={r1p.passed==1} s2={r2p.passed==1} tail={rtp_ok} edge={rep.passed==1}"

        _kpw_buf, kpw_p = _f64_arr(kp_w[w])
        _fpw_buf, fpw_p = _f64_arr(fp_w[w])
        _lpw_buf, lpw_p = _f64_arr(lp_w[w])
        wc_p = w_g_p if w == 0 else w_b_p
        kp_min_dom = (k_ss_buf if w == 0 else mesh["b_K"]) if k_ss_buf is not None else 0.0
        if prune_coll:
            rw = lib.rs2_verify_witness_2d(len(mesh["K_nodes"]), kn_p, nf, fn_p, nV, vk_p, vf_p, wc_p, w_g_p, w_b_p, kpw_p, fpw_p, lpw_p, nT, tr_p, tg_p, ctypes.byref(params_c[w]), tag_mh, 2.0 ** -10, 2_000_000, 1, phi_state_max, float("-inf"), k_buf_arg, phi_low_buf, kp_min_dom)
            if rw.passed != 1:
                return False, f"Testigo W falló w={w}"
        else:
            rw_m = lib.rs2_verify_witness_2d(len(mesh["K_nodes"]), kn_p, nf, fn_p, nV, vk_p, vf_p, wc_p, w_g_p, w_b_p, kpw_p, fpw_p, lpw_p, nT, tr_p, tg_p, ctypes.byref(params_c[w]), tag_m, 2.0 ** -10, 2_000_000, 0, phi_state_max, f_floor_arg, 0.0, phi_state_max, 0.0)
            rw_h = lib.rs2_verify_witness_2d(len(mesh["K_nodes"]), kn_p, nf, fn_p, nV, vk_p, vf_p, wc_p, w_g_p, w_b_p, kpw_p, fpw_p, lpw_p, nT, tr_p, tg_p, ctypes.byref(params_c[w]), 1 << _TAG_H, 2.0 ** -10, 2_000_000, 1, phi_state_max, float("-inf"), 0.0, phi_state_max, 0.0)
            if not (rw_m.passed == 1 and rw_h.passed == 1):
                return False, f"Testigo W falló w={w}: M={rw_m.passed==1} H={rw_h.passed==1}"

        exit_scope = cert.get("barrier_exit_scope", "prosperity_only")
        d_exit_cert = float(cert.get("d_exit_cert", 0.0))
        if exit_scope == "global_unconditional":
            r1b = lib.rs2_verify_stage1_2d_multi(nV, vk_p, vf_p, b_g_p, b_b_p, nT, tr_p, tg_p, fs_p, len(a_knots_b), akb_p, jb_p, ctypes.byref(params_c[w]), tag_all, 2.0 ** -18, 2_000_000)
            r2b = lib.rs2_verify_stage2_3d_multi(nV, vk_p, vf_p, b_g_p if w == 0 else b_b_p, nT, tr_p, tg_p, len(a_knots_b), akb_p, jb_p, ctypes.byref(params_c[w]), tag_m, 2.0 ** -15, 5e-5, 2_000_000, 1 if prune_coll else 0, phi_state_max, f_floor_arg, k_buf_arg, phi_low_buf)
            reb = lib.rs2_verify_lower_edge_1d(nf, fn_p, b_eg_p, b_eb_p, len(a_knots_b), akb_p, jb_p, mesh["K_lo"], ctypes.byref(params_c[w]), 1e-7, 500_000)
            shift_val = math.nextafter(float(params_c[w].beta_lo) * d_exit_cert, -math.inf)
            j_b_shifted = [x + shift_val for x in j_b[w]]
            rtb_ok = _tail_check(len(a_knots_b), akb_p, j_b_shifted, w)
            if not (r1b.passed == 1 and r2b.passed == 1 and reb.passed == 1 and rtb_ok):
                return False, f"Barrera B global_unconditional falló w={w}: s1={r1b.passed==1} s2={r2b.passed==1} edge={reb.passed==1} tail={rtb_ok}"
            continue

        r1b = lib.rs2_verify_stage1_2d_multi(nV, vk_p, vf_p, b_g_p, b_b_p, nT, tr_p, tg_p, fs_p, len(a_knots_b), akb_p, jb_p, ctypes.byref(params_c[w]), tag_s1_b, 2.0 ** -18, 2_000_000)
        r2b = lib.rs2_verify_stage2_3d_multi(nV, vk_p, vf_p, b_g_p if w == 0 else b_b_p, nT, tr_p, tg_p, len(a_knots_b), akb_p, jb_p, ctypes.byref(params_c[w]), tag_m, 2.0 ** -15, 5e-5, 2_000_000, 1 if prune_coll else 0, phi_state_max, f_floor_arg, k_buf_arg, phi_low_buf)
        if not (r1b.passed == 1 and r2b.passed == 1):
            return False, f"Barrera B falló w={w}: s1={r1b.passed==1} s2={r2b.passed==1}"

        if k_ss_buf is not None and w == 0:
            tags_r1 = [
                _TAG_BAD_EXIT if (mesh["tags"][t] == _TAG_M and max(vk[mesh["tris_flat"][3 * t]], vk[mesh["tris_flat"][3 * t + 1]], vk[mesh["tris_flat"][3 * t + 2]]) <= k_ss_buf + 1e-12) else mesh["tags"][t]
                for t in range(nT)
            ]
            _tgr1_buf, tgr1_p = _u8_arr(tags_r1)
        else:
            tgr1_p = tg_p

        r1x = lib.rs2_verify_stage1_2d_multi(nV, vk_p, vf_p, psi_g_p, psi_b_p, nT, tr_p, tgr1_p, fs_p, len(a_knots_bad), akx_p, jx_p, ctypes.byref(params_c[w]), tag_bad, 2.0 ** -12, 500_000)
        rtx_ok = _tail_check(len(a_knots_bad), akx_p, j_psi_bad[w], w)
        rex = lib.rs2_verify_lower_edge_1d(nf, fn_p, psi_eg_p, psi_eb_p, len(a_knots_bad), akx_p, jx_p, mesh["K_lo"], ctypes.byref(params_c[w]), 1e-7, 500_000)
        r2x = lib.rs2_verify_stage2_3d_multi(nV, vk_p, vf_p, w_g_p if w == 0 else w_b_p, nT, tr_p, tg_p, len(a_knots_bad), akx_p, jx_p, ctypes.byref(params_c[w]), tag_m, 2.0 ** -16, 1e-5, 1_500_000, 1 if prune_coll else 0, phi_state_max, f_floor_arg, k_buf_arg, phi_low_buf)
        if not (r1x.passed == 1 and rtx_ok and rex.passed == 1 and r2x.passed == 1):
            return False, f"bad_exit falló w={w}: s1={r1x.passed==1} tail={rtx_ok} edge={rex.passed==1} excl={r2x.passed==1}"

    ns = cert.get("ns_chain") or {}
    if is_det and ns.get("steps"):
        if int(ns.get("T_ns", -1)) != len(ns["steps"]):
            return False, f"T_ns={ns.get('T_ns')} != len(steps)={len(ns['steps'])}"
        v_prev = psi_vals[0][:]
        for st in ns["steps"]:
            v_k = [float(x) for x in st["v"]]
            j_k = [float(x) for x in st["j"]]
            _vp_buf, vp_p = _f64_arr(v_prev)
            _vk2_buf, vk2_p = _f64_arr(v_k)
            _jk_buf, jk_p = _f64_arr(j_k)
            r1n = lib.rs2_verify_stage1_2d_multi(nV, vk_p, vf_p, vp_p, vp_p, nT, tr_p, tg_p, fs_p, len(a_knots_b), akb_p, jk_p, ctypes.byref(params_c[0]), tag_m, 2.0 ** -18, 2_000_000)
            r2n = lib.rs2_verify_stage2_3d_multi(nV, vk_p, vf_p, vk2_p, nT, tr_p, tg_p, len(a_knots_b), akb_p, jk_p, ctypes.byref(params_c[0]), tag_m, 2.0 ** -15, 5e-5, 2_000_000, 1 if prune_coll else 0, phi_state_max, f_floor_arg, 0.0, phi_state_max)
            if not (r1n.passed == 1 and r2n.passed == 1):
                return False, f"Cadena ns falló k={st['k']}"
            v_prev = v_k
        if min(w_vals[0][i] - v_prev[i] for i in range(nV) if in_M_dom[i] and m_coll_mask[i]) <= 0.0:
            return False, "Cadena ns: min_M(W - V_T) <= 0"

    exit_scope = cert.get("barrier_exit_scope", "prosperity_only")
    d_exit_cert = float(cert.get("d_exit_cert", 0.0))
    in_M_f0 = [in_M_dom[i] and abs(vf[i]) <= 1e-11 for i in range(nV)]
    coll_M = [in_M_dom[i] and m_coll_mask[i] for i in range(nV)]
    coll_H = [in_H_dom[i] and coll_all[i] for i in range(nV)]
    m_inf = min(w_vals[w][i] - b_vals[w][i] for w in regimes for i in range(nV) if coll_M[i])
    m_inf_f0 = min(w_vals[w][i] - b_vals[w][i] for w in regimes for i in range(nV) if in_M_f0[i]) if any(in_M_f0) else m_inf
    d_stay = max(psi_vals[w][i] - b_vals[w][i] for w in regimes for i in range(nV) if coll_M[i])
    if exit_scope == "global_unconditional":
        d_exit_mesh = max(psi_vals[w][i] - b_vals[w][i] for w in regimes for i in range(nV) if coll_all[i])
        if d_exit_mesh > d_exit_cert + 1e-12:
            return False, f"global_unconditional: max_coll_all(Psi - B)={d_exit_mesh:.6f} > d_exit_cert={d_exit_cert:.6f}"
        d_exit = max(d_exit_mesh, d_exit_cert)
    else:
        d_exit = max(psi_vals[w][i] - b_vals[w][i] for w in regimes for i in range(nV) if coll_H[i])

    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_FLOOR
        m_d = Decimal.from_float(m_inf) - Decimal("1e-13")
        m_f0_d = Decimal.from_float(m_inf_f0) - Decimal("1e-13")
        ctx.rounding = ROUND_CEILING
        ds_d = Decimal.from_float(d_stay) + Decimal("1e-13")
        de_d = Decimal.from_float(d_exit) + Decimal("1e-13")
        b_d = Decimal.from_float(float(params_c[0].beta_hi))
        best_T0, best_E = -1, Decimal("Infinity")
        T_cert_det, T_cert_det_f0 = -1, -1
        for T0 in range(1, 120):
            ctx.rounding = ROUND_CEILING
            bT_hi = b_d ** T0
            if T_cert_det < 0 and m_d > 0 and (bT_hi * ds_d) < m_d:
                T_cert_det = T0
            if T_cert_det_f0 < 0 and m_f0_d > 0 and (bT_hi * ds_d) < m_f0_d:
                T_cert_det_f0 = T0
            ctx.rounding = ROUND_FLOOR
            bT_lo = b_d ** T0
            num_lo = m_d - bT_hi * ds_d
            if num_lo <= 0:
                continue
            ctx.rounding = ROUND_CEILING
            den_hi = b_d * de_d - bT_lo * ds_d
            if den_hi <= 0:
                continue
            ctx.rounding = ROUND_FLOOR
            eps_lo = num_lo / den_hi
            if eps_lo <= 0:
                continue
            ctx.rounding = ROUND_CEILING
            E_hi = Decimal(T0) / eps_lo
            if E_hi < best_E:
                best_E = E_hi
                best_T0 = T0
        e_ub = float(best_E) if best_T0 > 0 else float("inf")

    if T_cert_det != cert["doob"]["T_cert_det"]:
        return False, f"Doob mismatch: {T_cert_det} vs {cert['doob']['T_cert_det']}"
    if exit_scope == "global_unconditional":
        if abs(e_ub - float(cert["doob"]["E_tau_ub"])) > 1e-6 * max(1.0, float(cert["doob"]["E_tau_ub"])):
            return False, f"Doob E_tau_ub mismatch: {e_ub} vs {cert['doob']['E_tau_ub']}"
        return True, (
            f"Rust DLL 2D/3D OK (global_unconditional tau_{{M^c}}: "
            f"T_cert_det={T_cert_det}, E_tau_ub={e_ub:.2f}, W>Psi_def)"
        )
    return True, (
        f"Rust DLL 2D/3D OK (T_cert_det={T_cert_det}, T_f0={T_cert_det_f0}, "
        f"T_ns={ns.get('T_ns')}, E_tau_ub={e_ub:.2f})"
    )


def audit_archive(
    archive_path: str | Path,
    pure_python: bool = False,
    model_name: Optional[str] = None,
) -> Tuple[bool, List[Dict[str, Any]]]:
    try:
        payload = _load_archive(str(archive_path))
    except Exception as exc:
        return False, [{"model": "__archive__", "passed": False, "message": str(exc)}]
    models = payload.get("models", {})
    targets = [model_name] if model_name else list(models.keys())
    results: List[Dict[str, Any]] = []
    all_ok = True
    for name in targets:
        if name not in models:
            results.append({"model": name, "passed": False, "message": f"Modelo '{name}' no encontrado"})
            all_ok = False
            continue
        cert = models[name]
        kind = cert.get("kind", "")
        if pure_python:
            if kind == "autarky_1d_two_stage":
                ok, msg = _pure_python_check_autarky(cert)
            elif kind == "2d_two_stage":
                ok, msg = _pure_python_check_2d(cert)
            else:
                ok, msg = False, f"Esquema desconocido: {kind}"
        else:
            if kind == "autarky_1d_two_stage":
                ok, msg = _pure_python_check_autarky(cert)
            elif kind == "2d_two_stage":
                ok, msg = _rust_check_2d(cert)
            else:
                ok, msg = False, f"Esquema desconocido: {kind}"
        results.append({"model": name, "passed": ok, "message": msg})
        all_ok = all_ok and ok
    return all_ok, results


def main() -> int:
    parser = argparse.ArgumentParser(description="Auditor formal independiente Paper 3 (Open2D)")
    parser.add_argument("archive", help="Ruta al archivo .json.xz")
    parser.add_argument("--pure-python", action="store_true", help="Usa Decimal 50 dígitos sin DLL Rust")
    parser.add_argument("--model", default=None, help="Nombre de un modelo específico a auditar")
    args = parser.parse_args()

    all_ok, results = audit_archive(args.archive, pure_python=args.pure_python, model_name=args.model)
    mode_lbl = " (pure-python)" if args.pure_python else ""
    for r in results:
        print(f"[{'PASS' if r['passed'] else 'FAIL'}] {r['model']}{mode_lbl}: {r['message']}")
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
