// ============================================================================
// Main Manuscript (Typst — English):
// Debt Traps, Capital Flight, and Minimum Viable Scale:
// Certified Two-Dimensional Bellman Barriers under Country Risk
// and Political Volatility
// ============================================================================

#import "style.typ": *

#show: aegisecon_paper.with(
  title: "Debt Traps, Capital Flight, and Minimum Viable Scale: Certified Two-Dimensional Bellman Barriers under Country Risk and Political Volatility",
  subtitle: [Exact Two-Stage Decomposition, CEGIS-LP Synthesis over Dyadic Triangulations, and `libm`-Free Deterministic Verification],
  short_title: [Debt Traps, Capital Flight, and Minimum Viable Scale ($d=2$)],
  paper_num: 3,
  lang: "en",
  date_str: "December 2026",
  repo_slug: "aegisecon-paper3-open2d",
  abstract: [
    Why can opening the capital account in an economy with increasing returns simultaneously *expand* the rentier capital-flight trap for undercapitalized countries ($S_"open" (0) > S_"aut"$), enable a leveraged *Big Push* inside the productive corridor $M$, and bifurcate the optimal response to political risk between precautionary flight into physical capital and massive capital flight? In this paper we extend certified Bellman barrier theory from one to two continuous state variables $(K_t, f_t) in RR_(>0) times RR$ coupled to a Markovian political regime $omega_t in {G, B}$, incorporating sovereign debt with rational spread $Q(K',f',omega)$, pure proportional collateral ($kappa_0 = 0$), sudden stops ($phi_B << phi_G$), liquid foreign assets ($f > 0$ at rate $r_s$), and an Arellano-style autarkic default option ($chi_"def" = 0.15$). Overcoming the curse of dimensionality, we deliver four main contributions: *(i)* we prove analytically the **exact two-stage decomposition** (5D $arrow.r$ 2D + 3D) via the scalar portfolio $a(K',f',omega)$ and its closed concave envelope $Phi_j (R)$ (Theorem 1), alongside closed interval conditions for monotonicity (Lemma 1) and a global Markovian tail envelope without an artificial cap $overline(f)_"cap"$ (Lemma 2); *(ii)* in 2D VFI exploration on *MVS-Open* and *Argentina* ($theta in {1.50, 1.25, 1.125}$), we document the Asymmetric Financial Opening Paradox, the Relief vs. Reform trade-off under debt overhang (at $(0.10, -0.123)$, escape via debt relief $Delta f = +0.0167$ or $+15%$–$+20%$ productivity reform in $A_G$), and the political sign bifurcation as $p_"rev": 0 arrow.r 0.20$; *(iii)* we certify **7 frozen cases** via affine triangulations, deterministic `libm`-free Rust `DyadicTri` Branch-and-Bound, and witness `GridEw2D` (exact 1D $arrow.r.hook$ 2D regression at $T_"cert" = 5$, five open deterministic cases at $T_"ns" = 4$ including $+9.6%$ inherited debt overhang above collateral, and the stochastic Markovian Sudden Stop case on $cal(D)_"SS" (0.10, 0.15, 0.28)$ with unconditional Doob bound $E_(tau,"ub") = 26.40$ and zero default); and *(iv)* we validate the frozen archive in the zero-trust auditable public layer (`7/7 [PASS]` in Rust DLL and 50d `Decimal`) plus rejection of adversarial mutations, and mechanize all analytical proofs (Lemma 1, Lemma 2, Theorem 1, Theorem 2) in Lean 4.36.0 / Mathlib (`1825` lines across 6 modules, `0 sorry`, 0 custom axioms).
  ],
  jel: [`F34`, `F41`, `O11`, `O41`, `H63`, `C61`.],
  keywords: [Debt traps, capital flight, sudden stop, 2D Skiba points, Bellman barriers, two-stage decomposition, CEGIS-LP, dyadic triangulations, Doob optional stopping, interval arithmetic.],
)

// ============================================================================
// SECTION 1: INTRODUCTION AND EPISTEMOLOGICAL MAP
// ============================================================================
= Introduction and Epistemological Map

In emerging economies subject to increasing returns to scale, international financial opening promises to accelerate capital accumulation through external borrowing, yet often coexists with recurrent capital flight, debt overhang, and sudden stops. This paper is the third installment of the AegisEcon Research Series, building on the First-Passage Bellman Barriers (FPBB) framework of Milei and Reidel (2026) for the one-dimensional *Minimum Viable Scale* (MVS) model and continued in Segura (2026a, Paper 1/4) and Segura (2026b, Paper 2/4), where we developed CEGIS-LP synthesis ($d = 1$) to certify survival trajectories under productive spending, firm fragmentation, and *Red Queen* dynamics.

Whereas in a closed economy ($d = 1$) household savings can only flow into domestic physical capital $K_t$—so political volatility triggers a *precautionary flight to safety* by accumulating more capital to cross the Skiba threshold—in an open economy ($d = 2$) the simultaneous presence of liquid foreign assets ($f_t > 0$) and sovereign debt with country risk ($f_t < 0$) introduces a fundamentally new intertemporal arbitrage and credit-discipline channel. The central question we answer is: *under what structural conditions does opening the capital account finance a safe takeoff from the vulnerable corridor $M$ without sovereign default or rentier capital flight abroad, and how can we mathematically certify such finite-time escape over the entire 2D continuum $(K, f)$?*

== Four Structural Contributions

The manuscript articulates four concrete contributions in economic theory, numerical exploration, continuous certification algorithms, and reproducible scientific computing:

