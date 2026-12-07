#figure(
  table(
    columns: (1.20fr, 1.35fr, 2.15fr, 1.50fr),
    inset: 4.8pt,
    align: left,
    stroke: 0.45pt + luma(160),
    fill: (x, y) => if y == 0 { rgb("#0b2c4d") } else if calc.even(y) { rgb("#f6f9fc") } else { white },
    table.header(
      text(fill: white, weight: "bold", size: 8.1pt)[Resultado / Sección],
      text(fill: white, weight: "bold", size: 8.1pt)[Objeto / Dominio],
      text(fill: white, weight: "bold", size: 8.1pt)[Cota o Propiedad],
      text(fill: white, weight: "bold", size: 8.1pt)[Método de Certificación],
    ),
    [#text(size: 7.7pt)[Teorema 1 (4.3)]], [#text(size: 7.7pt)[Descomposición 5D $arrow.r$ 2D+3D]], [#text(size: 7.7pt)[Reducción exacta vía cartera escalar $a(K',f',omega)$ y envolvente cóncava $C^1$ $Phi_j (R)$]], [#text(size: 7.7pt)[Lean 4.36.0 (`TwoStageBellman.lean`, `0 sorry`) + TCB Rust/intervalos]],
    [#text(size: 7.7pt)[Lema 1 (4.1)]], [#text(size: 7.7pt)[Monotonicidad de cartera]], [#text(size: 7.7pt)[$phi_omega < sqrt(R_(0,omega) \/ psi_omega)$, $h(phi_omega) < 1$, $1 - phi_omega \/ (R_(0,omega) + psi_omega phi_omega^2) > 0 arrow.r.double partial_(K') a > 0, thin partial_(f') a > 0$]], [#text(size: 7.7pt)[Lean 4.36.0 (`Lemma1Portfolio.lean`, `0 sorry`) + intervalos IEEE-754]],
    [#text(size: 7.7pt)[Lema 2 (4.2)]], [#text(size: 7.7pt)[Cola global Markoviana sin cepo]], [#text(size: 7.7pt)[$min{Psi_"2slope"(C_G,C_B), Psi_"tail"^"log"}$, $K_"inv" >= Y_("def",max) \/ (1 - q)$; desacople $500 times$ (`target_mult = 2.50`)]], [#text(size: 7.7pt)[Lean 4.36.0 (`Lemma2MarkovTail.lean`, `0 sorry`) + B&B 1D/2D Rust]],
    [#text(size: 7.7pt)[Regresión 1D $arrow.r$ 2D (6.3)]], [#text(size: 7.7pt)[`autarky_regression` (`autarky_1d`)]], [#text(size: 7.7pt)[Reproducción exacta $f equiv 0$: $T_"cert" = 5$, $m_infinity = 21.1147$, $d_"stay" = 24.3100$]], [#text(size: 7.7pt)[CEGIS-LP 1D + `Decimal` 50d (Python puro)]],
    [#text(size: 7.7pt)[Teorema 2 (4.4, 7.1–7.2)]], [#text(size: 7.7pt)[5 casos abiertos deterministas (`prosperity_only`)]], [#text(size: 7.7pt)[$T_"ns" = 4$, $T_"cert,det" in {4,5}$, $W > Psi_"def"$, exclusión estricta de `TAG_BAD_EXIT` ($max "ub"_"bad" <= -5.99 times 10^(-7)$); overhang $+9.6%$ en `case2` ($max "ub"_"bad" = -4.22 times 10^(-5)$)]], [#text(size: 7.7pt)[Lean 4.36.0 (`Doob2D.lean`, `0 sorry`) + Rust DLL (B&B 2D/3D, sin `libm`) + `Decimal` 50d]],
    [#text(size: 7.7pt)[Teorema 2 (4.4, 7.3)]], [#text(size: 7.7pt)[`case3_markov_ss_th150` (`global_unconditional`)]], [#text(size: 7.7pt)[$cal(D)_"SS" (0.10, 0.15, 0.28)$, $p_"rev" = 0.08$: $T_min = 7$, $E_(tau,"ub") = 26.40$ ($T_0^* = 12$), $W > Psi_"def" + 1.285$]], [#text(size: 7.7pt)[Lean 4.36.0 (`Doob2D.lean`, `0 sorry`) + Rust DLL (`TAG_ALL` + colas) + `Decimal` 50d]],
    [#text(size: 7.7pt)[Exploración VFI (5)]], [#text(size: 7.7pt)[Benchmarks A y B ($theta in {1.50, 1.25, 1.125}$)]], [#text(size: 7.7pt)[Paradoja de apertura $S_"open" (0) > S_"aut"$, Quita vs. Reforma ($+15%$–$20% thin A_G$), bifurcación de signo en $p_"rev"$]], [#text(size: 7.7pt)[VFI 2D dos etapas (exploración numérica)]],
    [#text(size: 7.7pt)[Auditoría (8.2)]], [#text(size: 7.7pt)[Archivo congelado 7/7 + mutaciones]], [#text(size: 7.7pt)[7/7 [PASS] Rust DLL (69.80 s) y Python `Decimal` 50d (0.33 s); 7/7 mutaciones históricas + batería `test_audit_mutations.py` rechazadas]], [#text(size: 7.7pt)[`auditor/audit_standalone.py` + SHA-256]],
  ),
  caption: [Mapa epistemológico completo del Paper 3: delimitación estricta entre demostraciones analíticas mecanizadas (Lean 4.36.0, `0 sorry`, 0 axiomas propios), certificación continua por intervalos (Rust DLL sin `libm` y `Decimal` 50d) y exploración numérica (VFI 2D).],
) <tab:epistemo>
