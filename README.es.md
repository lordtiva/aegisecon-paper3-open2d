<p align="center">
  <img src="assets/banner.jpg" alt="Banner AegisEcon Paper 3" width="100%"/>
</p>

**Idioma / Language:** [English](README.md) | **Español**

# Serie de Investigación AegisEcon — Paper 3/4: Trampas de Deuda, Fuga de Capitales y Escala Mínima Viable (Economía Abierta 2D)

[![Verify Paper 3](https://github.com/lordtiva/aegisecon-paper3-open2d/actions/workflows/verify.yml/badge.svg)](https://github.com/lordtiva/aegisecon-paper3-open2d/actions/workflows/verify.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

*Barreras de Bellman Bidimensionales Certificadas bajo Riesgo País, Sudden Stops y Volatilidad Política*

**Autor:** Marcelo Segura · **Repositorio:** [`lordtiva/aegisecon-paper3-open2d`](https://github.com/lordtiva/aegisecon-paper3-open2d) · **Zenodo:** *DOI pendiente de depósito Zenodo*

---

## Serie de Investigación AegisEcon

| Paper | Título | Repositorio |
| :---: | :--- | :--- |
| **1 / 4** | Barreras de Bellman Afiladas, Equivalencia Asintótica y Supervivencia Estocástica ($d=1$) | [`aegisecon-paper1-mvs`](https://github.com/lordtiva/aegisecon-paper1-mvs) |
| **2 / 4** | Trampas Institucionales, Escala de Firma y Dinámica «Red Queen» ($d=1$) | [`aegisecon-paper2-institutional`](https://github.com/lordtiva/aegisecon-paper2-institutional) |
| **3 / 4** | **Trampas de Deuda, Fuga de Capitales y Barreras de Bellman 2D en Economía Abierta ($d=2$)** | **`aegisecon-paper3-open2d`** *(este repo)* |
| **4 / 4** | El Valle de la Muerte de las Reformas, Salida de Controles y Riesgo Soberano ($d=2$) | [`aegisecon-paper4-sovereign`](https://github.com/lordtiva/aegisecon-paper4-sovereign) |

---

## Propósito y Alcance (Capa Pública Auditable Zero-Trust)

Este repositorio contiene la **capa pública auditable de confianza cero** (*zero-trust*) del Paper 3 de la Serie de Investigación AegisEcon:

- **Manuscritos bilingües** en Typst: Español ([`paper/main_es.typ`](paper/main_es.typ), [`paper/main_es.pdf`](paper/main_es.pdf)) e Inglés ([`paper/main_en.typ`](paper/main_en.typ), [`paper/main_en.pdf`](paper/main_en.pdf)), junto con generadores bilingües de figuras y tablas (`--lang es|en|all`) a partir de los archivos congelados.
- **Pruebas formales en Lean 4.36.0** ([`lean/`](lean/)): `1,825` líneas en 6 módulos (`CegisBellman2D/`), `0 sorry` y `0` axiomas propios (verificado por [`lean/CheckAxioms.lean`](lean/CheckAxioms.lean), únicamente `[propext, Classical.choice, Quot.sound]`).
- **Base de Confianza Mínima (TCB) en Rust sin `libm`** ([`rust_verifier/`](rust_verifier/)): verificador Branch-and-Bound 2D/3D diádico sin dependencias de `libm` ni crates externos.
- **Auditor independiente en Python puro** ([`auditor/audit_standalone.py`](auditor/audit_standalone.py)): cero dependencias externas (solo librería estándar), con soporte para la DLL Rust y modo `Decimal` de 50 dígitos.
- **Suite congelada de 7 certificados** ([`certificates/cegis_certificates.json.xz`](certificates/cegis_certificates.json.xz)) y **batería de mutaciones adversarias** ([`tests/test_audit_mutations.py`](tests/test_audit_mutations.py)).

> El código propietario de síntesis CEGIS-LP y solvers VFI 2D de la aplicación `AegisEcon` **no** se incluye ni es necesario para auditar los certificados, reproducir las tablas/figuras ni verificar los teoremas formales.

---

## Integridad Criptográfica

| Artefacto | SHA-256 |
|---|---|
| `certificates/cegis_certificates.json.xz` | `c0472723dc1e6792e7f426cd944492eb681cfe7360194bb810c7ea6ed616a5bc` |
| Payload JSON canónico (`models`, 7 casos) | `0df63ddeb407eebf46beff694c9ef44d1840f1561f7019dc0b04c389b101f977` |

---

## Guía de Auditoría Externa

```powershell
# 1. Compilar la TCB Rust sin libm
python rust_verifier/build.py

# 2. Pipeline integral end-to-end (Rust tests + zero-libm + 7/7 Rust y Decimal 50d + mutaciones + Lean 4 + PDFs ES/EN)
python verify_all.py
```

---

## Licencia

Distribuido bajo licencia MIT. Ver [`LICENSE`](LICENSE).