1. *Analytical two-stage open-economy theory (Section 4):* We reduce the 5D Bellman operator $(K, f, K', f', L)$ to an exact coupled **2D + 3D** problem (Theorem 1) by introducing the post-decision scalar portfolio $a(K', f', omega) = K' + Q(K', f', omega) f'$ and the closed $C^1$ concave envelope $Phi_j (R)$. We establish interval-checkable sufficient conditions for strict monotonicity $partial_(K') a > 0, thin partial_(f') a > 0$ even along the collateral boundary (Lemma 1), and derive a global Markovian tail envelope without any artificial cap $overline(f)_"cap"$ (Lemma 2), coupling $(C_G, C_B)$ via $(I - beta P) C >= gamma$ and splitting dominance over autarkic default at $K_"inv" >= Y_("def",max)\/(1 - q)$.
2. *2D VFI Exploration on MVS-Open and Argentina Benchmarks (Section 5):* We numerically solve the two-stage model across $theta in \{1.50, 1.25, 1.125\}$, uncovering three economic findings: *(a)* the **Asymmetric Financial Opening Paradox** ($S_"open" (0) > S_"aut"$ due to rentier flight without default, rescuable only via repatriation $f_0 > 0$); *(b)* the **Relief vs. Reform trade-off** under debt overhang (at $(0.10, -0.123)$ for Argentina $theta=1.25$, escape via debt relief $Delta f = +0.0167$ or $+15%$–$+20%$ productivity reform in $A_G$, versus arithmetic insolvency unrecoverable without relief at $(0.06, -0.220)$); and *(c)* the **political sign bifurcation** as reversal risk rises $p_"rev": 0 arrow.r 0.20$ (precautionary flight $Delta K'_G > 0$ at takeoff vs. massive capital flight $Delta K'_G < 0, thin Delta f'_G > 0$ in the mature zone for $theta in \{1.25, 1.125\}$).
3. *2D Engine and 7 Frozen Certificates (Sections 6 and 7):* We pair a sparse CEGIS-LP synthesizer (`highspy` / incremental Active-Set) with a `libm`-free pure-Rust TCB verifier over affine `Mesh2D`, dyadic triangles `DyadicTri`, and 2D witness `GridEw2D`. After passing the exact 1D $arrow.r.hook$ 2D regression test (`autarky_regression`, $T_"cert" = 5$), we certify **5 open deterministic cases** (`prosperity_only`, $T_"ns" = 4$, $T_"cert,det" in \{4, 5\}$, including sensitivity $theta in \{1.50, 1.25, 1.125\}$ and $+9.6%$ inherited debt overhang above collateral) plus **Case 3 Markovian Sudden Stop** (`global_unconditional`, $cal(D)_"SS" (0.10, 0.15, 0.28)$, unconditional Doob bound $E_(tau,"ub") = 26.40$, and zero default $W > Psi_"def" + 1.285$).
4. *`libm`-free independent audit and epistemological transparency (Section 8):* We freeze `certificates/cegis_certificates.json.xz` in the zero-trust auditable public layer (`7/7 [PASS]` in Rust DLL and 50d `Decimal`), validate deterministic rejection of adversarial mutations (`tests/test_audit_mutations.py`), delineate the TCB boundary, and mechanize all analytical proofs in Lean 4.36.0 (`1825` lines across 6 modules, `0 sorry`, 0 custom axioms).

== Epistemological Map

Following the zero-trust discipline of the series, Table 1 explicitly separates statements resting on analytical proofs mechanized in Lean 4.36.0 (`0 sorry`, 0 custom axioms), guarantees from `libm`-free Rust and 50d `Decimal` interval arithmetic, and results from 2D VFI numerical exploration.

#include "tables/en/tab1_epistemic_map.typ"

// ============================================================================
// SECTION 2: RELATED LITERATURE
// ============================================================================
= Related Literature

This work bridges three literatures that rarely converge in a unified framework of formal guarantees: non-convex poverty traps, sovereign debt with sudden stops, and continuous verification of nonlinear dynamical systems.

== Poverty Traps, Skiba Separatrices, and Leveraged Big Push

Since Skiba (1978), Majumdar and Mitra (1982), and Dechert and Nishimura (1983), locally increasing-returns technologies generate multiple basins of attraction separated by an indifference threshold (Skiba point). While the classical literature focused on qualitative characterizations or grid simulations in closed economies (Kamihigashi & Roy, 2007; Wagener, 2003; Kraay & McKenzie, 2014), Milei and Reidel (2026) and Segura (2026a, 2026b) showed that explicit finite-time bounds can be certified via Bellman barriers. Opening the economy to external credit and saving turns the scalar Skiba point into a *two-dimensional separatrix* $S(f)$ in the $(K, f)$ plane: the option to save in safe foreign assets raises the value of productive liquidation (*rentier flight*), shifting $S_"open" (0) > S_"aut"$ even as external debt enables a leveraged *Big Push* inside corridor $M$.

== Sovereign Debt, Default, Debt Overhang, and Sudden Stops

Modeling sovereign default as a strategic option with financial exclusion and productivity penalties stems from Eaton and Gersovitz (1981) and Arellano (2008). Our model adopts a 1D Markovian autarkic default option coupled under $P$ with TFP penalty $chi_"def" = 0.15$, combined with a convex rational spread $Q(K', f', omega)$ penalizing leverage $D'\/K'$ and capturing Krugman's (1988) debt overhang. Likewise, the abrupt contraction of the proportional collateral limit $phi_G = 0.45 arrow.r phi_B = 0.10$ formalizes Mendoza's (2010) sudden-stop mechanism, geometrically showing why no rectangle $[b_K, h_K) times [b_f, overline(f)]$ can be positively invariant under stress if it admits debt $D > phi_B b_K$ (i.e., $f < -phi_B b_K$).

== Curse of Dimensionality and the 5D $arrow.r$ 2D + 3D Split

In formal verification of dynamical systems, continuous barrier certificates (Prajna et al., 2007; Ravanbakhsh & Sankaranarayanan, 2019) suffer exponential combinatorial blowup as state-action dimension grows: verifying the Bellman inequality over $(K, f, K', f', L)$ via direct Branch-and-Bound requires subdividing boxes in $RR^5$, which is intractable under strict interval arithmetic. Our exact decomposition via scalar portfolio $a(K', f', omega)$ breaks this barrier by reducing verification to Stage 1 in 2D $(K', f')$ and Stage 2 in 3D $(K, f, L)$ via the closed concave envelope $Phi_j (R)$, preserving `libm`-free IEEE-754 determinism without neural approximations.

// ============================================================================
// SECTION 3: THE OPEN-ECONOMY MODEL
// ============================================================================
= The Open-Economy Model $(K_t, f_t, omega_t)$

We consider a discrete-time small open economy with infinite horizon and discount factor $beta in (0, 1)$. At each period $t >= 0$, the continuous state consists of productive physical capital $K_t > 0$ and net foreign financial assets $f_t in RR$ ($f_t > 0$ denotes liquid foreign assets; $f_t < 0$ denotes net external debt $D_t = -f_t > 0$), together with a Markovian political regime $omega_t in Omega = {G, B}$ with transition matrix $P = [p_(omega omega')]$ parameterized by $p_"rev" = Pr(G arrow.r B)$ and $p_"ref" = Pr(B arrow.r G)$.

== Dyadic CES Technology, Budget, Rational Spread, and Collateral

The representative household chooses consumption $c_t > 0$, labor $L_t in [0, 1)$, next-period capital $K' > 0$, and next-period foreign position $f' in RR$, valuing flows via separable logarithmic utility:
$ u(c, L) = eta ln c + (1 - eta) ln(1 - L), #h(16pt) eta in (0, 1). $ <eq:utility>
Domestic production uses the harmonic CES increasing-returns technology:
$ F_(A_omega)(K, L) = A_omega ( (2 K L) / (K + L) )^theta, #h(16pt) theta in {1.50, 1.25, 1.125}, $ <eq:ces>
with depreciation $delta = 1 - q in (0, 1)$ ($q = 0.92 arrow.r.double delta = 0.08$). Available resources before choosing the future portfolio equal:
$ R_omega (K, f, L) = q K + f + F_(A_omega)(K, L). $ <eq:resources>

In the capital account, we introduce the **post-decision scalar portfolio** $a(K', f', omega) := K' + Q(K', f', omega) f'$, so the budget constraint reads $c + a(K', f', omega) = R_omega (K, f, L)$. The unit bond price $Q(K', f', omega)$ is strictly rational (free of transcendental functions):
$ Q(K', f', omega) = cases(
  q_s := (1 + r_s)^(-1) & "if" f' >= 0,
  [ R_(0,omega) + psi_omega ( D' / K' )^2 ]^(-1) & "if" f' < 0 thin (D' = -f' > 0),
) $ <eq:bond_price>
where $R_(0,omega) := 1 + r^* + s_(0,omega)$ sums the risk-free world rate $r^*$ and baseline sovereign spread $s_(0,omega)$, while $psi_omega >= 0$ measures quadratic spread sensitivity to leverage $D'\/K'$. To guarantee compactness of asymptotic value, we impose impatience on foreign saving: $beta (1 + r_s) < 1$. Borrowing is subject to a pure proportional collateral constraint ($kappa_0 = 0$):
$ f' >= -phi_omega K', #h(16pt) omega in {G, B}, $ <eq:collateral>
where $phi_B << phi_G$ captures a sudden stop upon transitioning into the adverse regime $B$.

== Arellano-Style Sovereign Default Option ($V_"def"$ 1D Markovian)

Following Arellano (2008), in any period the planner may elect sovereign default, repudiating debt $f_t < 0$ and permanently entering financial autarky ($f equiv 0$) with proportional productivity penalty $(1 - chi_"def") A_omega$ ($chi_"def" = 0.15$) coupled under the same Markov chain $P$:
$ V_"def" (K, omega) = max_(K' > 0, thin L in [0, 1)) { u(q K + F_((1 - chi_"def") A_omega)(K, L) - K', L) + beta sum_(omega' in Omega) p_(omega omega') V_"def" (K', omega') }. $ <eq:vdef>
The full open-economy planner problem satisfies:
$ V(K, f, omega) = max { V_"rep" (K, f, omega), thin V_"def" (K, omega) }, $ <eq:v_total>
where $V_"rep"$ is the repayment value subject to $f' >= -phi_omega K'$ and $c = R_omega (K, f, L) - a(K', f', omega) > 0$.

== Calibration and Note on Dyadic Exponents

Table 2 summarizes the complete calibration of both benchmarks: **Benchmark A (`MVS_Abierta` / MVS-Open)**, extending the canonical economy of Milei and Reidel (2026) and Segura (2026a, 2026b), and **Benchmark B (`Argentina`)**, calibrated as an emerging economy with a higher world rate ($r^* = 0.040$, $r_s = 0.030$), lower patience ($beta = 0.95$), steeper spreads ($s_0 = (0.030, 0.200)$), and an extreme sudden stop ($phi_B = 0.05$).

#include "tables/en/tab2_calibration.typ"

#obs_box([Remark 1 (`libm`-free dyadic exponents and rescaling via $A_("rep")(theta)$)])[
  Restricting $theta in \{1.50, 1.25, 1.125\} = \{12\/8, 10\/8, 9\/8\}$ allows every power $x^theta$ to be evaluated via multiplications and successive square roots ($x dot sqrt(x)$, $x dot sqrt(sqrt(x))$, $x dot sqrt(sqrt(sqrt(x)))$) directly supported by IEEE-754 without invoking `libm`. To compare different $theta$ values economically while preserving distance from the physical existence threshold, we rescale $A_G (theta)$ by the exact repulsor $A_"rep" (theta, delta)$: in Benchmark A, $A_G (theta) = 0.775739 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$ and $A_B (theta) = 0.450000 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$; in Benchmark B, $A_0 (theta) = 1.45 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$, with $A_G = A_0 (theta) dot 0.20^(0.25) dot 0.80$ and $A_B = A_0 (theta) dot 0.20^(0.25) dot 0.45 dot 2^(-(theta - 1))$.
]

// ============================================================================
// SECTION 4: ANALYTICAL THEORY
// ============================================================================
= Analytical Theory: Two-Stage Decomposition, Regularity, and Markovian Tails

This section establishes the four analytical pillars underpinning both VFI exploration, the Rust verifier, and the Lean 4.36.0 mechanized formalization.

== Physical Repulsor $A_"rep" (theta)$ and Portfolio Monotonicity (Lemma 1)

For fixed $L = 1$, the physical steady-state equation $delta K = A (2K\/(K+1))^theta$ admits positive roots if and only if $A > A_"rep" (theta, delta) := (delta) / (2^theta) (theta^theta) / ((theta - 1)^(theta - 1))$ (at $theta = 1.50, delta = 0.08$, $A_"rep" = 0.073484692283$). On the capital account, quadratic spread nonlinearity could induce debt-Laffer curves where issuing more debt $D'$ reduces current resources $Q D'$, or even flip the sign of $partial_(K') a$. The next lemma rules out this pathology under three closed inequalities.

#thm_box([Lemma 1 (Spread regularity and strict portfolio monotonicity)])[
  For each regime $omega in \{G, B\}$ with $kappa_0 = 0$, $R_(0,omega) > 0$, $psi_omega >= 0$, and $phi_omega >= 0$, define $h(phi_omega) := (2 psi_omega phi_omega^3) / ((R_(0,omega) + psi_omega phi_omega^2)^2)$. If the following hold simultaneously:
  $ "(i) " phi_omega < sqrt(R_(0,omega) \/ psi_omega) " (if " psi_omega > 0")", #h(16pt) "(ii) " h(phi_omega) < 1, #h(16pt) "(iii) " 1 - (phi_omega) / (R_(0,omega) + psi_omega phi_omega^2) > 0, $ <eq:lemma1>
  then over the entire collaterally feasible set $\{(K', f') : K' > 0, thin f' >= -phi_omega K'\}$, portfolio $a(K', f', omega)$ is strictly increasing in both arguments ($partial_(K') a > 0$ and $partial_(f') a > 0$) and strictly positive along the collateral boundary $f' = -phi_omega K'$ ($a(K', -phi_omega K', omega) > 0$ for all $K' > 0$).
]

#proof_box_en([
  For $f' >= 0$, $a = K' + q_s f'$, so $partial_(K') a = 1 > 0$ and $partial_(f') a = q_s > 0$. For $-phi_omega K' <= f' < 0$, let $x := D'\/K' = -f'\/K' in (0, phi_omega]$ and $g(x) := R_(0,omega) + psi_omega x^2$. Then $a(K', -D', omega) = K' - D'\/g(x)$. Differentiating with respect to $D'$ (with $f' = -D'$):
  $ partial_(f') a = -partial_(D') a = (g(x) - 2 psi_omega x^2) / (g(x)^2) = (R_(0,omega) - psi_omega x^2) / (g(x)^2). $
  Since $x <= phi_omega < sqrt(R_(0,omega)\/psi_omega)$, the numerator is strictly positive, hence $partial_(f') a > 0$. With respect to $K'$:
  $ partial_(K') a = 1 - (2 psi_omega x^3) / (g(x)^2) = 1 - h(x). $
  Since $h'(x) = (2 psi_omega x^2 (3 R_(0,omega) - psi_omega x^2)) / (g(x)^3) > 0$ for all $x in (0, sqrt(R_(0,omega)\/psi_omega))$, $h(x) <= h(phi_omega) < 1$, implying $partial_(K') a > 0$. Finally, on the edge $f' = -phi_omega K'$, $a(K', -phi_omega K', omega) = K' [1 - phi_omega \/ (R_(0,omega) + psi_omega phi_omega^2)] > 0$ by condition (iii).
])

