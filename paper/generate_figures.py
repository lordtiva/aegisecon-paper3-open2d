"""
Genera las 7 figuras definitivas del Paper 3 en `paper/figures/{es,en}/fig{1..7}_*.{svg,png}` (300 DPI).
Lee exclusivamente `certificates/cegis_certificates.json.xz`, `certificates/f3_summary.json` y
`certificates/paper3_extras.json`.
"""

from __future__ import annotations

import argparse
import json
import lzma
import os
from pathlib import Path
from typing import Any, Dict

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap, TwoSlopeNorm
from matplotlib.patches import FancyBboxPatch, Patch, Rectangle
from matplotlib.ticker import FixedFormatter, FixedLocator
from mpl_toolkits.axes_grid1.inset_locator import inset_axes
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
FIG_BASE = ROOT / "paper" / "figures"

NAVY = "#0b2c4d"
SLATE = "#1f4e78"
GREEN = "#1b7837"
AMBER = "#b45309"
CRIMSON = "#b91c1c"
TEAL = "#0f766e"
GRAY = "#64748b"
LIGHT_GRAY = "#cbd5e1"

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 9.3,
    "axes.titlesize": 10.2,
    "axes.titleweight": "bold",
    "axes.labelsize": 9.3,
    "legend.fontsize": 7.9,
    "xtick.labelsize": 8.2,
    "ytick.labelsize": 8.2,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "figure.facecolor": "white",
    "axes.facecolor": "white",
})


def _save_fig(fig: plt.Figure, out_dir: Path, stem: str) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    for ext in ("svg", "png"):
        fig.savefig(out_dir / f"{stem}.{ext}", bbox_inches="tight", dpi=300)
    plt.close(fig)
    print(f"Saved [{out_dir.name}] {stem}.{{svg,png}}", flush=True)


def _format_log_k(ax: plt.Axes, ticks=(0.001, 0.01, 0.1, 0.28, 1.0), labels=None) -> None:
    ax.set_xscale("log")
    ax.xaxis.set_major_locator(FixedLocator(ticks))
    if labels is None:
        labels = [f"{t:g}" for t in ticks]
    ax.xaxis.set_major_formatter(FixedFormatter(labels))
    ax.xaxis.set_minor_locator(FixedLocator([]))


def _eval_cert_grid(cert: Dict[str, Any], K_arr: np.ndarray, f_arr: np.ndarray, w: int = 0) -> Dict[str, np.ndarray]:
    """Evalúa Psi, W, B y Psi_def de un certificado sobre (K_arr, f_arr) por interpolación triangular exacta."""
    mc = cert["mesh"]
    K_nodes = np.unique(np.asarray(mc["verts_K"], dtype=float))
    f_nodes = np.unique(np.asarray(mc["verts_f"], dtype=float))
    nK_m, nf_m = len(K_nodes), len(f_nodes)
    nK, nf = len(K_arr), len(f_arr)

    KK, FF = np.meshgrid(K_arr, f_arr, indexing="ij")
    kq = np.clip(KK.ravel(), K_nodes[0], K_nodes[-1])
    fq = np.clip(FF.ravel(), f_nodes[0], f_nodes[-1])

    ik = np.clip(np.searchsorted(K_nodes, kq, side="right") - 1, 0, nK_m - 2)
    jf = np.clip(np.searchsorted(f_nodes, fq, side="right") - 1, 0, nf_m - 2)
    u = (kq - K_nodes[ik]) / (K_nodes[ik + 1] - K_nodes[ik])
    v = (fq - f_nodes[jf]) / (f_nodes[jf + 1] - f_nodes[jf])

    v00 = ik * nf_m + jf
    v10 = (ik + 1) * nf_m + jf
    v01 = ik * nf_m + (jf + 1)
    v11 = (ik + 1) * nf_m + (jf + 1)
    upper = (u + v) <= 1.0

    def _itp(arr_v: np.ndarray) -> np.ndarray:
        out_u = (1.0 - u - v) * arr_v[v00] + u * arr_v[v10] + v * arr_v[v01]
        out_l = (1.0 - v) * arr_v[v10] + (u + v - 1.0) * arr_v[v11] + (1.0 - u) * arr_v[v01]
        return np.where(upper, out_u, out_l).reshape(nK, nf)

    psi = _itp(np.asarray(cert["psi_vals"][w], dtype=float))
    w_v = _itp(np.asarray(cert["w_vals"][w], dtype=float))
    b_v = _itp(np.asarray(cert["b_vals"][w], dtype=float))
    p_def = _itp(np.asarray(cert["psi_def"]["psi_def_mesh"][w], dtype=float))
    out = {"psi": psi, "w": w_v, "b": b_v, "psi_def": p_def}
    if cert.get("ns_chain") and cert["ns_chain"].get("steps"):
        v_last = np.asarray(cert["ns_chain"]["steps"][-1]["v"], dtype=float)
        out["v_ns"] = _itp(v_last)
        out["v_steps"] = [_itp(np.asarray(st["v"], dtype=float)) for st in cert["ns_chain"]["steps"]]
    return out


