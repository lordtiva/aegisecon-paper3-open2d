#figure(
  table(
    columns: (1.20fr, 1.35fr, 2.15fr, 1.50fr),
    inset: 4.8pt,
    align: left,
    stroke: 0.45pt + luma(160),
    fill: (x, y) => if y == 0 { rgb("#0b2c4d") } else if calc.even(y) { rgb("#f6f9fc") } else { white },
    table.header(
      text(fill: white, weight: "bold", size: 8.1pt)[Result / Section],
      text(fill: white, weight: "bold", size: 8.1pt)[Object / Domain],
      text(fill: white, weight: "bold", size: 8.1pt)[Bound or Property],
      text(fill: white, weight: "bold", size: 8.1pt)[Certification Method],
    ),
    [#text(size: 7.7pt)[Theorem 1 (4.3)]], [#text(size: 7.7pt)[5D $arrow.r$ 2D+3D Decomposition]], [#text(size: 7.7pt)[Exact reduction via scalar portfolio $a(K',f',omega)$ and $C^1$ concave envelope $Phi_j (R)$]], [#text(size: 7.7pt)[Lean 4.36.0 (`TwoStageBellman.lean`, `0 sorry`) + Rust TCB/intervals]],
    [#text(size: 7.7pt)[Lemma 1 (4.1)]], [#text(size: 7.7pt)[Portfolio monotonicity]], [#text(size: 7.7pt)[$phi_omega < sqrt(R_(0,omega) \/ psi_omega)$, $h(phi_omega) < 1$, $1 - phi_omega \/ (R_(0,omega) + psi_omega phi_omega^2) > 0 arrow.r.double partial_(K') a > 0, thin partial_(f') a > 0$]], [#text(size: 7.7pt)[Lean 4.36.0 (`Lemma1Portfolio.lean`, `0 sorry`) + IEEE-754 intervals]],
    [#text(size: 7.7pt)[Lemma 2 (4.2)]], [#text(size: 7.7pt)[Global Markov tail without controls]], [#text(size: 7.7pt)[$min{Psi_"2slope"(C_G,C_B), Psi_"tail"^"log"}$, $K_"inv" >= Y_("def",max) \/ (1 - q)$; $500 times$ decoupling (`target_mult = 2.50`)]], [#text(size: 7.7pt)[Lean 4.36.0 (`Lemma2MarkovTail.lean`, `0 sorry`) + 1D/2D Rust B&B]],
    [#text(size: 7.7pt)[1D $arrow.r$ 2D Regression (6.3)]], [#text(size: 7.7pt)[`autarky_regression` (`autarky_1d`)]], [#text(size: 7.7pt)[Exact $f equiv 0$ reproduction: $T_"cert" = 5$, $m_infinity = 21.1147$, $d_"stay" = 24.3100$]], [#text(size: 7.7pt)[1D CEGIS-LP + 50d `Decimal` (pure Python)]],
    [#text(size: 7.7pt)[Theorem 2 (4.4, 7.1–7.2)]], [#text(size: 7.7pt)[5 open deterministic cases (`prosperity_only`)]], [#text(size: 7.7pt)[$T_"ns" = 4$, $T_"cert,det" in {4,5}$, $W > Psi_"def"$, strict `TAG_BAD_EXIT` exclusion ($max "ub"_"bad" <= -5.99 times 10^(-7)$); $+9.6%$ overhang in `case2` ($max "ub"_"bad" = -4.22 times 10^(-5)$)]], [#text(size: 7.7pt)[Lean 4.36.0 (`Doob2D.lean`, `0 sorry`) + `libm`-free Rust DLL (2D/3D B&B) + 50d `Decimal`]],
    [#text(size: 7.7pt)[Theorem 2 (4.4, 7.3)]], [#text(size: 7.7pt)[`case3_markov_ss_th150` (`global_unconditional`)]], [#text(size: 7.7pt)[$cal(D)_"SS" (0.10, 0.15, 0.28)$, $p_"rev" = 0.08$: $T_min = 7$, $E_(tau,"ub") = 26.40$ ($T_0^* = 12$), $W > Psi_"def" + 1.285$]], [#text(size: 7.7pt)[Lean 4.36.0 (`Doob2D.lean`, `0 sorry`) + Rust DLL (`TAG_ALL` + tails) + 50d `Decimal`]],
    [#text(size: 7.7pt)[VFI Exploration (5)]], [#text(size: 7.7pt)[Benchmarks A & B ($theta in {1.50, 1.25, 1.125}$)]], [#text(size: 7.7pt)[Opening paradox $S_"open" (0) > S_"aut"$, Relief vs. Reform ($+15%$–$20% thin A_G$), sign bifurcation in $p_"rev"$]], [#text(size: 7.7pt)[Two-stage 2D VFI (numerical exploration)]],
    [#text(size: 7.7pt)[Audit (8.2)]], [#text(size: 7.7pt)[7/7 frozen archive + mutations]], [#text(size: 7.7pt)[7/7 [PASS] Rust DLL (69.80 s) and 50d `Decimal` (0.33 s); 7/7 historical mutations + `test_audit_mutations.py` rejected]], [#text(size: 7.7pt)[`auditor/audit_standalone.py` + SHA-256]],
  ),
  caption: [Complete epistemological map of Paper 3: strict boundary between mechanized analytical proofs (Lean 4.36.0, `0 sorry`, 0 custom axioms), continuous interval certification (`libm`-free Rust DLL and 50d `Decimal`), and numerical exploration (2D VFI).],
) <tab:epistemo>