== Global Markovian Tail Envelope without Artificial Cap (Lemma 2)

In a closed economy ($d=1$), it suffices to bound the asymptotic growth of $V$ via a logarithmic ceiling in $K$. In an open economy ($d=2$), a household can accumulate unbounded foreign wealth $f arrow.r +infinity$, so a global upper bound $Psi_omega (K, f)$ must dominate the Bellman operator for all $a >= a_("tail,min",omega)$ without imposing any artificial cap $overline(f)_("cap")$. We combine a two-slope linear envelope $Psi_("2slope")(K, f, omega)$ with the exact logarithmic ceiling of augmented wealth $Psi_("tail")^("log")(a)$.

#thm_box([Lemma 2 (Global Markovian tail envelope and dominance over default)])[
  Assume $beta (1 + r_s) < 1$, $r_s > 0$, $R_(0,omega) >= 1 + r_s$, and $phi_(max) := max_omega phi_omega < 1 + r_s$. Let $Y_(max) := (max_omega A_omega) 2^theta$, $Y_("def",omega) := (1 - chi_("def")) A_omega 2^theta$, $Y_("def",max) := max_omega Y_("def",omega)$, and $q_s := (1 + r_s)^(-1)$.
  1. *(Global logarithmic ceiling):* With $tilde(W)(K, f) := q K + f + (1 + r_s) / (r_s) Y_(max)$ and $C_("tail") := (eta) / (1 - beta)[ln(1 - beta) + (beta) / (1 - beta)ln(beta(1 + r_s))]$, the function $Psi_("tail")^("log")(K, f) := (eta) / (1 - beta)ln tilde(W)(K, f) + C_("tail")$ satisfies $cal(T)_("rep") Psi_("tail")^("log") <= Psi_("tail")^("log")$ for all $(K, f)$ with $f >= -phi_omega K$, and every future state satisfies $tilde(W)(K', f') <= a\/q_s + (1 + r_s) / (r_s) Y_(max)$.
  2. *(Coupled Markovian linear tail):* Given a slope $m > 0$ such that $m_1 := m(1 + r_s)$, $m_d := m(1 + r_s - phi_(max)) > 0$, $delta_("def") := 1 - beta q > 0$, and $delta_("eff") := (1 - beta q) - ((1 - beta(1 + r_s))) / (1 + r_s) phi_(max) > 0$, let $Psi_("2slope")(K, f, omega) := m((1 + r_s) K + f) + C_omega$, where $(C_G, C_B)$ solves the coupled system $(I - beta P) C >= gamma_1$ with
     $ gamma_(1,omega) := eta ln((eta) / (beta m_1)) - eta + sup_(K >= 0, thin L in [0, 1)) \{ m_1 (beta F_(A_omega)(K, L) - delta_("eff") K) + (1 - eta) ln(1 - L) \}. $
     Then $cal(T)_("rep") Psi_("2slope") <= Psi_("2slope")$ for all $f >= -phi_omega K$, $EE[Psi_("2slope")(K', f', omega') | omega] <= m_1 a + overline(C)_omega$ (with $overline(C)_omega := sum_(omega') p_(omega omega') C_(omega')$), and the envelope $min\{Psi_("2slope"), Psi_("tail")^("log")\}$ globally bounds $V_("rep")$.
  3. *(Split dominance over default):* If $K_("inv")(1 - q) >= Y_("def",max)$, $Psi_("def")(K, omega) <= m_d K + C_omega$ holds on $[0, K_("inv")]$ (with $Psi_("def")(0, omega) <= C_omega$), and $(C_G, C_B)$ also satisfies $(I - beta P) C >= gamma_2^("outer")$ with
     $ gamma_(2,omega)^("outer") := eta ln((eta) / (beta m_d)) - eta + m_d (beta Y_("def",omega) - delta_("def") K_("inv")), $
     then $Psi_("def")(K, omega) <= m_d K + C_omega <= Psi_("2slope")(K, f, omega)$ for all $K > 0$ and all $f >= -phi_(max) K$.
]

