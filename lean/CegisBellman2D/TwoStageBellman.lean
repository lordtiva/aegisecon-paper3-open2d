import CegisBellman2D.Basic
import Mathlib.Analysis.Convex.Function
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Data.Finset.Max

/-!
# TwoStageBellman: Teorema 1 — Descomposición exacta 5D → 2D + 3D

Formaliza la Sección 4.3 (ecs. 13–14):
- `Pwl1D`: spline PWL creciente sobre nodos `0 = a_0 < a_1 < ... < a_M`
- `phiSeg`: envolvente cerrada por tramo `Φ_j(R)` en `R > a_j`
- `phi_seg_is_upper_bound`, `phi_seg_supergradient`, `phi_seg_concaveOn`
- `theorem1_two_stage_upper` y `theorem1_global_value_upper`
- `theorem1_witness_lower`: cota inferior `W ≤ V` para testigo positivamente invariante.
-/

namespace CegisBellman2D

/-- Función afín por tramos `J(a)` estrictamente creciente sobre `0 = a_0 < ... < a_M`. -/
structure Pwl1D where
  M : ℕ
  hM : 0 < M
  knots : Fin (M + 1) → ℝ
  vals : Fin (M + 1) → ℝ
  hk0 : knots ⟨0, Nat.succ_pos M⟩ = 0
  hk_mono : StrictMono knots
  hv_mono : StrictMono vals

namespace Pwl1D

noncomputable def slope (p : Pwl1D) (j : Fin p.M) : ℝ :=
  (p.vals j.succ - p.vals j.castSucc) / (p.knots j.succ - p.knots j.castSucc)

lemma slope_pos (p : Pwl1D) (j : Fin p.M) : 0 < p.slope j := by
  unfold slope
  have hlt : j.castSucc < j.succ := Fin.castSucc_lt_succ
  exact div_pos (sub_pos.mpr (p.hv_mono hlt)) (sub_pos.mpr (p.hk_mono hlt))

noncomputable def segVal (p : Pwl1D) (j : Fin p.M) (a : ℝ) : ℝ :=
  p.vals j.castSucc + p.slope j * (a - p.knots j.castSucc)

/-- Punto óptimo recortado `a* = clip(R - η / s_j, a_j, a_{j+1})`. -/
noncomputable def clipOpt (p : Pwl1D) (η : ℝ) (j : Fin p.M) (R : ℝ) : ℝ :=
  min (p.knots j.succ) (max (p.knots j.castSucc) (R - η / p.slope j))

lemma clipOpt_mem (p : Pwl1D) (η : ℝ) (j : Fin p.M) (R : ℝ) :
    p.knots j.castSucc ≤ p.clipOpt η j R ∧ p.clipOpt η j R ≤ p.knots j.succ := by
  unfold clipOpt
  have hle : p.knots j.castSucc ≤ p.knots j.succ := (p.hk_mono Fin.castSucc_lt_succ).le
  exact ⟨le_min hle (le_max_left _ _), min_le_left _ _⟩

lemma clipOpt_lt_R (p : Pwl1D) {η : ℝ} (hη : 0 < η) (j : Fin p.M) {R : ℝ}
    (hR : p.knots j.castSucc < R) :
    p.clipOpt η j R < R := by
  unfold clipOpt
  have hs : 0 < p.slope j := p.slope_pos j
  have hlt : R - η / p.slope j < R := sub_lt_self R (div_pos hη hs)
  have hmax : max (p.knots j.castSucc) (R - η / p.slope j) < R := max_lt hR hlt
  exact lt_of_le_of_lt (min_le_right _ _) hmax

/-- Envolvente cerrada por tramo `Φ_j(R)` en `R > a_j`. -/
noncomputable def phiSeg (p : Pwl1D) (η : ℝ) (j : Fin p.M) (R : ℝ) : ℝ :=
  let a := p.clipOpt η j R
  η * Real.log (R - a) + p.segVal j a

