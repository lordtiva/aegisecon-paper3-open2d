<p align="center">
  <img src="assets/banner.jpg" alt="AegisEcon Paper 3 Banner" width="100%"/>
</p>

**Language / Idioma:** **English** | [Español](README.es.md)

# AegisEcon Research Series — Paper 3/4: Debt Traps, Capital Flight, and Minimum Viable Scale (2D Open Economy)

[![Verify Paper 3](https://github.com/lordtiva/aegisecon-paper3-open2d/actions/workflows/verify.yml/badge.svg)](https://github.com/lordtiva/aegisecon-paper3-open2d/actions/workflows/verify.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

*Certified Two-Dimensional Bellman Barriers under Country Risk, Sudden Stops, and Political Volatility*

**Author:** Marcelo Segura · **Repository:** [`lordtiva/aegisecon-paper3-open2d`](https://github.com/lordtiva/aegisecon-paper3-open2d) · **Zenodo:** *DOI pending Zenodo deposit*

---

## AegisEcon Research Series

| Paper | Title | Repository |
| :---: | :--- | :--- |
| **1 / 4** | Sharpened Bellman Barriers, Asymptotic Equivalence & Certified Stochastic Survival ($d=1$) | [`aegisecon-paper1-mvs`](https://github.com/lordtiva/aegisecon-paper1-mvs) |
| **2 / 4** | Institutional U-Curve, Political Volatility & Red Queen Dynamics ($d=1$) | [`aegisecon-paper2-institutional`](https://github.com/lordtiva/aegisecon-paper2-institutional) |
| **3 / 4** | **Debt Traps, Capital Flight & 2D Open-Economy Bellman Barriers ($d=2$)** | **`aegisecon-paper3-open2d`** *(this repo)* |
| **4 / 4** | The Reform Valley of Death, FX Control Exit & Certified Sovereign Risk ($d=2$) | [`aegisecon-paper4-sovereign`](https://github.com/lordtiva/aegisecon-paper4-sovereign) |

---

## Purpose and Scope (Zero-Trust Auditable Public Layer)

This repository contains the **zero-trust auditable public layer** for Paper 3 of the AegisEcon Research Series:

- **Bilingual manuscripts** in Typst: English ([`paper/main_en.typ`](paper/main_en.typ), [`paper/main_en.pdf`](paper/main_en.pdf)) and Spanish ([`paper/main_es.typ`](paper/main_es.typ), [`paper/main_es.pdf`](paper/main_es.pdf)), with bilingual figure/table generators (`--lang es|en|all`) reading exclusively from frozen artifacts.
- **Formal proofs in Lean 4.36.0** ([`lean/`](lean/)): `1,825` lines across 6 modules (`CegisBellman2D/`), `0 sorry` and `0` custom axioms (verified by [`lean/CheckAxioms.lean`](lean/CheckAxioms.lean), exclusively `[propext, Classical.choice, Quot.sound]`).
- **Minimal Trusted Computing Base (TCB) in `libm`-free Rust** ([`rust_verifier/`](rust_verifier/)): independent 2D/3D dyadic Branch-and-Bound verifier with zero `libm` dependencies and zero external crates.
- **Standalone zero-dependency Python auditor** ([`auditor/audit_standalone.py`](auditor/audit_standalone.py)): Python standard library only, supporting both the Rust DLL and 50-digit `Decimal` verification mode.
- **Frozen suite of 7 certificates** ([`certificates/cegis_certificates.json.xz`](certificates/cegis_certificates.json.xz)) and **adversarial mutation battery** ([`tests/test_audit_mutations.py`](tests/test_audit_mutations.py)).

> Proprietary CEGIS-LP synthesis and 2D VFI solver code from the `AegisEcon` application is **not** included and is **not** needed to audit the certificates, reproduce all figures/tables, or verify the formal theorems.

---

## Cryptographic Integrity

| Artifact | SHA-256 |
|---|---|
| `certificates/cegis_certificates.json.xz` | `c0472723dc1e6792e7f426cd944492eb681cfe7360194bb810c7ea6ed616a5bc` |
| Canonical JSON payload (`models`, 7 cases) | `0df63ddeb407eebf46beff694c9ef44d1840f1561f7019dc0b04c389b101f977` |

---

## External Audit Guide

```powershell
# 1. Build libm-free Rust TCB shared library
python rust_verifier/build.py

# 2. Full end-to-end verification (Rust tests + zero-libm + 7/7 Rust & 50d Decimal + mutations + Lean 4 + bilingual PDFs)
python verify_all.py
```

---

## License

Distributed under the MIT License. See [`LICENSE`](LICENSE).