#proof_box_en([
  For item 2, if $f' >= 0$ then $a = K' + q_s f' arrow.r.double (1 + r_s)K' + f' = (1 + r_s)a$; if $-phi_omega K' <= f' < 0$, since $R_(0,omega) + psi_omega (D'\/K')^2 >= R_(0,omega) >= 1 + r_s$, we get $Q <= q_s$ and thus $a = K' + Q f' >= K' + q_s f'$, so $(1 + r_s)K' + f' <= (1 + r_s)a$ across the entire feasible domain. Hence $EE[Psi_("2slope")(K', f', omega') | omega] <= m_1 a + overline(C)_omega$. Maximizing $eta ln(R_omega - a) + beta m_1 a$ over $a$ yields $c^* = eta\/(beta m_1)$ and value $eta ln(eta\/(beta m_1)) - eta + beta m_1 R_omega$. Using $f >= -phi_(max) K$ to bound $(beta m_1 - m)f = -m(1 - beta(1 + r_s))f <= m_1 ((1 - beta(1 + r_s))\/(1 + r_s)) phi_(max) K$ and grouping with $(beta q - 1) m_1 K = -(1 - beta q) m_1 K$ gives $cal(T)_("rep") Psi_("2slope") - Psi_("2slope") <= gamma_(1,omega) + beta overline(C)_omega - C_omega <= 0$. For item 3, $f >= -phi_(max) K$ implies $Psi_("2slope")(K, f, omega) >= m_d K + C_omega$. On $[0, K_("inv")]$ dominance is verified pointwise; for $K > K_("inv")$, since $K_("inv")(1 - q) >= Y_("def",max)$, default utility is bounded by $cal(T)_("def")(m_d K + overline(C)) <= eta ln(eta\/(beta m_d)) - eta + m_d(beta Y_("def",omega) - delta_("def") K) + beta overline(C)_omega <= gamma_(2,omega)^("outer") + beta overline(C)_omega + m_d K <= m_d K + C_omega$.
])

#obs_box([Remark 2 (Markovian tail decoupling and 500× error reduction)])[
  In coupled Markovian regimes (Case 3), truncating the mesh too close to the prosperous steady state artificially couples the leakage of $(C_G, C_B)$ with the mesh interior. Setting the tail multiplier to `target_mult = 2.50` ($K_("hi") = 14.79$, $a_("tail,min") = 9.01$) drops the value difference $Delta V(2.5)$ from $1.2923$ (`mult = 1.12`) to $0.0025$ (`mult = 2.50`), achieving a $>500times$ reduction in tail truncation error without refining the outer mesh.
]

== Theorem 1: Exact Bellman Decomposition 5D $arrow.r$ 2D + 3D

The algorithmic core enabling $d = 2$ certification without neural networks or 5D B&B lies in factoring intertemporal maximization through the scalar portfolio $a$.

#thm_box([Theorem 1 (Exact two-stage decomposition 5D $arrow.r$ 2D + 3D)])[
  Let $Psi = (Psi_G, Psi_B)$ and $J = (J_G, J_B)$ be continuous functions, where each $J_omega : [a_0, a_M] arrow.r RR$ ($a_0 = 0$) is piecewise-linear (PWL) and strictly increasing over knots $0 = a_0 < a_1 < dots < a_M$ with slopes $s_j > 0$. Suppose:
  1. *(Stage 1 in 2D — Discounted future portfolio):* For all $omega in Omega$ and all feasible $(K', f')$ on the mesh ($K' > 0$, $f' >= -phi_omega K'$),
     $ beta sum_(omega' in Omega) p_(omega omega') Psi_(omega')(K', f') <= J_omega (a(K', f', omega)), $ <eq:stage1>
     and for all $a >= a_("tail,min",omega)$ the 1D tail satisfies $beta min\{m_1 a + overline(C)_omega, thin Psi_("tail")^("log")(a)\} <= J_omega (a)$ under Lemma 2.
  2. *(Stage 2 in 3D — Intratemporal choice):* For all feasible $(K, f, L)$ with $R_omega (K, f, L) > a_0$,
     $ (1 - eta) ln(1 - L) + Phi_omega (R_omega (K, f, L)) <= Psi_omega (K, f), $ <eq:stage2>
     where $Phi_omega (R) := max_j Phi_j (R)$ and each segment envelope $Phi_j (R) := max_(a in [a_j, min(a_(j+1), R))) \{ eta ln(R - a) + J_j + s_j (a - a_j) \}$ has a closed-form expression, is strictly concave, and is $C^1$ on $R > a_j$.

  Then $cal(T)_("rep") Psi <= Psi$ across the entire continuous domain; and if $Psi_omega >= Psi_("def",omega)$ over the whole feasible region and its tail, then $V <= Psi$ globally. Symmetrically, if an explicit policy $(K', f', L)$ on `GridEw2D` is **positively invariant** on $M union H$ (enforced by `kp_min_domain` and boundary checks), and its candidate value $W$ satisfies $cal(T)_("rep")^((K',f',L)) W > W$ together with $W > Psi_("def")$ on $M union H$, then $W <= V$ on all of $M union H$.
]

#proof_box_en([
  For any $(K, f, L)$ and any feasible action $(K', f')$ with $a = a(K', f', omega) < R_omega (K, f, L)$, Stage 1 @eq:stage1 (and the tail check on $a >= a_("tail,min",omega)$) implies $beta sum_(omega') p_(omega omega') Psi_(omega')(K', f') <= J_omega (a)$. Adding consumption flow $eta ln(R_omega - a) + (1 - eta)ln(1 - L)$ and maximizing over $a in [a_0, R_omega)$ yields $(1 - eta)ln(1 - L) + max_j Phi_j (R_omega)$, which by @eq:stage2 is bounded by $Psi_omega (K, f)$. On each segment $[a_j, a_(j+1)]$ with $s_j > 0$, $a mapsto eta ln(R - a) + J_j + s_j (a - a_j)$ is strictly concave and attains its unique maximum at $a^* = "clip"(R - eta\/s_j, a_j, a_(j+1))$, so each $Phi_j (R)$ is $C^1$ and concave on $R > a_j$. Upper closure with $Psi_("def")$ follows from $V = max\{V_("rep"), V_("def")\}$. For witness $W$, positive invariance of $(K', f', L)$ on $M union H$ together with $cal(T)_("rep")^((K',f',L)) W > W$ and finite induction along the induced trajectory yields $W <= V^((K',f',L)) <= V$ on $M union H$.
])

== Theorem 2: Stochastic Doob Converse in 2D

To certify finite-time escape from a transit set $M$ into prosperity zone $H$, the verifier operates in two distinct modes depending on problem structure:

#thm_box([Theorem 2 (2D Stochastic Doob Converse — `prosperity_only` and `global_unconditional`)])[
  Let $M subset RR_(>0) times RR$ be the bounded transit band, $H$ the prosperity set, and $W_omega <= V_omega <= Psi_omega$ a certified sandwich on $M union H$ with $W_omega > Psi_("def",omega)$ (guaranteeing strict absence of default on $M union H$). Let $B_omega$ be a Bellman barrier on $M$ with margins $m_infinity := inf_(M times Omega) (W - B) > 0$ and $d_("stay") := sup_(M times Omega) (Psi - B) < infinity$.
  1. *(Deterministic `prosperity_only` mode):* If `TAG_BAD_EXIT` is also strictly excluded ($sup_(M) \{ "ub"_("bad") \} < 0$) so no optimal trajectory starting in $M$ can exit toward $K < b_K$ or $f < b_f$, then $tau_(M^c) = tau_H$ and $tau_H <= T_("cert,det")$ for every $T$ such that $beta^T d_("stay") < m_infinity$. Moreover, if a non-stationary chain $\{V_k, J_k\}_(k=1)^(T_("ns"))$ satisfies the stay-restricted operator $cal(T)_("rep")^M V_(k-1) <= V_k$ on $M$ (with $(K', f') in M$), starting from $V_0 = Psi$ down to $V_(T_("ns")) < W$ on $M$, then every trajectory escapes to $H$ in at most $T_("ns")$ periods.
  2. *(Markovian `global_unconditional` mode — Case 3):* If $B_omega$ satisfies $cal(T)_("rep") B <= B$ on **all** of $M$, extends via $B_omega >= Psi_omega - d_("exit")$ globally (including `TAG_BAD_EXIT`, $H$, and the Markovian tail $B_("tail") = Psi_("tail") - d_("exit")$), and $Psi_omega >= Psi_("def",omega)$ holds on every state reachable from $M$ and in its tail (Lemma 2), then $Z_t := sum_(s=0)^(t-1) beta^s u_s + beta^t B_(omega_t)(K_t, f_t)$ is a stopped supermartingale up to $tau_(M^c) := inf\{t >= 1 : (K_t, f_t) in.not M\}$. Applying Doob's Optional Stopping Theorem at $tau_(M^c) and T_0$, the $T_0$-step exit probability uniformly satisfies:
     $ epsilon.alt_0 (T_0) := (m_infinity - beta^(T_0) d_("stay")) / (beta d_("exit") - beta^(T_0) d_("stay")) > 0 arrow.r.double sup_((K_0, f_0, omega_0) in M times Omega) EE[tau_(M^c)] <= inf_(T_0 >= T_(min)) (T_0) / (epsilon.alt_0 (T_0)) =: E_(tau,"ub"). $ <eq:doob_2d>
]