# ---------------------------------------------------------------------------
# FIGURA 1: Paradoja de Apertura y Skiba 2D
# ---------------------------------------------------------------------------
def make_fig1(extras: Dict[str, Any], lang: str, out_dir: Path) -> None:
    sk = extras["skiba_fig1"]
    fig, axes = plt.subplots(1, 2, figsize=(12.4, 4.9), sharey=True)
    cmap_reg = ListedColormap(["#d9f0df", "#fee6ce", "#e2e8f0"])

    panels = [
        (
            "MVS_Abierta",
            r"Benchmark A: MVS-Abierta ($\theta = 1.50$)" if lang == "es" else r"Benchmark A: MVS-Open ($\theta = 1.50$)",
            (0.001, 0.01, 0.1, 0.28, 1.0, 3.0),
            5e-4,
        ),
        (
            "Argentina",
            r"Benchmark B: Argentina ($\theta = 1.25$)",
            (1e-5, 1e-4, 0.001, 0.01, 0.1, 0.28, 1.0),
            1e-5,
        ),
    ]
    for ax, (key, title, k_ticks, k_lo_ax) in zip(axes, panels):
        d = sk[key]
        K = np.asarray(d["K_eval"])
        f = np.asarray(d["f_eval"])
        cls_det = np.asarray(d["cls_det"])
        ax.pcolormesh(K, f, cls_det.T, cmap=cmap_reg, vmin=-0.5, vmax=2.5, shading="nearest")
        ax.plot(d["sk_det_K"], d["sk_det_f"], color=NAVY, lw=2.0, ls="-", label=r"Skiba det. ($p_{\mathrm{rev}}=0$)")
        ax.plot(d["sk_mkv_K"], d["sk_mkv_f"], color=CRIMSON, lw=1.8, ls="--", label=r"Skiba Markov ($p_{\mathrm{rev}}=0.08$)")
        ax.axvline(d["s_aut"], color=SLATE, ls=":", lw=1.7, label=rf"$S_{{\mathrm{{aut}}}}={d['s_aut']:.2e}$" if d["s_aut"] < 1e-3 else rf"$S_{{\mathrm{{aut}}}}={d['s_aut']:.4f}$")
        ax.axhline(0.0, color="0.35", lw=0.7)
        ax.add_patch(
            Rectangle(
                (0.10, -0.15),
                0.18,
                0.25,
                fill=False,
                ec=GREEN,
                ls="--",
                lw=1.5,
                label=r"Banda certificada $M$" if lang == "es" else r"Certified band $M$",
            )
        )

        tr_trap = np.asarray(d["traj_trap"])
        ax.scatter(
            [tr_trap[0, 0]],
            [tr_trap[0, 1]],
            color=AMBER,
            s=36,
            zorder=6,
            label="Fuga rentista (sin default)" if lang == "es" else "Rentier capital flight (no default)",
        )
        traj_defs = [
            ("traj_rescue", TEAL, "Rescate por repatriación" if lang == "es" else "Repatriation rescue"),
            ("traj_bigpush", GREEN, "Big Push apalancado (M)" if lang == "es" else "Leveraged Big Push (M)"),
        ]
        for tkey, col, lbl in traj_defs:
            tr = np.asarray(d[tkey])
            ax.plot(tr[:, 0], tr[:, 1], color=col, lw=1.8, marker="o", ms=2.6, label=lbl)
            if len(tr) >= 2:
                mid = min(len(tr) - 2, max(0, len(tr) // 3))
                ax.annotate("", xy=(tr[mid + 1, 0], tr[mid + 1, 1]), xytext=(tr[mid, 0], tr[mid, 1]), arrowprops=dict(arrowstyle="->", color=col, lw=1.8))

        _format_log_k(ax, ticks=k_ticks)
        ax.set_xlim(k_lo_ax, 3.0)
        ax.set_ylim(-0.35, 0.25)
        ax.set_xlabel(r"Capital físico $K$" if lang == "es" else r"Physical capital $K$")
        ax.set_title(title)

        ax_in = inset_axes(ax, width="37%", height="34%", loc="upper left", borderpad=1.1)
        s_op = max(float(d.get("s_open_0", d["s_aut"] * 1.3)), d["s_aut"] * 1.25)
        ax_in.pcolormesh(K, f, cls_det.T, cmap=cmap_reg, vmin=-0.5, vmax=2.5, shading="nearest")
        ax_in.axvspan(d["s_aut"], s_op, color="#fef08a", alpha=0.38, zorder=1)
        ax_in.plot(d["sk_det_K"], d["sk_det_f"], color=NAVY, lw=1.6)
        ax_in.plot(d["sk_mkv_K"], d["sk_mkv_f"], color=CRIMSON, lw=1.4, ls="--")
        ax_in.axvline(d["s_aut"], color=SLATE, ls=":", lw=1.4)
        ax_in.axvline(s_op, color=CRIMSON, ls=":", lw=1.4)
        ax_in.axhline(0.0, color="0.35", lw=0.6)
        ax_in.plot(tr_trap[:, 0], tr_trap[:, 1], color=AMBER, lw=1.7, marker="o", ms=2.4)
        if len(tr_trap) >= 2:
            ax_in.annotate("", xy=(tr_trap[1, 0], tr_trap[1, 1]), xytext=(tr_trap[0, 0], tr_trap[0, 1]), arrowprops=dict(arrowstyle="->", color=AMBER, lw=1.6))
        ax_in.set_xscale("log")
        ax_in.set_xlim(max(k_lo_ax, d["s_aut"] * 0.45), max(s_op * 1.8, d["s_aut"] * 2.5))
        ax_in.set_ylim(-0.015, 0.025)
        ax_in.minorticks_off()
        ax_in.xaxis.set_major_locator(FixedLocator([d["s_aut"], s_op]))
        ax_in.xaxis.set_major_formatter(FixedFormatter([r"$S_{\mathrm{aut}}$", r"$S_{\mathrm{open}}$"]))
        ax_in.xaxis.set_minor_locator(FixedLocator([]))
        ax_in.set_yticks([])
        ax_in.tick_params(axis="x", labelsize=7.0, pad=1)
        ax_in.set_title(
            r"Zoom fuga $(S_{\mathrm{aut}}, S_{\mathrm{open}})$" if lang == "es" else r"Flight zoom $(S_{\mathrm{aut}}, S_{\mathrm{open}})$",
            fontsize=7.4,
            pad=2,
        )

    axes[0].set_ylabel(r"Activos externos netos $f$" if lang == "es" else r"Net foreign assets $f$")
    handles, labels = axes[0].get_legend_handles_labels()
    reg_patches = [
        Patch(facecolor="#d9f0df", ec="0.7", label="Cuenca de despegue" if lang == "es" else "Takeoff basin"),
        Patch(
            facecolor="#fee6ce",
            ec="0.7",
            label=r"Trampa / fuga rentista ($V_{\mathrm{rep}} \geq V_{\mathrm{def}}$)" if lang == "es" else r"Trap / capital flight ($V_{\mathrm{rep}} \geq V_{\mathrm{def}}$)",
        ),
        Patch(
            facecolor="#e2e8f0",
            ec="0.7",
            label=r"Default soberano ($V_{\mathrm{def}} > V_{\mathrm{rep}}$)" if lang == "es" else r"Sovereign default ($V_{\mathrm{def}} > V_{\mathrm{rep}}$)",
        ),
    ]
    fig.legend(
        handles=reg_patches + handles,
        labels=[p.get_label() for p in reg_patches] + labels,
        loc="upper center",
        bbox_to_anchor=(0.5, 0.02),
        ncol=4,
        frameon=True,
        framealpha=0.95,
    )
    fig.suptitle(
        "Paradoja de la Apertura Asimétrica y Separatriz de Skiba 2D"
        if lang == "es"
        else "Asymmetric Opening Paradox and 2D Skiba Separatrix",
        fontweight="bold",
        y=0.99,
    )
    fig.tight_layout(rect=[0, 0.12, 1, 0.95])
    _save_fig(fig, out_dir, "fig1_skiba_paradox")


# ---------------------------------------------------------------------------
# FIGURA 2: Overhang y Trade-off Quita vs Reforma
# ---------------------------------------------------------------------------
def make_fig2(extras: Dict[str, Any], lang: str, out_dir: Path) -> None:
    ov = extras["overhang_fig2"]
    K = np.asarray(ov["K_eval"])
    f = np.asarray(ov["f_eval"])
    cls = np.asarray(ov["cls"])
    s_aut = float(ov["s_aut"])

    zone = np.zeros_like(cls)
    for i, kv in enumerate(K):
        for j, fv in enumerate(f):
            c = cls[i, j]
            if kv >= s_aut and fv < 0.0 and c != 0:
                zone[i, j] = 2
            elif c == 2:
                zone[i, j] = 0
            elif c == 0:
                zone[i, j] = 1 if (kv < s_aut and fv > 0.0) else 3
            else:
                zone[i, j] = 4

    fig, (ax0, ax1) = plt.subplots(1, 2, figsize=(12.2, 4.7))
    cmap_ov = ListedColormap(["#cbd5e1", "#0f766e", "#b91c1c", "#a7f3d0", "#fed7aa"])
    ax0.pcolormesh(K, f, zone.T, cmap=cmap_ov, vmin=-0.5, vmax=4.5, shading="nearest", alpha=0.88)
    ax0.axvline(s_aut, color=NAVY, ls="--", lw=1.6, label=rf"$S_{{\mathrm{{aut}}}} = {s_aut:.2e}$")
    ax0.axhline(0.0, color="0.3", lw=0.7)
    ax0.scatter([0.06, 0.10], [-0.220, -0.123], color=["black", NAVY], s=48, zorder=5)
    ax0.annotate(
        r"$(0.06, -0.220)$" + ("\nInsolvencia" if lang == "es" else "\nInsolvency"),
        xy=(0.06, -0.220),
        xytext=(0.0015, -0.275),
        arrowprops=dict(arrowstyle="->", color="black", lw=1.0),
        fontsize=7.8,
        fontweight="bold",
    )
    ax0.annotate(
        r"$(0.10, -0.123)$" + ("\nOverhang moderado" if lang == "es" else "\nModerate overhang"),
        xy=(0.10, -0.123),
        xytext=(0.18, -0.21),
        arrowprops=dict(arrowstyle="->", color=NAVY, lw=1.0),
        fontsize=7.8,
        fontweight="bold",
        color=NAVY,
    )
    _format_log_k(ax0, ticks=(1e-5, 1e-4, 0.001, 0.01, 0.1, 1.0))
    ax0.set_xlim(1e-5, 1.5)
    ax0.set_ylim(-0.30, 0.20)
    ax0.set_xlabel(r"Capital físico $K$" if lang == "es" else r"Physical capital $K$")
    ax0.set_ylabel(r"Posición externa inicial $f_0$" if lang == "es" else r"Initial foreign assets $f_0$")
    ax0.set_title(
        r"Argentina ($\theta=1.25$): Rescate, Overhang y Default"
        if lang == "es"
        else r"Argentina ($\theta=1.25$): Rescue, Overhang, and Default"
    )
    ax0.legend(
        handles=[
            Patch(facecolor="#0f766e", alpha=0.88, label=r"Rescate por repatriación ($K_0 < S_{\mathrm{aut}}, f_0 > 0$)" if lang == "es" else r"Repatriation rescue ($K_0 < S_{\mathrm{aut}}, f_0 > 0$)"),
            Patch(facecolor="#a7f3d0", alpha=0.88, label="Cuenca de despegue (con crédito)" if lang == "es" else "Takeoff basin (with credit)"),
            Patch(facecolor="#b91c1c", alpha=0.88, label=r"Trampa de Debt Overhang ($K_0 \geq S_{\mathrm{aut}}, f_0 < 0$)" if lang == "es" else r"Debt Overhang trap ($K_0 \geq S_{\mathrm{aut}}, f_0 < 0$)"),
            Patch(facecolor="#fed7aa", alpha=0.88, label="Trampa / fuga sin default" if lang == "es" else "Trap / flight without default"),
            Patch(facecolor="#cbd5e1", alpha=0.88, label="Default estructural" if lang == "es" else "Structural default"),
        ],
        loc="upper right",
        framealpha=0.92,
        fontsize=7.2,
    )

    tr = ov["tradeoff"]
    dAG = np.asarray(tr["dAG_pct"])
    df_ins = np.asarray(tr["insolvency_006"]["delta_f_req"])
    df_ovh = np.asarray(tr["overhang_010"]["delta_f_req"])
    ax1.plot(dAG, df_ins, "s--", color=CRIMSON, lw=2.0, label=r"$(0.06, -0.220)$: insolvencia aritmética" if lang == "es" else r"$(0.06, -0.220)$: arithmetic insolvency")
    ax1.plot(dAG, df_ovh, "o-", color=NAVY, lw=2.2, label=r"$(0.10, -0.123)$: overhang moderado" if lang == "es" else r"$(0.10, -0.123)$: moderate overhang")
    ax1.axhline(0.0, color="0.4", ls=":", lw=0.8)
    zero_idx = np.where(df_ovh <= 1e-6)[0]
    ax1.scatter([0.0], [df_ovh[0]], color=GREEN, s=55, zorder=5)
    ax1.annotate(
        rf"Solo quita: $\Delta f = +{df_ovh[0]:.4f}$" if lang == "es" else rf"Haircut only: $\Delta f = +{df_ovh[0]:.4f}$",
        xy=(0.0, df_ovh[0]),
        xytext=(1.8, 0.068),
        arrowprops=dict(arrowstyle="->", color=GREEN, lw=1.2),
        fontsize=8.0,
        color=GREEN,
        fontweight="bold",
    )
    if len(zero_idx) > 0:
        x_zero = float(dAG[zero_idx[0]])
        ax1.scatter([x_zero], [float(df_ovh[zero_idx[0]])], color=GREEN, s=55, zorder=5)
        ax1.annotate(
            rf"Solo reforma: $+{x_zero:.0f}\%\ A_G$" if lang == "es" else rf"Reform only: $+{x_zero:.0f}\%\ A_G$",
            xy=(x_zero, 0.0),
            xytext=(x_zero - 1.5, 0.032),
            arrowprops=dict(arrowstyle="->", color=GREEN, lw=1.2),
            fontsize=8.0,
            color=GREEN,
            fontweight="bold",
        )
    ax1.set_xlabel(r"Reforma productiva $\Delta A_G / A_G$ (%)" if lang == "es" else r"Productivity reform $\Delta A_G / A_G$ (%)")
    ax1.set_ylabel(r"Quita mínima requerida $\Delta f$ para escapar" if lang == "es" else r"Minimum debt relief $\Delta f$ to escape")
    ax1.set_title(r"Trade-off Quita ($\Delta f$) vs. Reforma ($\Delta A_G / A_G$)" if lang == "es" else r"Debt Relief ($\Delta f$) vs. Reform ($\Delta A_G / A_G$) Trade-off")
    ax1.set_ylim(-0.015, 0.20)
    ax1.grid(alpha=0.25, ls=":")
    ax1.legend(loc="center right", framealpha=0.93)

    fig.suptitle(
        "Rescate por Repatriación, Trampa de Debt Overhang y Trade-off Quita vs. Reforma"
        if lang == "es"
        else "Repatriation Rescue, Debt Overhang Trap, and Relief vs. Reform Trade-off",
        fontweight="bold",
        y=0.99,
    )
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    _save_fig(fig, out_dir, "fig2_overhang_tradeoff")


# ---------------------------------------------------------------------------
# FIGURA 3: Bifurcación Política Continua
# ---------------------------------------------------------------------------
def make_fig3(extras: Dict[str, Any], lang: str, out_dir: Path) -> None:
    bf = extras["bifurcation_fig3"]
    K = np.asarray(bf["K_eval"])
    f = np.asarray(bf["f_eval"])
    dK = np.asarray(bf["dK"])
    df = np.asarray(bf["df"])
    def_m = np.asarray(bf["default_mask"], dtype=bool)

    fig = plt.figure(figsize=(12.6, 5.2))
    gs = fig.add_gridspec(2, 2, width_ratios=[1.25, 1.0], hspace=0.38, wspace=0.28)
    ax_map = fig.add_subplot(gs[:, 0])
    ax_top = fig.add_subplot(gs[0, 1])
    ax_bot = fig.add_subplot(gs[1, 1])

    dK_plot = np.ma.masked_where(def_m, dK)
    vmax = max(0.05, float(np.nanpercentile(np.abs(dK[~def_m]), 98)))
    norm = TwoSlopeNorm(vmin=-vmax, vcenter=0.0, vmax=vmax)
    cmap_div = plt.get_cmap("RdBu").copy()
    cmap_div.set_bad(color="#e2e8f0")
    pcm = ax_map.pcolormesh(K, f, dK_plot.T, cmap=cmap_div, norm=norm, shading="gouraud", rasterized=True)
    cbar = fig.colorbar(pcm, ax=ax_map, pad=0.02)
    cbar.set_label(r"$\Delta K'_G = K'_G(p_{\mathrm{rev}}=0.20) - K'_G(0)$", fontsize=8.5)

    step_k, step_f = 4, 4
    KK, FF = np.meshgrid(K[::step_k], f[::step_f], indexing="ij")
    dKs = dK[::step_k, ::step_f]
    dfs = df[::step_k, ::step_f]
    dm_s = def_m[::step_k, ::step_f]
    mag = np.hypot(dKs, dfs)
    cap = np.where(mag > 0.35, 0.35 / np.maximum(mag, 1e-12), 1.0)
    ax_map.quiver(KK[~dm_s], FF[~dm_s], (dKs * cap)[~dm_s], (dfs * cap)[~dm_s], color="#0f172a", alpha=0.68, scale=2.6, width=0.0030)
    ax_map.axhline(0.0, color="0.3", ls="--", lw=0.8)
    ax_map.text(
        0.028,
        0.14,
        "Huida\nprecautoria" if lang == "es" else "Precautionary\nflight to K",
        fontsize=8.2,
        fontweight="bold",
        color=NAVY,
        bbox=dict(boxstyle="round,pad=0.25", fc="white", ec=SLATE, alpha=0.85),
    )
    ax_map.text(
        1.45,
        0.56,
        "Fuga de\ncapitales" if lang == "es" else "Capital\nflight",
        fontsize=8.2,
        fontweight="bold",
        color=CRIMSON,
        bbox=dict(boxstyle="round,pad=0.25", fc="white", ec=CRIMSON, alpha=0.85),
    )
    _format_log_k(ax_map, ticks=(0.01, 0.05, 0.1, 0.28, 1.0, 4.0))
    ax_map.set_xlim(0.01, 4.0)
    ax_map.set_ylim(-0.35, 0.80)
    ax_map.set_xlabel(r"Capital físico $K$" if lang == "es" else r"Physical capital $K$")
    ax_map.set_ylabel(r"Posición externa $f$" if lang == "es" else r"Foreign assets $f$")
    ax_map.set_title(
        r"Argentina ($\theta=1.25$): Campo continuo $\Delta K'_G$ ($p_{\mathrm{rev}}: 0 \to 0.20$)"
        if lang == "es"
        else r"Argentina ($\theta=1.25$): Continuous field $\Delta K'_G$ ($p_{\mathrm{rev}}: 0 \to 0.20$)"
    )

    sw_arg = bf["sweep_arg"]
    sw_mvs = bf["sweep_mvs"]
    ps_a = [x["p_rev"] for x in sw_arg]
    ps_m = [x["p_rev"] for x in sw_mvs]

    ax_top.plot(ps_a, [x["dK_desp_f0"] for x in sw_arg], "o-", color=SLATE, lw=2.0, label=r"Argentina ($\theta=1.25$)")
    ax_top.plot(ps_m, [x["dK_desp_f0"] for x in sw_mvs], "s--", color=TEAL, lw=1.8, label=r"MVS-Abierta ($\theta=1.50$)" if lang == "es" else r"MVS-Open ($\theta=1.50$)")
    ax_top.axhline(0.0, color="0.4", ls=":", lw=0.8)
    val_dk_desp = sw_arg[-1]["dK_desp_f0"]
    ax_top.annotate(rf"$+{val_dk_desp:.4f}$", xy=(0.20, val_dk_desp), xytext=(0.115, val_dk_desp * 0.94), arrowprops=dict(arrowstyle="->", color=SLATE), fontsize=8.0, fontweight="bold", color=SLATE)
    ax_top.set_ylabel(r"$\Delta K'_G$ (despegue)" if lang == "es" else r"$\Delta K'_G$ (takeoff)")
    ax_top.set_title(
        r"Huida precautoria hacia $K'$ en despegue ($K \approx 0.10, f=0$)"
        if lang == "es"
        else r"Precautionary flight to $K'$ at takeoff ($K \approx 0.10, f=0$)"
    )
    ax_top.legend(loc="upper left", framealpha=0.92)
    ax_top.grid(alpha=0.25, ls=":")

    ax_bot.plot(ps_a, [x["df_alta_fpos"] for x in sw_arg], "o-", color=CRIMSON, lw=2.0, label=r"Arg. $\Delta f'_G$")
    ax_bot.plot(ps_a, [x["dK_alta_fpos"] for x in sw_arg], "^-", color=AMBER, lw=2.0, label=r"Arg. $\Delta K'_G$")
    ax_bot.plot(ps_m, [x["df_alta_fpos"] for x in sw_mvs], "s--", color=TEAL, lw=1.5, label=r"MVS $\Delta f'_G$")
    ax_bot.axhline(0.0, color="0.4", ls=":", lw=0.8)
    ax_bot.annotate(rf"$+{sw_arg[-1]['df_alta_fpos']:.4f}$", xy=(0.20, sw_arg[-1]["df_alta_fpos"]), xytext=(0.135, sw_arg[-1]["df_alta_fpos"] + 0.08), arrowprops=dict(arrowstyle="->", color=CRIMSON), fontsize=8.0, fontweight="bold", color=CRIMSON)
    ax_bot.annotate(rf"${sw_arg[-1]['dK_alta_fpos']:.4f}$", xy=(0.20, sw_arg[-1]["dK_alta_fpos"]), xytext=(0.135, sw_arg[-1]["dK_alta_fpos"] - 0.14), arrowprops=dict(arrowstyle="->", color=AMBER), fontsize=8.0, fontweight="bold", color=AMBER)
    ax_bot.set_ylim(sw_arg[-1]["dK_alta_fpos"] - 0.22, sw_arg[-1]["df_alta_fpos"] + 0.18)
    ax_bot.set_xlabel(r"Probabilidad de reversión $p_{\mathrm{rev}}$" if lang == "es" else r"Reversal probability $p_{\mathrm{rev}}$")
    ax_bot.set_ylabel(r"Desvío vs. $p_{\mathrm{rev}}=0$" if lang == "es" else r"Shift vs. $p_{\mathrm{rev}}=0$")
    ax_bot.set_title(
        r"Fuga en zona madura/líquida ($K \approx 2.20, f=+0.40$)"
        if lang == "es"
        else r"Flight in mature/liquid zone ($K \approx 2.20, f=+0.40$)"
    )
    ax_bot.legend(loc="upper left", ncol=2, framealpha=0.92, fontsize=7.5)
    ax_bot.grid(alpha=0.25, ls=":")

    fig.suptitle(
        "Bifurcación Política de Signo: Huida Precautoria hacia Capital Físico vs. Fuga de Capitales"
        if lang == "es"
        else "Political Sign Bifurcation: Precautionary Flight to Physical Capital vs. Capital Flight",
        fontweight="bold",
        y=0.99,
    )
    _save_fig(fig, out_dir, "fig3_bifurcation_political")


# ---------------------------------------------------------------------------
# FIGURA 4: Arquitectura Zero-Trust 2D
# ---------------------------------------------------------------------------
def make_fig4(lang: str, out_dir: Path) -> None:
    fig, ax = plt.subplots(figsize=(12.8, 4.4))
    ax.axis("off")
    ax.set_xlim(0, 10.6)
    ax.set_ylim(0, 4.2)

    def _box(x, y, w, h, title, body, fc, ec):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.12,rounding_size=0.12", fc=fc, ec=ec, lw=1.8))
        ax.text(x + w / 2, y + h - 0.28, title, ha="center", va="top", fontsize=9.2, fontweight="bold", color=ec)
        ax.text(x + w / 2, y + h / 2 - 0.18, body, ha="center", va="center", fontsize=7.8, color="#1e293b", linespacing=1.38)

    if lang == "es":
        _box(0.25, 1.5, 2.35, 2.1, "Proposer No Confiable", "Synthesis CEGIS-LP\nhighspy / Active-Set LP\n" + r"2 etapas: $(\Psi, J_\Psi), W, B$" + "\n" + r"Cadena ns $\{V_k, J_k\}$" + "\n" + r"Lema 2 Markov $(C_G, C_B)$", "#f3f7fb", NAVY)
        _box(3.65, 1.5, 2.75, 2.1, "TCB Rust (sin libm)", "DyadicTri (Etapa 1 2D + Etapa 2 3D)\n" + r"GridEw2D (Testigo $W$)" + "\nColas 1D + lower_edge centrada\nParalelismo AtomicUsize\nCero crates externos", "#fffaf0", AMBER)
        _box(7.45, 2.35, 2.75, 1.25, "Archivo Congelado", "cegis_certificates.json.xz\n7/7 casos + SHA-256\nf3_summary.json", "#f2faf5", GREEN)
        _box(7.45, 0.55, 2.75, 1.35, "Doble Cierre Independiente", "1) auditor/audit_standalone.py\n   (Rust + Decimal 50 dígitos)\n2) Lean 4.36.0 (0 sorry)", "#f8fafc", TEAL)
        c_lbl, ce_lbl = "Candidato", "CEs B&B"
        foot = "Separación estricta entre síntesis heurística (LP float64) y verificación determinista por intervalos IEEE-754 + Decimal 50d."
        sup = "Arquitectura Zero-Trust Proposer–Verifier (d = 2)"
    else:
        _box(0.25, 1.5, 2.35, 2.1, "Untrusted Proposer", "CEGIS-LP Synthesis\nhighspy / Active-Set LP\n" + r"2 stages: $(\Psi, J_\Psi), W, B$" + "\n" + r"Non-stat. chain $\{V_k, J_k\}$" + "\n" + r"Lemma 2 Markov $(C_G, C_B)$", "#f3f7fb", NAVY)
        _box(3.65, 1.5, 2.75, 2.1, "Rust TCB (libm-free)", "DyadicTri (Stage 1 2D + Stage 2 3D)\n" + r"GridEw2D (Witness $W$)" + "\n1D tails + centered lower_edge\nAtomicUsize parallelism\nZero external crates", "#fffaf0", AMBER)
        _box(7.45, 2.35, 2.75, 1.25, "Frozen Archive", "cegis_certificates.json.xz\n7/7 cases + SHA-256\nf3_summary.json", "#f2faf5", GREEN)
        _box(7.45, 0.55, 2.75, 1.35, "Dual Independent Closure", "1) auditor/audit_standalone.py\n   (Rust + 50-digit Decimal)\n2) Lean 4.36.0 (0 sorry)", "#f8fafc", TEAL)
        c_lbl, ce_lbl = "Candidate", "B&B CEs"
        foot = "Strict separation between heuristic synthesis (float64 LP) and deterministic interval verification (IEEE-754 + 50d Decimal)."
        sup = "Zero-Trust Proposer–Verifier Architecture (d = 2)"

    ax.annotate("", xy=(3.55, 2.85), xytext=(2.68, 2.85), arrowprops=dict(arrowstyle="->", lw=1.8, color=NAVY))
    ax.text(3.11, 3.00, c_lbl, ha="center", fontsize=7.6, color=NAVY)
    ax.annotate("", xy=(2.68, 2.15), xytext=(3.55, 2.15), arrowprops=dict(arrowstyle="->", lw=1.8, color=CRIMSON))
    ax.text(3.11, 1.88, ce_lbl, ha="center", fontsize=7.6, color=CRIMSON)
    ax.annotate("", xy=(7.35, 2.95), xytext=(6.48, 2.95), arrowprops=dict(arrowstyle="->", lw=1.8, color=GREEN))
    ax.text(6.91, 3.12, "PASS", ha="center", fontsize=7.6, fontweight="bold", color=GREEN)
    ax.annotate("", xy=(8.82, 1.95), xytext=(8.82, 2.30), arrowprops=dict(arrowstyle="->", lw=1.8, color=TEAL))

    ax.text(5.3, 0.22, foot, ha="center", fontsize=8.3, style="italic", color=GRAY)
    fig.suptitle(sup, fontweight="bold", y=0.98)
    _save_fig(fig, out_dir, "fig4_architecture_v02")


# ---------------------------------------------------------------------------
# FIGURA 5: Certificados Deterministas y Sensibilidad en theta
# ---------------------------------------------------------------------------
def make_fig5(certs: Dict[str, Any], summaries: Dict[str, Any], lang: str, out_dir: Path) -> None:
    fig, axes = plt.subplots(2, 2, figsize=(12.2, 8.2))
    K_cut = np.linspace(0.06, 0.40, 160)
    f0 = np.array([0.0])

    panels = [
        (axes[0, 0], "case1a_mvs_open_th150", r"(a) MVS-Abierta ($\theta=1.50, f=0$): Sándwich y $T_{\mathrm{ns}}=4$" if lang == "es" else r"(a) MVS-Open ($\theta=1.50, f=0$): Sandwich & $T_{\mathrm{ns}}=4$"),
        (axes[1, 0], "case1b_arg_det_th150", r"(c) Argentina ($\theta=1.50, f=0$): Sándwich y $T_{\mathrm{ns}}=4$" if lang == "es" else r"(c) Argentina ($\theta=1.50, f=0$): Sandwich & $T_{\mathrm{ns}}=4$"),
    ]
    for ax, cname, title in panels:
        ev = _eval_cert_grid(certs[cname], K_cut, f0, w=0)
        in_M_cut = (K_cut >= 0.10 - 1e-12) & (K_cut <= 0.28 + 1e-12)
        K_M = K_cut[in_M_cut]
        ax.fill_between(K_cut, ev["w"][:, 0], ev["psi"][:, 0], color="#dbeafe", alpha=0.65, label=r"Sándwich $[W, \Psi]$" if lang == "es" else r"Sandwich $[W, \Psi]$")
        ax.plot(K_cut, ev["psi"][:, 0], color=NAVY, lw=2.0, label=r"Techo $\Psi$" if lang == "es" else r"Ceiling $\Psi$")
        ax.plot(K_cut, ev["w"][:, 0], color=GREEN, lw=2.0, label=r"Testigo $W$" if lang == "es" else r"Witness $W$")
        b_M = ev["b"][in_M_cut, 0]
        ax.plot(K_M, b_M, color=AMBER, lw=1.8, ls="-.", label=r"Barrera $B$ (en $M$)" if lang == "es" else r"Barrier $B$ (on $M$)")
        ax.plot(K_cut, ev["psi_def"][:, 0], color=CRIMSON, lw=1.6, ls=":", label=r"Default $\Psi_{\mathrm{def}}$")
        for idx_s, vs in enumerate(ev["v_steps"]):
            ax.plot(K_M, vs[in_M_cut, 0], color=TEAL, lw=1.1, alpha=0.35 + 0.16 * idx_s, ls="--", label=(r"$V_4 < W$ ($T_{\mathrm{ns}}=4$)" if idx_s == len(ev["v_steps"]) - 1 else None))
        y_lo = float(min(np.min(b_M), np.min(ev["psi_def"][:, 0]))) - 4.0
        y_hi = float(np.max(ev["psi"][:, 0])) + 2.0
        ax.set_ylim(y_lo, y_hi)
        ax.axvspan(0.10, 0.28, color=GREEN, alpha=0.08)
        ax.axvline(0.10, color="0.4", ls=":", lw=0.9)
        ax.axvline(0.28, color="0.4", ls=":", lw=0.9)
        ax.set_xlabel(r"Capital físico $K$ ($f = 0$)" if lang == "es" else r"Physical capital $K$ ($f = 0$)")
        ax.set_ylabel("Valor certificado" if lang == "es" else "Certified value")
        ax.set_title(title)
        ax.legend(loc="lower right", ncol=2, fontsize=7.3, framealpha=0.92)
        ax.grid(alpha=0.25, ls=":")

    c1a = certs["case1a_mvs_open_th150"]
    Km = np.linspace(0.10, 0.28, 75)
    fm = np.linspace(-0.15, 0.10, 75)
    ev2 = _eval_cert_grid(c1a, Km, fm, w=0)
    KK, FF = np.meshgrid(Km, fm, indexing="ij")
    phi_g = float(c1a["model"]["phi_arr"][0])
    coll_m = FF >= -phi_g * KK - 1e-11
    margin_ns = np.ma.masked_where(~coll_m, ev2["w"] - ev2["v_ns"])
    pcm = axes[0, 1].pcolormesh(Km, fm, margin_ns.T, cmap="YlGn", shading="auto")
    fig.colorbar(pcm, ax=axes[0, 1], label=r"Margen $W - V_4 > 0$" if lang == "es" else r"Margin $W - V_4 > 0$")
    axes[0, 1].plot(Km, -phi_g * Km, color=CRIMSON, lw=1.8, ls="--", label=rf"$f = -\phi_G K$ ($\phi_G={phi_g:.2f}$)")
    axes[0, 1].set_xlabel(r"Capital físico $K \in [0.10, 0.28)$" if lang == "es" else r"Physical capital $K \in [0.10, 0.28)$")
    axes[0, 1].set_ylabel(r"Posición externa $f \in [-0.15, 0.10]$" if lang == "es" else r"Foreign assets $f \in [-0.15, 0.10]$")
    axes[0, 1].set_title(
        r"(b) Cierre no estacionario $W - V_4$ sobre $M$ (MVS-Abierta, $\theta = 1.50$)"
        if lang == "es"
        else r"(b) Non-stationary closure $W - V_4$ on $M$ (MVS-Open, $\theta = 1.50$)"
    )
    axes[0, 1].legend(loc="lower left", framealpha=0.92)

    sens_keys = ["case1a_mvs_open_th150", "sens_mvs_open_th125", "sens_mvs_open_th1125"]
    th_labels = [r"$\theta = 1.500$", r"$\theta = 1.250$", r"$\theta = 1.125$"]
    x = np.arange(len(sens_keys))
    w_bar = 0.25
    t_det = [summaries[k]["T_cert_det"] for k in sens_keys]
    t_f0 = [summaries[k]["T_cert_det_f0"] for k in sens_keys]
    t_ns = [summaries[k]["T_ns"] for k in sens_keys]
    axes[1, 1].bar(x - w_bar, t_det, width=w_bar, color=NAVY, label=r"$T_{\mathrm{cert,det}}$")
    axes[1, 1].bar(x, t_f0, width=w_bar, color=SLATE, label=r"$T_{f_0=0}$")
    axes[1, 1].bar(x + w_bar, t_ns, width=w_bar, color=GREEN, label=r"$T_{\mathrm{ns}}$")
    for xi, td, tf, tn in zip(x, t_det, t_f0, t_ns):
        axes[1, 1].text(xi, max(td, tf, tn) + 0.15, f"{td}/{tf}/{tn}", ha="center", fontsize=8.0, fontweight="bold")
    ax_r = axes[1, 1].twinx()
    m_infs = [summaries[k]["m_inf"] for k in sens_keys]
    ax_r.plot(x, m_infs, "o-", color=AMBER, lw=2.0, label=r"$m_{\infty}$ (eje der.)" if lang == "es" else r"$m_{\infty}$ (right axis)")
    ax_r.set_ylabel(r"Margen $m_{\infty}$" if lang == "es" else r"Margin $m_{\infty}$", color=AMBER)
    ax_r.tick_params(axis="y", labelcolor=AMBER)
    axes[1, 1].set_xticks(x)
    axes[1, 1].set_xticklabels(th_labels)
    axes[1, 1].set_ylim(0, 6.8)
    axes[1, 1].set_ylabel("Períodos certificados" if lang == "es" else "Certified periods")
    axes[1, 1].set_title(
        r"(d) Sensibilidad en $\theta \in \{1.50, 1.25, 1.125\}$ (MVS-Abierta)"
        if lang == "es"
        else r"(d) Sensitivity in $\theta \in \{1.50, 1.25, 1.125\}$ (MVS-Open)"
    )
    axes[1, 1].legend(loc="upper left", framealpha=0.92)
    ax_r.legend(loc="upper right", framealpha=0.92)

    fig.suptitle(
        "Certificados Deterministas y Sensibilidad en Elasticidad CES"
        if lang == "es"
        else "Deterministic Certificates and Returns-to-Scale Sensitivity",
        fontweight="bold",
        y=0.99,
    )
    fig.tight_layout(rect=[0, 0, 1, 0.96])
    _save_fig(fig, out_dir, "fig5_cert_det_sensitivity")


# ---------------------------------------------------------------------------
# FIGURA 6: Caso 2 - Debt Overhang Heredado Certificado
# ---------------------------------------------------------------------------
def make_fig6(certs: Dict[str, Any], lang: str, out_dir: Path) -> None:
    c2 = certs["case2_debt_overhang_th150"]
    fig, (ax0, ax1) = plt.subplots(1, 2, figsize=(12.2, 4.7))

    Km = np.linspace(0.13, 0.28, 75)
    fm = np.linspace(-0.114, 0.10, 80)
    ev = _eval_cert_grid(c2, Km, fm, w=0)
    KK, FF = np.meshgrid(Km, fm, indexing="ij")
    phi_g = float(c2["model"]["phi_arr"][0])
    f_coll = -phi_g * Km
    in_m_ovh = FF >= np.minimum(-0.0570, -phi_g * KK) - 1e-11
    margin_def = np.ma.masked_where(~in_m_ovh, ev["w"] - ev["psi_def"])
    pcm = ax0.pcolormesh(Km, fm, margin_def.T, cmap="YlGn", shading="auto")
    fig.colorbar(
        pcm,
        ax=ax0,
        label=r"$W - \Psi_{\mathrm{def}}$ (mín. global $+0.877$ en $M \cup H$)" if lang == "es" else r"$W - \Psi_{\mathrm{def}}$ (global min $+0.877$ on $M \cup H$)",
    )
    ax0.plot(Km, f_coll, color=CRIMSON, lw=2.0, ls="--", label=rf"Límite colateral $f = -{phi_g:.2f}K$" if lang == "es" else rf"Collateral limit $f = -{phi_g:.2f}K$")
    ax0.fill_between(
        Km,
        -0.0570,
        np.minimum(f_coll, 0.10),
        where=(f_coll > -0.0570),
        color=AMBER,
        alpha=0.28,
        hatch="///",
        edgecolor=AMBER,
        label="Cuña de overhang (+9.6% s/colateral)" if lang == "es" else "Overhang wedge (+9.6% above collateral)",
    )
    ax0.axhline(-0.0570, color=NAVY, lw=1.6, ls="-", label=r"Piso $f_{\mathrm{floor}} = -0.0570$" if lang == "es" else r"Floor $f_{\mathrm{floor}} = -0.0570$")
    ax0.set_xlabel(r"Capital físico $K \in [0.13, 0.28)$" if lang == "es" else r"Physical capital $K \in [0.13, 0.28)$")
    ax0.set_ylabel(r"Posición externa $f \in [-0.114, 0.10]$" if lang == "es" else r"Foreign assets $f \in [-0.114, 0.10]$")
    ax0.set_title(
        r"(a) Dominio invariante $M_{\mathrm{overhang}}$ y cuña certificada"
        if lang == "es"
        else r"(a) Invariant domain $M_{\mathrm{overhang}}$ and certified wedge"
    )
    ax0.legend(loc="upper right", framealpha=0.93, fontsize=7.5)

    K_cut = np.linspace(0.13, 0.28, 120)
    f_fl = np.array([-0.0570])
    ev_fl = _eval_cert_grid(c2, K_cut, f_fl, w=0)
    ax1.fill_between(K_cut, ev_fl["w"][:, 0], ev_fl["psi"][:, 0], color="#dbeafe", alpha=0.65, label=r"Sándwich $[W, \Psi]$" if lang == "es" else r"Sandwich $[W, \Psi]$")
    ax1.plot(K_cut, ev_fl["psi"][:, 0], color=NAVY, lw=2.0, label=r"Techo $\Psi$" if lang == "es" else r"Ceiling $\Psi$")
    ax1.plot(K_cut, ev_fl["w"][:, 0], color=GREEN, lw=2.0, label=r"Testigo $W$" if lang == "es" else r"Witness $W$")
    ax1.plot(K_cut, ev_fl["v_ns"][:, 0], color=TEAL, lw=1.7, ls="--", label=r"$V_4 < W$ ($T_{\mathrm{ns}}=4$)")
    ax1.plot(K_cut, ev_fl["b"][:, 0], color=AMBER, lw=1.6, ls="-.", label=r"Barrera $B$" if lang == "es" else r"Barrier $B$")
    ax1.plot(K_cut, ev_fl["psi_def"][:, 0], color=CRIMSON, lw=1.7, ls=":", label=r"Default $\Psi_{\mathrm{def}}$")
    ax1.set_xlabel(r"Capital físico $K$ (corte en $f = -0.0570$)" if lang == "es" else r"Physical capital $K$ (slice at $f = -0.0570$)")
    ax1.set_ylabel("Valor certificado" if lang == "es" else "Certified value")
    ax1.set_title(
        r"(b) Corte en piso $f = -0.0570$ ($\max\,\mathrm{ub}_{\mathrm{bad}} = -4.22 \times 10^{-5}$)"
        if lang == "es"
        else r"(b) Floor slice $f = -0.0570$ ($\max\,\mathrm{ub}_{\mathrm{bad}} = -4.22 \times 10^{-5}$)"
    )
    ax1.legend(loc="lower right", ncol=2, fontsize=7.4, framealpha=0.93)
    ax1.grid(alpha=0.25, ls=":")

    fig.suptitle(
        r"Caso 2: Debt Overhang Heredado Certificado ($b_K=0.13, f_{\mathrm{floor}}=-0.0570$)"
        if lang == "es"
        else r"Case 2: Certified Inherited Debt Overhang ($b_K=0.13, f_{\mathrm{floor}}=-0.0570$)",
        fontweight="bold",
        y=0.99,
    )
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    _save_fig(fig, out_dir, "fig6_cert_case2_overhang")


# ---------------------------------------------------------------------------
# FIGURA 7: Caso 3 - Sudden Stop Markoviano y Doob Incondicional
# ---------------------------------------------------------------------------
def make_fig7(certs: Dict[str, Any], extras: Dict[str, Any], lang: str, out_dir: Path) -> None:
    c3 = certs["case3_markov_ss_th150"]
    ex7 = extras["case3_extras_fig7"]
    fig, axes = plt.subplots(1, 3, figsize=(14.4, 4.5))

    Km = np.linspace(0.10, 0.28, 75)
    fm = np.linspace(-0.15, 0.10, 75)
    ev_b = _eval_cert_grid(c3, Km, fm, w=1)
    KK, FF = np.meshgrid(Km, fm, indexing="ij")
    phi_eff = np.where(KK < 0.15 - 1e-11, 0.10, 0.45)
    in_dss = FF >= -phi_eff * KK - 1e-11
    m_def_b = np.ma.masked_where(~in_dss, ev_b["w"] - ev_b["psi_def"])
    pcm = axes[0].pcolormesh(Km, fm, m_def_b.T, cmap="YlGn", shading="auto")
    fig.colorbar(pcm, ax=axes[0], label=r"$W_B - \Psi_{\mathrm{def},B}$ (mín. global $+1.285$)" if lang == "es" else r"$W_B - \Psi_{\mathrm{def},B}$ (global min $+1.285$)")
    axes[0].plot(Km[Km < 0.15], -0.10 * Km[Km < 0.15], color=NAVY, lw=2.0, label=r"$f = -\phi_B K$ ($-0.10 K$)")
    axes[0].plot(Km[Km >= 0.15], -0.45 * Km[Km >= 0.15], color=CRIMSON, lw=2.0, ls="--", label=r"$f = -\phi_G K$ ($-0.45 K$)")
    axes[0].plot([0.15, 0.15], [-0.45 * 0.15, -0.10 * 0.15], color=AMBER, lw=2.0, label=r"Escalón $K_{\mathrm{buf}} = 0.15$" if lang == "es" else r"Step $K_{\mathrm{buf}} = 0.15$")
    axes[0].set_xlabel(r"Capital físico $K \in [0.10, 0.28)$" if lang == "es" else r"Physical capital $K \in [0.10, 0.28)$")
    axes[0].set_ylabel(r"Posición externa $f \in [-0.15, 0.10]$" if lang == "es" else r"Foreign assets $f \in [-0.15, 0.10]$")
    axes[0].set_title(r"(a) Dominio prudencial $\mathcal{D}_{\mathrm{SS}}$" if lang == "es" else r"(a) Prudential domain $\mathcal{D}_{\mathrm{SS}}$")
    axes[0].legend(loc="lower left", framealpha=0.92, fontsize=7.2)

    K_cut = np.linspace(0.06, 0.50, 120)
    f0 = np.array([0.0])
    ev0 = _eval_cert_grid(c3, K_cut, f0, w=0)
    ev1 = _eval_cert_grid(c3, K_cut, f0, w=1)
    axes[1].plot(K_cut, ev0["psi"][:, 0], color=NAVY, lw=2.0, label=r"$\Psi_G$")
    axes[1].plot(K_cut, ev1["psi"][:, 0], color=SLATE, lw=1.8, ls="--", label=r"$\Psi_B$")
    axes[1].plot(K_cut, ev0["w"][:, 0], color=GREEN, lw=1.9, label=r"$W_G$")
    axes[1].plot(K_cut, ev1["w"][:, 0], color=TEAL, lw=1.7, ls="--", label=r"$W_B$")
    axes[1].plot(K_cut, ev0["b"][:, 0], color=AMBER, lw=1.6, ls="-.", label=r"$B_G$")
    axes[1].plot(K_cut, ev1["b"][:, 0], color=CRIMSON, lw=1.5, ls=":", label=r"$B_B$")
    axes[1].axvspan(0.10, 0.28, color=GREEN, alpha=0.07)
    axes[1].axvline(0.15, color=AMBER, ls=":", lw=1.1)
    axes[1].set_xlabel(r"Capital físico $K$ ($f = 0$)" if lang == "es" else r"Physical capital $K$ ($f = 0$)")
    axes[1].set_ylabel("Valor certificado" if lang == "es" else "Certified value")
    axes[1].set_title(
        rf"(b) Parejas acopladas ($d_{{\mathrm{{exit}}}}={ex7['d_exit_cert']:.2f}$)"
        if lang == "es"
        else rf"(b) Coupled pairs ($d_{{\mathrm{{exit}}}}={ex7['d_exit_cert']:.2f}$)"
    )
    axes[1].legend(loc="lower right", ncol=2, fontsize=7.2, framealpha=0.92)
    axes[1].grid(alpha=0.25, ls=":")

    dc = ex7["doob_curve"]
    T0s = [x["T0"] for x in dc]
    Es = [x["E_tau"] for x in dc]
    best = min(dc, key=lambda x: x["E_tau"])
    axes[2].plot(T0s, Es, "o-", color=NAVY, lw=2.0, ms=4.2, label=r"$T_0 / \varepsilon_0(T_0)$")
    axes[2].scatter([best["T0"]], [best["E_tau"]], color=CRIMSON, s=65, zorder=5)
    axes[2].annotate(
        (rf"Mínimo: $E_{{\tau,\mathrm{{ub}}}}={best['E_tau']:.2f}$" if lang == "es" else rf"Minimum: $E_{{\tau,\mathrm{{ub}}}}={best['E_tau']:.2f}$")
        + f"\n($T_0={best['T0']}, \\varepsilon_0={best['eps0']:.4f}$)",
        xy=(best["T0"], best["E_tau"]),
        xytext=(best["T0"] + 2.5, best["E_tau"] + 8.0),
        arrowprops=dict(arrowstyle="->", color=CRIMSON),
        fontsize=7.8,
        fontweight="bold",
        color=CRIMSON,
    )
    axes[2].set_xlabel(r"Horizonte de prueba $T_0$" if lang == "es" else r"Test horizon $T_0$")
    axes[2].set_ylabel(r"Cota superior $\sup \mathbb{E}[\tau_{M^c}]$" if lang == "es" else r"Upper bound $\sup \mathbb{E}[\tau_{M^c}]$")
    axes[2].set_title(
        r"(c) Cota incondicional de Doob ($T_{\min}=7$)"
        if lang == "es"
        else r"(c) Unconditional Doob bound ($T_{\min}=7$)"
    )
    axes[2].grid(alpha=0.25, ls=":")

    td = ex7["tail_decoupling"]
    ax_in = inset_axes(axes[2], width="46%", height="42%", loc="upper right", borderpad=1.0)
    ax_in.plot([x["mult"] for x in td], [x["dV0_25"] for x in td], "s-", color=TEAL, lw=1.6, ms=3.5)
    ax_in.set_yscale("log")
    ax_in.set_title("Desacople cola Markov" if lang == "es" else "Markov tail decoupling", fontsize=7.3, pad=2)
    ax_in.set_xlabel("Multiplicador de cola" if lang == "es" else "Tail multiplier", fontsize=6.8)
    ax_in.set_ylabel(r"$\Delta V(2.5)$", fontsize=6.8)
    ax_in.tick_params(labelsize=6.5)
    ax_in.grid(alpha=0.25, ls=":")

    fig.suptitle(
        r"Caso 3: Sudden Stop Markoviano ($p_{\mathrm{rev}}=0.08$) y Parada Opcional Incondicional"
        if lang == "es"
        else r"Case 3: Markovian Sudden Stop ($p_{\mathrm{rev}}=0.08$) and Unconditional Optional Stopping",
        fontweight="bold",
        y=0.99,
    )
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    _save_fig(fig, out_dir, "fig7_cert_case3_markov_ss")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Paper 3 figures (ES/EN)")
    parser.add_argument("--lang", choices=["es", "en", "all"], default="all")
    args = parser.parse_args()

    certs = json.loads(lzma.open(ROOT / "certificates" / "cegis_certificates.json.xz", "rt", encoding="utf-8").read())["models"]
    summaries = json.loads((ROOT / "certificates" / "f3_summary.json").read_text(encoding="utf-8"))["summaries"]
    extras = json.loads((ROOT / "certificates" / "paper3_extras.json").read_text(encoding="utf-8"))

    langs = ["es", "en"] if args.lang == "all" else [args.lang]
    for lang in langs:
        out_dir = FIG_BASE / lang
        make_fig1(extras, lang, out_dir)
        make_fig2(extras, lang, out_dir)
        make_fig3(extras, lang, out_dir)
        make_fig4(lang, out_dir)
        make_fig5(certs, summaries, lang, out_dir)
        make_fig6(certs, lang, out_dir)
        make_fig7(certs, extras, lang, out_dir)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