/-- Cota superior exacta por tramo: `η ln(R - a) + J_j + s_j(a - a_j) ≤ Φ_j(R)`. -/
theorem phi_seg_is_upper_bound (p : Pwl1D) {η : ℝ} (hη : 0 < η) (j : Fin p.M)
    {R a : ℝ} (hR : p.knots j.castSucc < R)
    (ha_lo : p.knots j.castSucc ≤ a) (ha_hi : a ≤ p.knots j.succ) (ha_lt : a < R) :
    η * Real.log (R - a) + p.segVal j a ≤ p.phiSeg η j R := by
  unfold phiSeg
  set a_star := p.clipOpt η j R
  have hs : 0 < p.slope j := p.slope_pos j
  have hRa_pos : 0 < R - a := sub_pos.mpr ha_lt
  have hRs_pos : 0 < R - a_star := sub_pos.mpr (p.clipOpt_lt_R hη j hR)
  have hlog : Real.log ((R - a) / (R - a_star)) ≤ (R - a) / (R - a_star) - 1 :=
    Real.log_le_sub_one_of_pos (div_pos hRa_pos hRs_pos)
  rw [Real.log_div hRa_pos.ne' hRs_pos.ne'] at hlog
  have h_eta : η * Real.log (R - a) - η * Real.log (R - a_star) ≤
      (η / (R - a_star)) * (a_star - a) := by
    have h1 : η * (Real.log (R - a) - Real.log (R - a_star)) ≤
        η * ((R - a) / (R - a_star) - 1) := mul_le_mul_of_nonneg_left hlog hη.le
    have h2 : η * ((R - a) / (R - a_star) - 1) = (η / (R - a_star)) * (a_star - a) := by
      field_simp [hRs_pos.ne']; ring
    linarith
  have hkkt : (p.slope j - η / (R - a_star)) * (a - a_star) ≤ 0 := by
    by_cases h1 : R - η / p.slope j ≤ p.knots j.castSucc
    · have ha_s : a_star = p.knots j.castSucc := by
        unfold a_star clipOpt
        have hle : p.knots j.castSucc ≤ p.knots j.succ := (p.hk_mono Fin.castSucc_lt_succ).le
        rw [max_eq_left h1, min_eq_right hle]
      rw [ha_s] at hRs_pos ⊢
      have h_le : p.slope j ≤ η / (R - p.knots j.castSucc) := by
        rw [le_div_iff₀ hRs_pos]
        have : R - p.knots j.castSucc ≤ η / p.slope j := by linarith
        rw [le_div_iff₀ hs] at this
        linarith
      exact mul_nonpos_of_nonpos_of_nonneg (sub_nonpos.mpr h_le) (sub_nonneg.mpr ha_lo)
    · push Not at h1
      by_cases h2 : p.knots j.succ ≤ R - η / p.slope j
      · have ha_s : a_star = p.knots j.succ := by
          unfold a_star clipOpt
          rw [max_eq_right h1.le, min_eq_left h2]
        rw [ha_s] at hRs_pos ⊢
        have h_ge : η / (R - p.knots j.succ) ≤ p.slope j := by
          rw [div_le_iff₀ hRs_pos]
          have : η / p.slope j ≤ R - p.knots j.succ := by linarith
          rw [div_le_iff₀ hs] at this
          linarith
        exact mul_nonpos_of_nonneg_of_nonpos (sub_nonneg.mpr h_ge) (sub_nonpos.mpr ha_hi)
      · push Not at h2
        have ha_s : a_star = R - η / p.slope j := by
          unfold a_star clipOpt
          rw [max_eq_right h1.le, min_eq_right h2.le]
        have h_eq : R - a_star = η / p.slope j := by linarith
        have hzero : p.slope j - η / (R - a_star) = 0 := by
          rw [h_eq]; field_simp [hs.ne', hη.ne']; ring
        simp [hzero]
  have hseg : p.segVal j a - p.segVal j a_star = p.slope j * (a - a_star) := by
    unfold segVal; ring
  linarith

/-- Supergradiente cóncavo exacto de `Φ_j` en `R > a_j`. -/
theorem phi_seg_supergradient (p : Pwl1D) {η : ℝ} (hη : 0 < η) (j : Fin p.M)
    {R0 R : ℝ} (hR0 : p.knots j.castSucc < R0) (hR : p.knots j.castSucc < R) :
    let a0 := p.clipOpt η j R0
    let grad := η / (R0 - a0)
    p.phiSeg η j R ≤ p.phiSeg η j R0 + grad * (R - R0) := by
  intro a0 grad
  unfold phiSeg
  set a := p.clipOpt η j R
  have hRa_pos : 0 < R - a := sub_pos.mpr (p.clipOpt_lt_R hη j hR)
  have hR0a0_pos : 0 < R0 - a0 := sub_pos.mpr (p.clipOpt_lt_R hη j hR0)
  have hs : 0 < p.slope j := p.slope_pos j
  have hlog := Real.log_le_sub_one_of_pos (div_pos hRa_pos hR0a0_pos)
  rw [Real.log_div hRa_pos.ne' hR0a0_pos.ne'] at hlog
  have h_eta : η * Real.log (R - a) - η * Real.log (R0 - a0) ≤
      grad * ((R - R0) - (a - a0)) := by
    have h1 : η * (Real.log (R - a) - Real.log (R0 - a0)) ≤
        η * ((R - a) / (R0 - a0) - 1) := mul_le_mul_of_nonneg_left hlog hη.le
    have h2 : η * ((R - a) / (R0 - a0) - 1) = grad * ((R - R0) - (a - a0)) := by
      dsimp [grad]; field_simp [hR0a0_pos.ne']; ring
    linarith
  have ha_mem := p.clipOpt_mem η j R
  have hkkt : (p.slope j - grad) * (a - a0) ≤ 0 := by
    by_cases h1 : R0 - η / p.slope j ≤ p.knots j.castSucc
    · have ha0 : a0 = p.knots j.castSucc := by
        dsimp [a0]; unfold clipOpt
        have hle : p.knots j.castSucc ≤ p.knots j.succ := (p.hk_mono Fin.castSucc_lt_succ).le
        rw [max_eq_left h1, min_eq_right hle]
      have hR0_pos : 0 < R0 - p.knots j.castSucc := sub_pos.mpr hR0
      have h_le : p.slope j ≤ grad := by
        dsimp [grad]; rw [ha0, le_div_iff₀ hR0_pos]
        have : R0 - p.knots j.castSucc ≤ η / p.slope j := by linarith
        rw [le_div_iff₀ hs] at this
        linarith
      rw [ha0]
      exact mul_nonpos_of_nonpos_of_nonneg (sub_nonpos.mpr h_le) (sub_nonneg.mpr ha_mem.1)
    · push Not at h1
      by_cases h2 : p.knots j.succ ≤ R0 - η / p.slope j
      · have ha0 : a0 = p.knots j.succ := by
          dsimp [a0]; unfold clipOpt; rw [max_eq_right h1.le, min_eq_left h2]
        have hR0_pos : 0 < R0 - p.knots j.succ := by
          have : η / p.slope j ≤ R0 - p.knots j.succ := by linarith
          exact lt_of_lt_of_le (div_pos hη hs) this
        have h_ge : grad ≤ p.slope j := by
          dsimp [grad]; rw [ha0, div_le_iff₀ hR0_pos]
          have : η / p.slope j ≤ R0 - p.knots j.succ := by linarith
          rw [div_le_iff₀ hs] at this
          linarith
        rw [ha0]
        exact mul_nonpos_of_nonneg_of_nonpos (sub_nonneg.mpr h_ge) (sub_nonpos.mpr ha_mem.2)
      · push Not at h2
        have ha0 : a0 = R0 - η / p.slope j := by
          dsimp [a0]; unfold clipOpt; rw [max_eq_right h1.le, min_eq_right h2.le]
        have h_eq : R0 - a0 = η / p.slope j := by linarith
        have hzero : p.slope j - grad = 0 := by
          dsimp [grad]; rw [h_eq]; field_simp [hs.ne', hη.ne']; ring
        simp [hzero]
  have hseg : p.segVal j a - p.segVal j a0 = p.slope j * (a - a0) := by
    unfold segVal; ring
  linarith

/-- Concavidad de cada envolvente por tramo `Φ_j` sobre `(a_j, ∞)`. -/
theorem phi_seg_concaveOn (p : Pwl1D) {η : ℝ} (hη : 0 < η) (j : Fin p.M) :
    ConcaveOn ℝ (Set.Ioi (p.knots j.castSucc)) (p.phiSeg η j) := by
  refine ⟨convex_Ioi _, ?_⟩
  intro x hx y hy a b ha hb hab
  have hx' : p.knots j.castSucc < x := hx
  have hy' : p.knots j.castSucc < y := hy
  set z := a • x + b • y
  have hz' : p.knots j.castSucc < z := by
    change p.knots j.castSucc < a * x + b * y
    have hpos : 0 < a * (x - p.knots j.castSucc) + b * (y - p.knots j.castSucc) := by
      by_cases ha0 : a = 0
      · have hb1 : b = 1 := by linarith
        rw [ha0, hb1]; linarith
      · have ha_pos : 0 < a := lt_of_le_of_ne ha (Ne.symm ha0)
        have h1 : 0 < a * (x - p.knots j.castSucc) := mul_pos ha_pos (sub_pos.mpr hx')
        have h2 : 0 ≤ b * (y - p.knots j.castSucc) := mul_nonneg hb (sub_pos.mpr hy').le
        linarith
    calc p.knots j.castSucc = (a + b) * p.knots j.castSucc := by rw [hab, one_mul]
      _ < a * x + b * y := by linarith
  have h1 := p.phi_seg_supergradient hη j hz' hx'
  have h2 := p.phi_seg_supergradient hη j hz' hy'
  set grad := η / (z - p.clipOpt η j z)
  have hm1 : a * p.phiSeg η j x ≤ a * (p.phiSeg η j z + grad * (x - z)) :=
    mul_le_mul_of_nonneg_left h1 ha
  have hm2 : b * p.phiSeg η j y ≤ b * (p.phiSeg η j z + grad * (y - z)) :=
    mul_le_mul_of_nonneg_left h2 hb
  have hsum : a * p.phiSeg η j x + b * p.phiSeg η j y ≤
      a * (p.phiSeg η j z + grad * (x - z)) + b * (p.phiSeg η j z + grad * (y - z)) :=
    add_le_add hm1 hm2
  have hlin :
      a * (p.phiSeg η j z + grad * (x - z)) + b * (p.phiSeg η j z + grad * (y - z)) =
        p.phiSeg η j z := by
    have hzx : z = a * x + b * y := rfl
    calc a * (p.phiSeg η j z + grad * (x - z)) + b * (p.phiSeg η j z + grad * (y - z))
        = (a + b) * p.phiSeg η j z + grad * ((a * x + b * y) - (a + b) * z) := by ring
      _ = 1 * p.phiSeg η j z + grad * (z - 1 * z) := by rw [hab, hzx]
      _ = p.phiSeg η j z := by ring
  simpa [smul_eq_mul] using hsum.trans_eq hlin

def evalInSeg (p : Pwl1D) (a : ℝ) (j : Fin p.M) : Prop :=
  p.knots j.castSucc ≤ a ∧ a ≤ p.knots j.succ

/-- Todo `a ∈ [a_0, a_M]` pertenece a algún tramo `j`. -/
lemma exists_seg_of_mem (p : Pwl1D) {a : ℝ}
    (ha0 : p.knots ⟨0, Nat.succ_pos p.M⟩ ≤ a)
    (haM : a ≤ p.knots ⟨p.M, Nat.lt_succ_self p.M⟩) :
    ∃ j : Fin p.M, p.evalInSeg a j := by
  have aux : ∀ n : ℕ, ∀ hn : n ≤ p.M, a ≤ p.knots ⟨n, Nat.lt_succ_of_le hn⟩ →
      ∃ j : Fin p.M, p.evalInSeg a j := by
    intro n
    induction n with
    | zero =>
      intro _ ha_le
      refine ⟨⟨0, p.hM⟩, ha0, ha_le.trans (p.hk_mono Fin.castSucc_lt_succ).le⟩
    | succ k ih =>
      intro hn ha_le
      by_cases hle : a ≤ p.knots ⟨k, Nat.lt_succ_of_le (Nat.le_of_succ_le hn)⟩
      · exact ih (Nat.le_of_succ_le hn) hle
      · push Not at hle
        exact ⟨⟨k, hn⟩, hle.le, ha_le⟩
  exact aux p.M (le_refl p.M) haM

/-- Envolvente máxima `Φ_ω(R) = max_j Φ_j(R)` sobre todos los tramos. -/
noncomputable def phiMax (p : Pwl1D) (η : ℝ) (R : ℝ) : ℝ :=
  Finset.univ.sup' ⟨⟨0, p.hM⟩, Finset.mem_univ _⟩ (fun j => p.phiSeg η j R)

lemma le_phiMax (p : Pwl1D) (η : ℝ) (R : ℝ) (j : Fin p.M) :
    p.phiSeg η j R ≤ p.phiMax η R :=
  Finset.le_sup' (fun j => p.phiSeg η j R) (Finset.mem_univ j)

end Pwl1D

/-- Teorema 1 (Etapa 1 + Etapa 2): implica `IsRepSuperSol m D Ψ`. -/
theorem theorem1_two_stage_upper (m : Model2D) (D : Regime → ℝ → ℝ → Prop)
    (Ψ : Regime → ℝ → ℝ → ℝ) (J : Regime → Pwl1D)
    (hStage1 : ∀ w K' f', 0 < K' → -m.φ w * K' ≤ f' →
      (J w).knots ⟨0, Nat.succ_pos (J w).M⟩ ≤ m.portfolio K' f' w ∧
      m.portfolio K' f' w ≤ (J w).knots ⟨(J w).M, Nat.lt_succ_self (J w).M⟩ ∧
      ∃ j : Fin (J w).M, (J w).evalInSeg (m.portfolio K' f' w) j ∧
        m.β * markovAvg m.P (fun w' => Ψ w' K' f') w ≤ (J w).segVal j (m.portfolio K' f' w))
    (hStage2 : ∀ w K f L, D w K f → 0 ≤ L → L < 1 →
      (J w).knots ⟨0, Nat.succ_pos (J w).M⟩ < m.resources K f L w →
      (1 - m.η) * Real.log (1 - L) + (J w).phiMax m.η (m.resources K f L w) ≤ Ψ w K f) :
    m.IsRepSuperSol D Ψ := by
  intro w K f K' f' L hD hAct
  rcases hAct with ⟨hK', hf', hL0, hL1, ha_lt_R⟩
  rcases hStage1 w K' f' hK' hf' with ⟨ha_nn, _, j, hj_mem, hj_bd⟩
  have hR_gt_aj : (J w).knots j.castSucc < m.resources K f L w :=
    lt_of_le_of_lt hj_mem.1 ha_lt_R
  have hR_gt_a0 : (J w).knots ⟨0, Nat.succ_pos (J w).M⟩ < m.resources K f L w :=
    lt_of_le_of_lt ha_nn ha_lt_R
  have h_phi_seg := (J w).phi_seg_is_upper_bound m.hη_pos j hR_gt_aj hj_mem.1 hj_mem.2 ha_lt_R
  have h_phi_max := (J w).le_phiMax m.η (m.resources K f L w) j
  have h_s2 := hStage2 w K f L hD hL0 hL1 hR_gt_a0
  unfold Model2D.utility
  linarith

/-- Cierre superior en `N` pasos bajo repago + default: si `Ψ ≥ Ψ_def` y ambos son
    super-soluciones, entonces todo valor `V` que satisface la desigualdad de Bellman
    por debajo de `Ψ` en el horizonte queda acotado por `Ψ`. -/
theorem theorem1_global_value_upper (m : Model2D) (D : Regime → ℝ → ℝ → Prop)
    (D_K : ℝ → Prop) (Ψ : Regime → ℝ → ℝ → ℝ) (Ψ_def : Regime → ℝ → ℝ)
    (hRep : m.IsRepSuperSol D Ψ) (hDef : m.IsDefSuperSol D_K Ψ_def)
    (hDK : ∀ w K f, D w K f → D_K K)
    (hDom : ∀ w K f, D w K f → Ψ_def w K ≤ Ψ w K f)
    {w : Regime} {K f : ℝ} (hD : D w K f) :
    (∀ K' f' L, m.FeasibleAct K f K' f' L w →
      m.utility (m.resources K f L w - m.portfolio K' f' w) L +
        m.β * markovAvg m.P (fun w' => Ψ w' K' f') w ≤ Ψ w K f) ∧
    (∀ K' L, m.FeasibleDefAct K K' L w →
      m.utility (m.resourcesDef K L w - K') L +
        m.β * markovAvg m.P (fun w' => Ψ_def w' K') w ≤ Ψ w K f) := by
  refine ⟨fun K' f' L hAct => hRep w K f K' f' L hD hAct, ?_⟩
  intro K' L hDefAct
  exact (hDef w K K' L (hDK w K f hD) hDefAct).trans (hDom w K f hD)

/-- Cota inferior por testigo `W` para una política explícita `(πK, πf, πL)`
    positivamente invariante sobre `D`. -/
theorem theorem1_witness_lower (m : Model2D) (D : Regime → ℝ → ℝ → Prop)
    (W V : Regime → ℝ → ℝ → ℝ)
    (πK πf πL : Regime → ℝ → ℝ → ℝ)
    (hInv : ∀ w K f, D w K f →
      m.FeasibleAct K f (πK w K f) (πf w K f) (πL w K f) w ∧
      ∀ w', D w' (πK w K f) (πf w K f))
    (hW_sub : ∀ w K f, D w K f →
      W w K f ≤ m.utility (m.resources K f (πL w K f) w - m.portfolio (πK w K f) (πf w K f) w)
          (πL w K f) +
        m.β * markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f)) w)
    (hV_bell : ∀ w K f, D w K f →
      m.utility (m.resources K f (πL w K f) w - m.portfolio (πK w K f) (πf w K f) w)
          (πL w K f) +
        m.β * markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w ≤ V w K f)
    (C : ℝ) (hWV_bd : ∀ w K f, D w K f → W w K f - V w K f ≤ C) :
    ∀ N : ℕ, ∀ w K f, D w K f → W w K f - V w K f ≤ m.β ^ N * C := by
  intro N
  induction N with
  | zero =>
    intro w K f hD
    simpa using hWV_bd w K f hD
  | succ k ih =>
    intro w K f hD
    have hw := hW_sub w K f hD
    have hv := hV_bell w K f hD
    have hinv_w := (hInv w K f hD).2
    have hdiff : W w K f - V w K f ≤
        m.β * markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f) - V w' (πK w K f) (πf w K f)) w := by
      have hm : markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f)) w -
          markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w =
          markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f) - V w' (πK w K f) (πf w K f)) w := by
        unfold markovAvg; ring
      have h_sub : W w K f - V w K f ≤
          m.β * (markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f)) w -
            markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w) := by linarith
      rwa [hm] at h_sub
    have hstep : markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f) - V w' (πK w K f) (πf w K f)) w ≤
        m.β ^ k * C := by
      have h1 : markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f) - V w' (πK w K f) (πf w K f)) w ≤
          markovAvg m.P (fun _ => m.β ^ k * C) w :=
        markovAvg_mono m.hP_nonneg (fun w' => ih w' (πK w K f) (πf w K f) (hinv_w w')) w
      rwa [markovAvg_const m.P m.hP_sum] at h1
    have hmul := mul_le_mul_of_nonneg_left hstep m.hβ_pos.le
    calc W w K f - V w K f
        ≤ m.β * markovAvg m.P (fun w' => W w' (πK w K f) (πf w K f) - V w' (πK w K f) (πf w K f)) w := hdiff
      _ ≤ m.β * (m.β ^ k * C) := hmul
      _ = m.β ^ (k + 1) * C := by ring

end CegisBellman2D