#proof_box_en([
  In deterministic mode, strict exclusion of `TAG_BAD_EXIT` (using $W$ as lower bound on $M$) forbids any optimal jump outside $M union H$. Since $W > Psi_("def")$ on $M$, default is excluded and trajectories stay in $M$ until reaching $H$. If $V_(T_("ns")) < W <= V$ on $M$, a trajectory staying $T_("ns")$ periods in $M$ would have value $<= V_(T_("ns")) < W$, contradiction; similarly for $beta^T d_("stay") < m_infinity$. In `global_unconditional` mode, stopping the chain at $tau_(M^c) >= 1$ lands on $H$, `TAG_BAD_EXIT`, or the tail; in all cases $Psi_omega - B_omega <= d_("exit")$ and $Psi_omega >= Psi_("def",omega)$ guarantee $V_(omega_(tau_(M^c))) - B_(omega_(tau_(M^c))) <= d_("exit")$ at stopping time. The standard Doob stopped-supermartingale argument (Appendix A.3) yields @eq:doob_2d.
])

// ============================================================================
// SECTION 5: 2D VFI ECONOMIC EXPLORATION
// ============================================================================
= 2D VFI Economic Exploration: MVS-Open vs. Argentina

Before synthesizing continuous certificates, we solved the two-stage Bellman equation via value function iteration (2D VFI) on both benchmarks and all three exponents $theta in \{1.50, 1.25, 1.125\}$, achieving Bellman residuals below $10^(-6)$ and reproducing the 2D $arrow.r$ 1D autarky regression (`Skiba_1D = Skiba_2D = 0.001628`, max discrepancy $|V_("1D")(0.10) - V_("2D")(0.10)| = 1.02 times 10^(-4)$). Table 3 summarizes the core quantitative findings.

#include "tables/en/tab3_vfi_findings.typ"

== Asymmetric Financial Opening Paradox and 2D Skiba Separatrix

Comparing the closed economy ($S_("aut")$) against the open economy with zero initial debt or assets ($f_0 = 0$), we systematically observe $S_("open") (0) > S_("aut")$ on the frozen VFI grid (`vfi2d_results.json`): in *MVS-Open* ($theta = 1.50$), $S_("aut") = 1.58 times 10^(-3)$ versus $S_("open") (0) = 2.51 times 10^(-3)$; in *Argentina* ($theta = 1.25$), $S_("aut") = 3.16 times 10^(-5)$ versus $S_("open") (0) = 8.91 times 10^(-5)$. Figure 1 illustrates the economic mechanism: at $f_0 = 0$ there is no default, yet the option to liquidate unproductive capital into a safe foreign asset ($r_s = 2.5%$–$3.0%$) sharply raises the extinction branch's value over autarkic cake-eating (which loses $delta = 8%$ annually), while near $K approx S_("aut")$ spread-bearing credit ($5%$–$7%$) is costlier than domestic marginal returns. Conversely, repatriation ($f_0 > 0$) rescues economies below $S_("aut")$, and inside the certified corridor $M = [0.10, 0.28) times [-0.15, 0.10]$ external credit enables a leveraged *Big Push* toward the prosperous steady state.

#figure(
  image("figures/en/fig1_skiba_paradox.svg", width: 100%),
  caption: [Asymmetric Financial Opening Paradox and 2D Skiba separatrix in *MVS-Open* ($theta = 1.50$, left) and *Argentina* ($theta = 1.25$, right). The top-left inset zooms into the $(S_("aut"), S_("open"))$ strip where the country would escape under autarky but chooses rentier capital flight upon opening.],
) <fig:skiba_paradox>

== *Debt Overhang*: Relief vs. Reform Trade-off

Figure 2 examines stabilization of an indebted economy in *Argentina* ($theta = 1.25$). We contrast two initial states in default: *(i)* at $(K_0, f_0) = (0.06, -0.220)$, the country suffers **arithmetic insolvency** because the collateral limit prevents refinancing without debt relief ($f_("escape") = -0.058$, requiring $Delta f = +0.162$), rendering any pure productivity reform $Delta A_G$ infeasible; and *(ii)* at $(K_0, f_0) = (0.10, -0.123)$, there is **moderate overhang** where the country escapes `DEFAULT` either via minimum debt relief $Delta f = +0.0167$ ($f_("escape") = -0.106$) or, with zero relief, via a $+20.0\%$ productivity reform on the 10%-step F1 grid (refined to $+15\%$ on the 5%-step sweep in the right panel of Figure 2).

#figure(
  image("figures/en/fig2_overhang_tradeoff.svg", width: 100%),
  caption: [Repatriation rescue, debt overhang zone, and Debt Relief ($Delta f$) vs. Reform ($Delta A_G\/A_G$) trade-off in Argentina ($theta = 1.25$). At $(0.10, -0.123)$, minimum relief without reform ($Delta f = +0.0167$) and pure reform without relief ($+15%$ in $A_G$) define alternative escape frontiers.],
) <fig:overhang_tradeoff>

== Political Sign Bifurcation ($p_("rev"): 0 arrow.r 0.20$)

Increasing political reversal probability $p_("rev")$ from $0$ to $0.20$ (Figure 3) reveals a **sign bifurcation** absent in autarky ($d=1$):
- In the **takeoff zone** $(K approx 0.10, f = 0)$, the planner accelerates physical investment ($Delta K'_G = +0.0092$ in Argentina $theta = 1.25$, $+0.0049$ in MVS-Open $theta = 1.50$) to rapidly cross the vulnerable zone (*precautionary flight to physical capital*, analogous to Segura, 2026b).
- In the **mature liquid zone** $(K approx 2.20, f = +0.40)$, the returns-to-scale degree $theta$ governs the sign: while at $theta = 1.50$ (MVS-Open and Argentina) $Delta K'_G$ remains positive ($+0.0335$ and $+0.2035$), for $theta in \{1.25, 1.125\}$ a **net reversal toward capital flight** occurs: in Argentina $theta = 1.25$, physical capital drops $Delta K'_G = -0.2102$ while foreign assets jump $Delta f'_G = +0.4349$ ($735$ net flight points on the grid).

#figure(
  image("figures/en/fig3_bifurcation_political.svg", width: 100%),
  caption: [Political sign bifurcation as $p_("rev")$ rises from $0$ to $0.20$. At takeoff ($K approx 0.10, f=0$) precautionary flight to $K'$ dominates; in the mature liquid zone ($K approx 2.20, f=+0.40$) at $theta = 1.25$ massive capital flight is triggered ($Delta K'_G = -0.2102$, $Delta f'_G = +0.4349$).],
) <fig:bifurcation>

// ============================================================================
// SECTION 6: ZERO-TRUST ALGORITHMIC ARCHITECTURE
// ============================================================================
= Zero-Trust Algorithmic Architecture ($d = 2$)

Figure 4 summarizes the strict separation of responsibilities between the **Untrusted Proposer** (heuristic synthesis via sparse linear programming `highspy` with incremental Active-Set) and the **Trusted Computing Base (TCB)** written in pure `libm`-free Rust with zero external crates (`rust_verifier/src/lib.rs`).

#figure(
  image("figures/en/fig4_architecture_v02.svg", width: 100%),
  caption: [Zero-Trust Proposer–Verifier architecture ($d = 2$): two-stage CEGIS-LP synthesis, deterministic multi-threaded `libm`-free Rust TCB, SHA-256 frozen archive, and dual independent closure.],
) <fig:architecture>

== Affine `Mesh2D`, `Pwl1D`, and Complete Elimination of `exp` and `libm`

Unlike the 1D setting ($d=1$) where the mesh operated in $ln K$, `Mesh2D` triangulates the affine $(K, f)$ plane directly with geometric nodes in $K$ aligned exactly to $b_K$, $K_("buf")$ (Case 3), $h_K$, and in $f$ to $b_f$, $0$, $overline(f)$ (and `f_overhang_floor` in Case 2). Each triangle $T_i$ receives an exclusive tag (`TAG_M`, `TAG_H`, or `TAG_BAD_EXIT`) and homogeneous sign of $f$ (`tri_fsign`) to avoid discontinuities of $Q(K', f', omega)$ at $f' = 0$. Since $Psi$, $W$, and $B$ are affine on each `Mesh2D` triangle, Rust interval evaluation completely eliminates `exp`, relying solely on IEEE-754 square roots (for $x^theta$) and `iv_ln_pt` (mantissa reduction to $[sqrt(0.5), sqrt(2)]$ and 10-term series with signed remainder bound).

== 2D + 3D B&B Verifier over `DyadicTri` and Witness `GridEw2D`

#alg_box([Algorithm 1: Two-Stage CEGIS-LP Loop and Rust TCB Audit])[
  1. *Default certification $Psi_("def")$:* Synthesize and certify in 1D/2D the coupled Markovian ceiling $Psi_("def")(K, omega)$ on $[k_(min), K_("inv")]$ checking $K_("inv")(1-q) >= Y_("def",max)$ and $Psi_("def") <= m_d K + C_omega$.
  2. *Ceiling $Psi$ and $J_(Psi,omega)$:* The coupled LP solves $(Psi, J_Psi, C_G, C_B)$ subject to initial collocation and Stage 1 (2D on `DyadicTri`) + Stage 2 (3D on `DyadicTri` $times [0, 1)$ in $L$) cuts. The Rust verifier splits each triangle into 4 exact dyadic sub-triangles and refines in parallel (`std::thread::scope` + `AtomicUsize`, deterministic reduction order), returning up to 512 counterexamples per round.
  3. *Explicit witness $W$ (`GridEw2D`):* Fit a 2D PWL policy $(K', f', L)$ on a fine grid and verify reverse Bellman descent $cal(T)_("rep")^((K',f',L)) W > W$ and $W > Psi_("def")$ on $M union H$ enforcing convex closure (`kp_min_domain`).
  4. *Barrier $B$ and exclusion / Doob:* In `prosperity_only` mode, synthesize $B$ on $M$, certify `TAG_BAD_EXIT` exclusion using $W$, and build non-stationary chain $\{V_k, J_k\}_(k=1)^(T_("ns"))$ down to $V_(T_("ns")) < W$. In `global_unconditional` mode, enforce $cal(T)_("rep") B <= B$ on `TAG_ALL`, `lower_edge_1d`, and shifted tail $B_("tail") = Psi_("tail") - d_("exit")$ (equivalently $beta min\{m_1 a + overline(C)_omega, Psi_("tail")^("log")(a)\} <= J_(B,omega)(a) + beta d_("exit")$), computing $E_(tau,"ub")$ in 50d `Decimal`.
]

Five soundness mechanisms in the Rust TCB deserve explicit mention (Appendix A.2): *(i)* exact `a_knots[0] = 0.0`; *(ii)* 1D centered form in `rs2_verify_lower_edge_1d` requiring exact `0.0` in `f_nodes`; *(iii)* concave supergradient in $Phi_j (R)$ and $(1-eta)ln(1-L)$; *(iv)* verified $L$-cutoff with sub-box at $1 - 10^(-15)$ (never silent truncation); and *(v)* collateral pruning via `phi_state_max = max(phi_G, phi_B)` for incoming states under sudden stop.

== 1D $arrow.r.hook$ 2D Regression Test (`autarky_regression`)

As a consistency check between the 1D and 2D frameworks, we run the 2D module in closed autarkic mode ($f equiv 0$, $A = 0.75$, $theta = 1.50$, $q = 0.92$, $beta = 0.97$) over canonical corridor $M = [0.10, 0.28)$. The certificate reproduces the exact certified horizon of Segura (2026a): **$T_("cert") = 5$** periods ($m_infinity = 21.1147$, $d_("stay") = 24.3100$) in $14.05$ s.

// ============================================================================
// SECTION 7: CONTINUOUS CERTIFICATION OF THE SEVEN ECONOMIC CASES
// ============================================================================
= Continuous Certification of the Seven Economic Cases

Table 4 consolidates the results of the seven frozen certificates in `certificates/cegis_certificates.json.xz`. As noted in the caption, column $T_("cert,det")$ carries dual semantics: it is the deterministic safe bound ($tau_H <= T_("cert,det")$) in the six deterministic cases, whereas in `case3_markov_ss_th150` it denotes only $T_(min) = 7$ where $beta^T d_("stay") < m_infinity$ yields positive escape probability ($epsilon.alt_0 (7) > 0$), with the unconditional Doob bound attained at $T_0^* = 12$.

#include "tables/en/tab4_f3_certificates.typ"

== Case 1 and $theta$ Sensitivity: Safe Leverage Corridor

#prop_box([Proposition 1 (Certified deterministic escape and robustness across $theta in \{1.50, 1.25, 1.125\}$)])[
  For all four deterministic open-economy scenarios (`case1a_mvs_open_th150`, `case1b_arg_det_th150`, `sens_mvs_open_th125`, `sens_mvs_open_th1125`), every trajectory starting in $M = [0.10, 0.28) times [-phi_G K, 0.10]$ satisfies: *(a)* $W > Psi_("def")$ ($min(W - Psi_("def")) in [0.879, 2.243]$); *(b)* strict exclusion of `TAG_BAD_EXIT` ($max "ub"_("bad") <= -5.99 times 10^(-7)$); *(c)* guaranteed escape in at most $T_("cert,det") in \{4, 5\}$ periods under the stationary barrier; and *(d)* exact non-stationary closure in **$T_("ns") = 4$** periods across the entire dyadic family $theta in \{1.50, 1.25, 1.125\}$.
]

#figure(
  image("figures/en/fig5_cert_det_sensitivity.svg", width: 100%),
  caption: [Deterministic certificates (Case 1) and sensitivity in $theta in \{1.50, 1.25, 1.125\}$. Panels (a) and (c): $f=0$ slices for *MVS-Open* and *Argentina*. Panel (b): strict margin $W - V_4 > 0$ on $M$. Panel (d): invariance of $T_("ns") = 4$ and $T_(f_0=0) = 4$ across the dyadic family.],
) <fig:cert_det>

== Case 2: Escape without Relief under Inherited Debt Overhang

#prop_box([Proposition 2 (Positively invariant domain $M_("overhang")$ and escape without relief)])[
  In Benchmark B (*Argentina*, $theta = 1.50$, $phi_G = 0.40$), define $M_("overhang") = [0.13, 0.28) times [-0.114, 0.10]$ truncated below by $f >= min\{f_("floor"), -phi_G K\}$ with $f_("floor") = -0.0570$, admitting an **inherited overhang of $+9.6\%$** above the collateral limit at $b_K = 0.13$ ($-phi_G b_K = -0.0520$). The certificate guarantees: *(a)* $W > Psi_("def") + 0.8770$ on $M_("overhang") union H$; *(b)* strict exclusion of `TAG_BAD_EXIT` ($max "ub"_("bad") = -4.22 times 10^(-5)$); *(c)* safe escape via the stationary barrier in **$T_("cert,det") = 4$** ($T_(f_0=0) = 3$); and *(d)* non-stationary closure in **$T_("ns") = 4$** periods.
]

Figure 6 displays the shaded inherited overhang wedge between $f_("floor") = -0.0570$ and collateral line $f = -0.40 K$, rigorously proving that the economy repays its debt and escapes to $H$ without restructuring or debt relief.

#figure(
  image("figures/en/fig6_cert_case2_overhang.svg", width: 100%),
  caption: [Certified Case 2 (`case2_debt_overhang_th150`): positively invariant domain $M_("overhang")$ with $+9.6\%$ wedge above collateral at $b_K = 0.13$ (left) and value slice at floor $f = -0.0570$ (right).],
) <fig:cert_case2>

== Case 3: Political Volatility with Sudden Stop

When $p_("rev") = 0.08$ and the collateral limit collapses from $phi_G = 0.45$ to $phi_B = 0.10$ (Sudden Stop), no rectangle $[0.10, 0.28) times [-phi_G K, 0.10]$ can be positively invariant: a state with debt $f = -0.040$ at $K = 0.10$ is feasible under $G$ ($-0.040 >= -0.045$), yet if a reversal to $B$ occurs, $-phi_B K = -0.010$ forces abrupt adjustment or default. To resolve this structural obstruction, we construct the **buffered prudential domain** $cal(D)_("SS")(b_K, K_("buf"), h_K)$ with $b_K = 0.10$, $K_("buf") = 0.15$, and $h_K = 0.28$:
$ cal(D)_("SS") (0.10, 0.15, 0.28) := \{ (K, f) in [0.10, 0.28) times [-0.15, 0.10] : f >= -phi_("eff") (K) K \}, \ phi_("eff") (K) = cases(phi_B = 0.10 & "if" K < 0.15, phi_G = 0.45 & "if" K >= 0.15) $ <eq:dss>

#prop_box([Proposition 3 (Unconditional Doob escape and zero default under Markovian Sudden Stop)])[
  On Benchmark A (*MVS-Open*, $theta = 1.50$, $p_("rev") = 0.08$, $p_("ref") = 1\/3$) and domain $cal(D)_("SS")(0.10, 0.15, 0.28)$, the `global_unconditional` certificate guarantees: *(a)* coupled Markovian ceiling $Psi = (Psi_G, Psi_B)$ and Markovian default $Psi_("def")$; *(b)* strict absence of default ($W > Psi_("def") + 1.2851$ on $cal(D)_("SS") union H$ and $Psi >= Psi_("def")$ across the verified mesh); and *(c)* global barrier $B = (B_G, B_B)$ with $d_("exit") = 26.82$, $m_infinity = 21.6899$, $d_("stay") = 26.0692$, and $T_(min) = 7$, attaining the unconditional Doob bound:
  $ sup_((K_0, f_0, omega_0) in cal(D)_("SS") times Omega) EE[tau_(M^c)] <= E_(tau,"ub") = 26.40 " periods" #h(10pt) (T_0^* = 12, thin epsilon.alt_0^* approx 0.4545). $ <eq:case3_doob>
]

Figure 7 shows the stepped geometry of $cal(D)_("SS")$ in panel (a), coupled pairs $(Psi_omega, W_omega, B_omega)$ in panel (b), and the Doob optimization curve $T_0 \/ epsilon.alt_0 (T_0)$ with the tail-decoupling inset (`target_mult = 2.50`) in panel (c).

#figure(
  image("figures/en/fig7_cert_case3_markov_ss.svg", width: 100%),
  caption: [Certified Case 3 (`case3_markov_ss_th150`): (a) buffered prudential domain $cal(D)_("SS")(0.10, 0.15, 0.28)$; (b) coupled pairs at $f = 0$; (c) unconditional Doob bound $E_(tau,"ub") = 26.40$ at $T_0^* = 12$ and $500times$ Markovian tail decoupling.],
) <fig:cert_case3>

// ============================================================================
// SECTION 8: FORMAL VERIFICATION, AUDIT, AND LIMITATIONS
// ============================================================================
= Formal Verification, Independent Audit, and Limitations

== Mechanized Formalization in Lean 4.36.0

While arithmetic soundness of each concrete certificate rests on the Rust verifier and `Decimal` auditor, all general algebraic implications (Lemma 1, Theorem 1, Lemma 2, and Theorem 2) are fully mechanized in **Lean 4.36.0** over Mathlib `v4.36.0` with `0 sorry`, `0 admit`, and zero custom axioms. The `lean/CegisBellman2D/` project comprises **6 modules** totaling **1825 lines**: `Basic.lean` ($147$ lines: `Model2D`, $Q$, $a$, $cal(T)_("rep")$, $cal(T)_("def")$, $cal(T)_("rep")^M$), `Lemma1Portfolio.lean` ($336$ lines: strict monotonicity $partial_(K') a > 0, partial_(f') a > 0$ under @eq:lemma1), `TwoStageBellman.lean` ($351$ lines: piecewise concave envelope $Phi_j (R)$ and Theorem 1), `Lemma2MarkovTail.lean` ($369$ lines: logarithmic tail, Markovian tail $(I - beta P) C >= gamma_1$, and dominance over $U_("def")$), `Doob2D.lean` ($592$ lines: Theorem 2 in `prosperity_only` and `global_unconditional` modes with Doob optional stopping and geometric bound), and `Main.lean` ($30$ lines: re-export). `lake build` compiles cleanly and `lake env lean CheckAxioms.lean` verifies across all $23$ main theorems that they depend solely on Lean's three standard axioms (`propext`, `Classical.choice`, `Quot.sound`).

== Independent `libm`-Free Audit and Adversarial Mutation Tests

The frozen archive `certificates/cegis_certificates.json.xz` ($7\/7$ models) is independently audited via `auditor/audit_standalone.py` (zero external dependencies, Python standard library + `ctypes` bridge only). Whereas full synthesis took approximately $2255$ s ($442.2$ s on `case1a`, $422.7$ s on `case1b`, $605.6$ s on `case2`, $141.8$ s on `case3`, $374.0$ s on `sens_th125`, $254.7$ s on `sens_th1125`, and $14.0$ s on `autarky_regression`), the complete Rust DLL audit takes just **$69.80$ s** ($>32times$ faster), and the 50-digit `Decimal` `--pure-python` audit takes **$0.33$ s**.

It is essential to delineate the exact scope of both audit modes:
- **Rust DLL (`69.80 s`):** executes full continuous `libm`-free IEEE-754 interval verification over `DyadicTri` (Stage 1 2D, Stage 2 3D, `GridEw2D`, `lower_edge_1d`, `autarky_stage1/2`), 1D tails, non-stationary chain steps $k=1,dots,T_("ns")$, invariants, and Doob bounds.
- **Python `--pure-python` (50d `Decimal`, `0.33 s`):** independently verifies SHA-256 integrity, PWL slope positivity, 1D tails $min\{Psi_("2slope"), Psi_("tail")^("log")\}$, Lemma 2 preconditions ($K_("inv")(1-q) >= Y_("def",max)$ and $Psi_("def") <= m_d K + C_omega$), nodal inequalities ($Psi >= Psi_("def")$, $W > Psi_("def")$, $Psi - B <= d_("exit")$), and Doob/`ns_chain` bounds in 50 decimal digits. It does not repeat continuous 2D/3D Branch-and-Bound or intermediate `ns_chain` steps, which are covered by the Rust DLL.

To demonstrate genuine sensitivity to violations, Table 5 reports both full SHA-256 digests and deterministic rejection of adversarial mutations (`tests/test_audit_mutations.py`).

#include "tables/en/tab5_audit_mutations.typ"

== Limitations and TCB Boundary

Three technical limitations bound the current scope:
1. *PWL floor $prop (1-beta)^(-1)$ in 2D Markov (`case3`):* In `case3_markov_ss_th150`, the algorithm certifies the unconditional Doob bound $tau_(M^c)$, but cannot exclude `TAG_BAD_EXIT` in 1 step under regime $B$. Quantitatively, inside $cal(D)_("SS")$ under $B$, the available value gap between ceiling and default floor at the boundary is smaller than the PWL approximation floor scaled by $(1-beta)^(-1)$ (`gap1 = 0.217 < 0.352`), preventing a unilateral exclusion barrier in the adverse regime. Likewise, in `case3` the explicit nodal check $Psi >= Psi_("def")$ in `auditor/audit_standalone.py` evaluates `m_coll_mask` ($f >= -phi_("eff")(K) K$), which covers all of $cal(D)_("SS")$, $H$, and `TAG_BAD_EXIT` for $f >= -phi_B K$ (with $Psi - Psi_("def") >= +2.8909$ in $G$ and $+2.4331$ in $B$ even across all of `coll_all` $f >= -phi_G K$, and $>= +0.0015$ at every mesh vertex).
2. *Mesh sensitivity near $K_("lo")$ and default elbow:* The curvature of $Psi_("def")(K)$ and the quadratic spread near $K_("lo")$ require sufficiently dense geometric knots to avoid spurious Stage 2 counterexamples.
3. *Parametric debt pricing:* Unlike Arellano (2008), where bond price $Q$ is determined in rational equilibrium consistent with endogenous future default probability, our model uses a convex parametric rational spread @eq:bond_price and certifies absence of default ($W > Psi_("def")$) within the studied corridor.

// ============================================================================
// SECTION 9: CONCLUSIONS
// ============================================================================
= Conclusions

We have extended deterministic synthesis and verification of Bellman barriers from closed economies ($d = 1$) to a two-dimensional open economy $(K_t, f_t, omega_t)$ with sovereign debt, leverage-dependent spreads, sudden stops, and capital flight. The exact two-stage decomposition (5D $arrow.r$ 2D + 3D) via scalar portfolio $a(K', f', omega)$ preserves `libm`-free continuous interval verification without neural approximations, certifying finite-time escape without debt relief under inherited debt overhang ($+9.6\%$), invariance of non-stationary horizon $T_("ns") = 4$ across the dyadic family $theta in \{1.50, 1.25, 1.125\}$, and the unconditional Doob bound ($E_(tau,"ub") = 26.40$) with zero default under political volatility and Sudden Stop on the prudential domain $cal(D)_("SS")$. The extension of this framework to endogenous consumption-bucket transitions, ARA reserve-adequacy zones, discrete FX-control exit decisions, and empirical sovereign backtesting is developed in Paper 4 of this series (`aegisecon-paper4-sovereign`; Segura, 2026d).

// ============================================================================
// REFERENCES
// ============================================================================
#heading(numbering: none)[References]

- Arellano, C. (2008). Default risk and income fluctuations in emerging economies. _American Economic Review_, 98(3), 690--712.
- Barro, R. J. (1990). Government spending in a simple model of endogenous growth. _Journal of Political Economy_, 98(5, Part 2), S103--S125.
- Dechert, W. D., & Nishimura, K. (1983). A complete characterization of optimal growth paths in an aggregated model with a non-concave production function. _Journal of Economic Theory_, 31(2), 332--354.
- Doob, J. L. (1953). _Stochastic Processes_. Wiley.
- Eaton, J., & Gersovitz, M. (1981). Debt with potential repudiation: Theoretical and empirical analysis. _Review of Economic Studies_, 48(2), 289--309.
- Huangfu, Q., & Hall, J. A. J. (2018). Parallelizing the dual revised simplex method. _Mathematical Programming Computation_, 10, 119--142.
- Kamihigashi, T., & Roy, S. (2007). A nonsmooth, nonconvex model of optimal growth. _Journal of Economic Theory_, 132(1), 435--460.
- Kraay, A., & McKenzie, D. (2014). Do poverty traps exist? Assessing the evidence. _Journal of Economic Perspectives_, 28(3), 127--148.
- Krugman, P. (1988). Financing vs. forgiving a debt overhang. _Journal of Development Economics_, 29(3), 253--268.
- Majumdar, M., & Mitra, T. (1982). Intertemporal allocation with a non-convex technology: The aggregative framework. _Journal of Economic Theory_, 27(1), 101--136.
- Mendoza, E. G. (2010). Sudden stops, financial crises, and leverage. _American Economic Review_, 100(5), 1941--1966.
- Milei, J., & Reidel, D. (2026). _Minimum Viable Scale: Bellman Barriers and the Economics of Survival_. Working paper.
- Moore, R. E., Kearfott, R. B., & Cloud, M. J. (2009). _Introduction to Interval Analysis_. SIAM.
- Prajna, S., Jadbabaie, A., & Pappas, G. J. (2007). A framework for worst-case and stochastic safety verification using barrier certificates. _IEEE Transactions on Automatic Control_, 52(8), 1415--1428.
- Ravanbakhsh, H., & Sankaranarayanan, S. (2019). Learning control Lyapunov functions from counterexamples and demonstrations. _Autonomous Robots_, 43, 275--307.
- Segura, M. (2026a). _Sharpened Bellman Barriers, Asymptotic Equivalence, and Certified Stochastic Survival under Increasing Returns_ (AegisEcon Research Series, Paper 1/4, `github.com/lordtiva/aegisecon-paper1-mvs`).
- Segura, M. (2026b). _Institutional Traps, Firm Scale, and "Red Queen" Dynamics_ (AegisEcon Research Series, Paper 2/4, `github.com/lordtiva/aegisecon-paper2-institutional`).
- Segura, M. (2026d). _The Reform Valley of Death, FX Control Exit, and Certified Sovereign Risk: Two-Dimensional Bellman Barriers with Endogenous Transitions_ (AegisEcon Research Series, Paper 4/4, `github.com/lordtiva/aegisecon-paper4-sovereign`).
- Skiba, A. K. (1978). Optimal growth with a convex-concave production function. _Econometrica_, 46(3), 527--539.
- Tucker, W. (2011). _Validated Numerics: A Short Introduction to Rigorous Computations_. Princeton University Press.
- Wagener, F. O. O. (2003). Skiba points and heteroclinic bifurcations, with applications to the shallow lake system. _Journal of Economic Dynamics and Control_, 27(9), 1533--1561.

// ============================================================================
// TECHNICAL APPENDIX
// ============================================================================
#pagebreak()
#set heading(numbering: "A.1.")
#counter(heading).update(0)
#counter(figure.where(kind: table)).update(0)
#show figure.where(kind: table): set figure(numbering: n => "A." + str(n))

= Technical Appendix

== Notational Disambiguation

Table A.1 gathers the main symbols used in the two-dimensional model and the seven frozen certificates.

#include "tables/en/tabA1_notation.typ"

== Auxiliary Proofs and `libm`-Free Interval Arithmetic

The core `rust_verifier/src/lib.rs` implements IEEE-754 interval arithmetic with directed rounding (`next_up` / `next_down` via integer bit operations) and zero calls to `libm`:
1. *`iv_ln_pt(x)`:* Every $x > 0$ is reduced exactly by powers of $2$ to a mantissa $m = x dot 2^(-k) in [sqrt(0.5), sqrt(2)]$, applying $s = (m - 1)\/(m + 1)$ ($|s| <= 0.1716$) and evaluating $2 sum_(n=0)^(9) s^(2n+1)\/(2n+1)$ plus the exact geometric remainder bound $(2 |s|^(21)) / (21 (1 - s^2))$ with conservative sign.
2. *`derivs_a_iv` and collateral edge:* Jointly evaluates $a(K', f', omega)$ and its partial derivatives $partial_(K') a, partial_(f') a$ over boxes $[K'_("lo"), K'_("hi")] times [f'_("lo"), f'_("hi")]$, checking Lemma 1 before launching Branch-and-Bound.
3. *1D centered form in `rs2_verify_lower_edge_1d`:* Along the lower edge $f' = -phi_omega K'$ (requiring exact `0.0` in `f_nodes`), direct evaluation of $J_omega (a) - Psi_(omega')$ suffers $O(h)$ cancellation; the centered form evaluates at midpoint $K'_m$ and bounds the remainder using the exact slope of $a$ along the edge, avoiding spurious counterexamples.
4. *Concave supergradient in leisure and piecewise $Phi_j (R)$:* Since $(1 - eta)ln(1 - L)$ and each segment envelope $Phi_j (R)$ are concave in $L$ and $R > a_j$ respectively, on any $(R, L)$ sub-box the linearized upper bound via its supergradient at center $(R_m, L_m)$ is strictly valid and converges quadratically under dyadic refinement; if a box touches $L = 1$, the verifier requires a verified cutoff with a sub-box at $1 - 10^(-15)$ without silent truncation.

== 2D Doob Optional Stopping Bound and Witness Convex Closure

For $Z_t := sum_(s=0)^(t-1) beta^s u_s + beta^t B_(omega_t)(K_t, f_t)$ stopped at $tau_(M^c) and T_0$ (with $tau_(M^c) >= 1$), global condition $cal(T)_("rep") B <= B$ on $M$ guarantees $EE[Z_(t+1) | cal(F)_t] <= Z_t$. By Doob's Optional Stopping Theorem:
$ W_(omega_0)(K_0, f_0) <= V_(omega_0)(K_0, f_0) <= B_(omega_0)(K_0, f_0) + p_(T_0) beta d_("exit") + (1 - p_(T_0)) beta^(T_0) d_("stay"), $
whence $p_(T_0) := Pr(tau_(M^c) <= T_0) >= epsilon.alt_0 (T_0) = (m_infinity - beta^(T_0) d_("stay")) / (beta d_("exit") - beta^(T_0) d_("stay"))$. In witness `GridEw2D`, candidate optimal policies $(K', f', L)$ are piecewise affine on sub-triangles of `Mesh2D`; to guarantee continuous feasibility across the interior of every triangle (not merely at vertices), `rs2_verify_witness_2d` explicitly enforces `kp_min_domain` ($K' >= b_K$ or $K_("buf")$ in $G$) and checks the reverse Bellman inequality via intervals.

== Full 2D VFI Sensitivity

Table A.2 reports the complete 2D VFI sweep across both benchmarks for $theta in \{1.50, 1.25, 1.125\}$ and $p_("rev") in \{0.00, 0.04, 0.08, 0.12, 0.16, 0.20\}$ from `certificates/vfi2d_results.json`.

#include "tables/en/tabA2_vfi_sensitivity.typ"

== End-to-End Reproduction Protocol (Auditable Public Layer)

The entire repository (`aegisecon-paper3-open2d`) is auditable and reproducible under the MIT license without requiring proprietary synthesis or VFI code:
```powershell
python verify_all.py
```
This command sequentially executes `cargo test` and the `zero-libm` check on `rust_verifier/`, dual auditing of `certificates/cegis_certificates.json.xz` via `auditor/audit_standalone.py`, the adversarial suite `pytest tests/test_audit_mutations.py`, formal Lean 4.36.0 verification `lake build` + `CheckAxioms.lean`, bilingual figure/table regeneration, and Typst compilation of `paper/main_es.pdf` and `paper/main_en.pdf`.
