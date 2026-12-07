import CegisBellman2D.Basic

/-!
# Lemma2MarkovTail: Envolvente global de colas Markoviana y dominancia sobre default

Formaliza el Lema 2 completo (Sección 4.2, ecs. 11–12):
- Parte 1 (`lemma2_log_tail`): techo logarítmico global `Ψ_tail^log`
- Parte 2 (`lemma2_2slope_markov`, `lemma2_min_envelope_supersol`):
  cola lineal acoplada Markoviana `Ψ_2slope` bajo `(I - β P) C ≥ γ_1` y envolvente `min`
- Parte 3 (`default_Kinv_invariant`, `lemma2_default_dominance`):
  invariancia de `(0, K_inv]` en default y dominancia global partida sobre `U_def`.
-/

namespace CegisBellman2D

noncomputable section

/-- Riqueza ampliada `W_tilde(K, f) = q K + f + ((1 + r_s) / r_s) Y_max`. -/
def W_tilde (m : Model2D) (K f : ℝ) : ℝ :=
  m.q * K + f + ((1 + m.r_s) / m.r_s) * m.Y_max

/-- Constante logarítmica `C_tail`. -/
def C_tail (m : Model2D) : ℝ :=
  (m.η / (1 - m.β)) *
    (Real.log (1 - m.β) + (m.β / (1 - m.β)) * Real.log (m.β * (1 + m.r_s)))

/-- Techo logarítmico global `Ψ_tail^log(K, f)`. -/
def Psi_tail_log (m : Model2D) (K f : ℝ) : ℝ :=
  (m.η / (1 - m.β)) * Real.log (W_tilde m K f) + C_tail m

lemma one_add_rs_portfolio_ge (m : Model2D) {K' f' : ℝ} {w : Regime}
    (_hK' : 0 < K') :
    (1 + m.r_s) * K' + f' ≤ (1 + m.r_s) * m.portfolio K' f' w := by
  have hrs : 0 < 1 + m.r_s := by linarith [m.hrs_pos]
  by_cases hf : 0 ≤ f'
  · simp [Model2D.portfolio, Model2D.bondPrice, hf]
    have heq : (1 + m.r_s) * (K' + m.q_s * f') = (1 + m.r_s) * K' + ((1 + m.r_s) * m.q_s) * f' := by ring
    have hq : (1 + m.r_s) * m.q_s = 1 := by rw [mul_comm]; exact m.q_s_mul_one_add_rs
    rw [heq, hq, one_mul]
  · simp [Model2D.portfolio, Model2D.bondPrice, hf]
    have hden_ge : 1 + m.r_s ≤ m.R0 w + m.ψ w * ((-f') / K') ^ 2 := by
      have h1 : 0 ≤ m.ψ w * ((-f') / K') ^ 2 := by positivity [m.hψ w]
      linarith [m.hR0 w]
    have hden_pos : 0 < m.R0 w + m.ψ w * ((-f') / K') ^ 2 := lt_of_lt_of_le hrs hden_ge
    have hQ_le : (1 + m.r_s) * (m.R0 w + m.ψ w * ((-f') / K') ^ 2)⁻¹ ≤ 1 := by
      rw [← div_eq_mul_inv, div_le_one hden_pos]
      exact hden_ge
    have hmul : (1 + m.r_s) * (m.R0 w + m.ψ w * ((-f') / K') ^ 2)⁻¹ * (-f') ≤ 1 * (-f') :=
      mul_le_mul_of_nonneg_right hQ_le (by linarith)
    have heq : (1 + m.r_s) * (K' + (m.R0 w + m.ψ w * ((-f') / K') ^ 2)⁻¹ * f') =
        (1 + m.r_s) * K' - (1 + m.r_s) * (m.R0 w + m.ψ w * ((-f') / K') ^ 2)⁻¹ * (-f') := by ring
    linarith

lemma qK_add_f_le_portfolio (m : Model2D) {K' f' : ℝ} {w : Regime} (hK' : 0 < K') :
    m.q * K' + f' ≤ (1 + m.r_s) * m.portfolio K' f' w := by
  have h1 : m.q * K' + f' ≤ (1 + m.r_s) * K' + f' := by
    nlinarith [m.hq_lt, m.hrs_pos]
  exact h1.trans (one_add_rs_portfolio_ge m hK')

/-- Parte 1 del Lema 2: `Ψ_tail^log` es super-solución global de `T_rep` donde `W_tilde > 0`
    y la cartera futura es positiva. -/
theorem lemma2_log_tail (m : Model2D) (hY_nn : 0 ≤ m.Y_max)
    (h_port_pos : ∀ w K' f', 0 < K' → -m.φ w * K' ≤ f' → 0 < m.portfolio K' f' w)
    (hW_next : ∀ w K' f', 0 < K' → -m.φ w * K' ≤ f' → 0 < W_tilde m K' f') :
    m.IsRepSuperSol (fun _ K f => 0 < K ∧ 0 < W_tilde m K f) (fun _ K f => Psi_tail_log m K f) := by
  intro w K f K' f' L ⟨hK, hW⟩ ⟨hK', hf', hL0, hL1, ha_lt_R⟩
  set c := m.resources K f L w - m.portfolio K' f' w
  have hc_pos : 0 < c := sub_pos.mpr ha_lt_R
  have ha_pos : 0 < m.portfolio K' f' w := h_port_pos w K' f' hK' hf'
  have hF_le : m.F w K L ≤ m.Y_max := m.hF_le w K L hK.le hL0 hL1
  have hq_le := qK_add_f_le_portfolio m (f' := f') (w := w) hK'
  have hrs_pos : 0 < 1 + m.r_s := by linarith [m.hrs_pos]
  have h1mb_pos : 0 < 1 - m.β := sub_pos.mpr m.hβ_lt
  have hW_sub_pos : 0 < W_tilde m K f - c := by
    have heq : W_tilde m K f - c =
        m.portfolio K' f' w + (((1 + m.r_s) / m.r_s) * m.Y_max - m.F w K L) := by
      unfold c W_tilde Model2D.resources; ring
    have hY_ge : m.Y_max ≤ ((1 + m.r_s) / m.r_s) * m.Y_max := by
      have h1 : 1 ≤ (1 + m.r_s) / m.r_s := by rw [le_div_iff₀ m.hrs_pos]; linarith
      nlinarith
    linarith
  have hW_next_pos : 0 < (1 + m.r_s) * (W_tilde m K f - c) := mul_pos hrs_pos hW_sub_pos
  have hW_next_le : W_tilde m K' f' ≤ (1 + m.r_s) * (W_tilde m K f - c) := by
    have hrs_ne : m.r_s ≠ 0 := ne_of_gt m.hrs_pos
    have hid : (1 + m.r_s) * ((1 + m.r_s) / m.r_s * m.Y_max - m.Y_max) =
        ((1 + m.r_s) / m.r_s) * m.Y_max := by field_simp [hrs_ne]; ring
    have hsub : W_tilde m K f - c =
        m.portfolio K' f' w + ((1 + m.r_s) / m.r_s * m.Y_max - m.F w K L) := by
      unfold c W_tilde Model2D.resources; ring
    have hmul : (1 + m.r_s) * ((1 + m.r_s) / m.r_s * m.Y_max - m.Y_max) ≤
        (1 + m.r_s) * ((1 + m.r_s) / m.r_s * m.Y_max - m.F w K L) := by nlinarith
    rw [hsub, mul_add]
    unfold W_tilde
    linarith
  have hlog_next : Real.log (W_tilde m K' f') ≤ Real.log ((1 + m.r_s) * (W_tilde m K f - c)) :=
    Real.log_le_log (hW_next w K' f' hK' hf') hW_next_le
  have hlog_prod : Real.log ((1 + m.r_s) * (W_tilde m K f - c)) =
      Real.log (1 + m.r_s) + Real.log (W_tilde m K f - c) :=
    Real.log_mul (ne_of_gt hrs_pos) (ne_of_gt hW_sub_pos)
  have h_one_mL : 1 - L ≤ 1 := by linarith
  have h_one_mL_pos : 0 < 1 - L := sub_pos.mpr hL1
  have h_log_1mL : (1 - m.η) * Real.log (1 - L) ≤ 0 := by
    have hle0 : Real.log (1 - L) ≤ 0 := Real.log_nonpos h_one_mL_pos.le h_one_mL
    have h1mη : 0 ≤ 1 - m.η := sub_nonneg.mpr m.hη_lt.le
    exact mul_nonpos_of_nonneg_of_nonpos h1mη hle0
  have h_util : m.utility c L ≤ m.η * Real.log c := by
    unfold Model2D.utility; linarith
  have h_conc : m.η * Real.log c + m.β * (m.η / (1 - m.β)) * Real.log (W_tilde m K f - c) ≤
      (m.η / (1 - m.β)) * Real.log (W_tilde m K f) +
        (m.η * Real.log (1 - m.β) + m.β * (m.η / (1 - m.β)) * Real.log m.β) := by
    have h1 : Real.log (c / ((1 - m.β) * W_tilde m K f)) ≤
        c / ((1 - m.β) * W_tilde m K f) - 1 :=
      Real.log_le_sub_one_of_pos (div_pos hc_pos (mul_pos h1mb_pos hW))
    have h2 : Real.log ((W_tilde m K f - c) / (m.β * W_tilde m K f)) ≤
        (W_tilde m K f - c) / (m.β * W_tilde m K f) - 1 :=
      Real.log_le_sub_one_of_pos (div_pos hW_sub_pos (mul_pos m.hβ_pos hW))
    have h1_mul := mul_le_mul_of_nonneg_left h1 h1mb_pos.le
    have h2_mul := mul_le_mul_of_nonneg_left h2 m.hβ_pos.le
    have h_sum_le : (1 - m.β) * Real.log (c / ((1 - m.β) * W_tilde m K f)) +
        m.β * Real.log ((W_tilde m K f - c) / (m.β * W_tilde m K f)) ≤ 0 := by
      have h_rhs : (1 - m.β) * (c / ((1 - m.β) * W_tilde m K f) - 1) +
          m.β * ((W_tilde m K f - c) / (m.β * W_tilde m K f) - 1) = 0 := by
        have h1mb_ne : 1 - m.β ≠ 0 := ne_of_gt h1mb_pos
        have hβ_ne : m.β ≠ 0 := ne_of_gt m.hβ_pos
        have hW_ne : W_tilde m K f ≠ 0 := ne_of_gt hW
        field_simp [h1mb_ne, hβ_ne, hW_ne]
        ring
      linarith
    have h_log1 : Real.log (c / ((1 - m.β) * W_tilde m K f)) =
        Real.log c - (Real.log (1 - m.β) + Real.log (W_tilde m K f)) := by
      rw [Real.log_div (ne_of_gt hc_pos) (ne_of_gt (mul_pos h1mb_pos hW)),
        Real.log_mul (ne_of_gt h1mb_pos) (ne_of_gt hW)]
    have h_log2 : Real.log ((W_tilde m K f - c) / (m.β * W_tilde m K f)) =
        Real.log (W_tilde m K f - c) - (Real.log m.β + Real.log (W_tilde m K f)) := by
      rw [Real.log_div (ne_of_gt hW_sub_pos) (ne_of_gt (mul_pos m.hβ_pos hW)),
        Real.log_mul (ne_of_gt m.hβ_pos) (ne_of_gt hW)]
    rw [h_log1, h_log2] at h_sum_le
    have h_coeff : 0 < m.η / (1 - m.β) := div_pos m.hη_pos h1mb_pos
    have h_scaled := mul_le_mul_of_nonneg_left h_sum_le h_coeff.le
    have h1mb_ne : 1 - m.β ≠ 0 := ne_of_gt h1mb_pos
    have h_eqL : m.η / (1 - m.β) *
        ((1 - m.β) * (Real.log c - (Real.log (1 - m.β) + Real.log (W_tilde m K f))) +
         m.β * (Real.log (W_tilde m K f - c) - (Real.log m.β + Real.log (W_tilde m K f)))) =
        m.η * Real.log c + m.β * (m.η / (1 - m.β)) * Real.log (W_tilde m K f - c) -
        ((m.η / (1 - m.β)) * Real.log (W_tilde m K f) +
          (m.η * Real.log (1 - m.β) + m.β * (m.η / (1 - m.β)) * Real.log m.β)) := by
      field_simp [h1mb_ne]; ring
    linarith
  have h_avg : markovAvg m.P (fun _ => Psi_tail_log m K' f') w = Psi_tail_log m K' f' := by
    unfold markovAvg
    have hsum : m.P w .G + m.P w .B = 1 := m.hP_sum w
    rw [show m.P w Regime.G * Psi_tail_log m K' f' + m.P w Regime.B * Psi_tail_log m K' f' =
      (m.P w Regime.G + m.P w Regime.B) * Psi_tail_log m K' f' by ring, hsum, one_mul]
  rw [h_avg]
  unfold Psi_tail_log
  have h_step : m.η * Real.log c +
      m.β * ((m.η / (1 - m.β)) * Real.log (W_tilde m K' f') + C_tail m) ≤
      m.η * Real.log c +
        m.β * ((m.η / (1 - m.β)) * (Real.log (1 + m.r_s) + Real.log (W_tilde m K f - c)) +
          C_tail m) := by
    have hcoeff : 0 ≤ m.β * (m.η / (1 - m.β)) :=
      mul_nonneg m.hβ_pos.le (div_nonneg m.hη_pos.le h1mb_pos.le)
    nlinarith [hlog_next, hlog_prod]
  have h_C_eq : m.β * ((m.η / (1 - m.β)) * Real.log (1 + m.r_s) + C_tail m) +
      (m.η * Real.log (1 - m.β) + m.β * (m.η / (1 - m.β)) * Real.log m.β) =
      C_tail m := by
    unfold C_tail
    have h1mb_ne : 1 - m.β ≠ 0 := ne_of_gt h1mb_pos
    have h_log_mul : Real.log (m.β * (1 + m.r_s)) = Real.log m.β + Real.log (1 + m.r_s) :=
      Real.log_mul (ne_of_gt m.hβ_pos) (ne_of_gt hrs_pos)
    rw [h_log_mul]
    field_simp [h1mb_ne]
    ring
  have h_assoc : m.η * Real.log c +
      m.β * ((m.η / (1 - m.β)) * (Real.log (1 + m.r_s) + Real.log (W_tilde m K f - c)) +
        C_tail m) =
      (m.η * Real.log c + m.β * (m.η / (1 - m.β)) * Real.log (W_tilde m K f - c)) +
        m.β * ((m.η / (1 - m.β)) * Real.log (1 + m.r_s) + C_tail m) := by ring
  linarith [h_util, h_conc, h_step, h_C_eq, h_assoc]

/-- Cola lineal acoplada Markoviana `Ψ_2slope(K, f, ω) = m ((1 + r_s) K + f) + C_ω`. -/
def Psi_2slope (m : Model2D) (m_slope : ℝ) (C : Regime → ℝ) (w : Regime) (K f : ℝ) : ℝ :=
  m_slope * ((1 + m.r_s) * K + f) + C w

/-- Término `γ_{1,ω}` del Lema 2 (ec. 11). -/
def gamma1 (m : Model2D) (m_slope : ℝ) (s1 : Regime → ℝ) (w : Regime) : ℝ :=
  let m1 := m_slope * (1 + m.r_s)
  m.η * Real.log (m.η / (m.β * m1)) - m.η + s1 w

/-- Cota de maximización en consumo: `η ln c - β m_1 c ≤ η ln(η / (β m_1)) - η`. -/
lemma log_linear_max_bound {η β m1 c : ℝ} (hη : 0 < η) (hβ : 0 < β) (hm1 : 0 < m1) (hc : 0 < c) :
    η * Real.log c - β * m1 * c ≤ η * Real.log (η / (β * m1)) - η := by
  set c_star := η / (β * m1)
  have hcs_pos : 0 < c_star := div_pos hη (mul_pos hβ hm1)
  have hlog := Real.log_le_sub_one_of_pos (div_pos hc hcs_pos)
  rw [Real.log_div hc.ne' hcs_pos.ne'] at hlog
  have h1 : η * (Real.log c - Real.log c_star) ≤ η * (c / c_star - 1) :=
    mul_le_mul_of_nonneg_left hlog hη.le
  have h2 : η * (c / c_star - 1) = β * m1 * c - η := by
    dsimp [c_star]; field_simp [hη.ne', hβ.ne', hm1.ne']
  linarith

/-- Parte 2 del Lema 2: `Ψ_2slope` es super-solución global en `f ≥ -φ_max K` bajo `(I - β P) C ≥ γ_1`. -/
theorem lemma2_2slope_markov (m : Model2D) (m_slope φ_max : ℝ)
    (hm_pos : 0 < m_slope) (_hφ_max : ∀ w, m.φ w ≤ φ_max)
    (C s1 : Regime → ℝ)
    (hs1 : ∀ w K L, 0 ≤ K → 0 ≤ L → L < 1 →
      let m1 := m_slope * (1 + m.r_s)
      let δ_eff := (1 - m.β * m.q) - ((1 - m.β * (1 + m.r_s)) / (1 + m.r_s)) * φ_max
      m1 * (m.β * m.F w K L - δ_eff * K) + (1 - m.η) * Real.log (1 - L) ≤ s1 w)
    (hC_coup : ∀ w, gamma1 m m_slope s1 w + m.β * markovAvg m.P C w ≤ C w) :
    m.IsRepSuperSol (fun _ K f => 0 < K ∧ -φ_max * K ≤ f) (Psi_2slope m m_slope C) := by
  intro w K f K' f' L ⟨hK, hf_lo⟩ ⟨hK', _, hL0, hL1, ha_lt_R⟩
  set c := m.resources K f L w - m.portfolio K' f' w
  have hc_pos : 0 < c := sub_pos.mpr ha_lt_R
  set m1 := m_slope * (1 + m.r_s)
  have hm1_pos : 0 < m1 := mul_pos hm_pos (by linarith [m.hrs_pos])
  have h_fut_le : markovAvg m.P (fun w' => Psi_2slope m m_slope C w' K' f') w ≤
      m1 * m.portfolio K' f' w + markovAvg m.P C w := by
    have hconst : markovAvg m.P (fun _ => m_slope * ((1 + m.r_s) * K' + f')) w =
        m_slope * ((1 + m.r_s) * K' + f') := markovAvg_const m.P m.hP_sum _ w
    have hadd : markovAvg m.P (fun w' => Psi_2slope m m_slope C w' K' f') w =
        m_slope * ((1 + m.r_s) * K' + f') + markovAvg m.P C w := by
      unfold Psi_2slope
      rw [markovAvg_add, hconst]
    rw [hadd]
    have hport := one_add_rs_portfolio_ge m (f' := f') (w := w) hK'
    have hmul : m_slope * ((1 + m.r_s) * K' + f') ≤ m1 * m.portfolio K' f' w := by
      dsimp [m1]; rw [mul_assoc]; exact mul_le_mul_of_nonneg_left hport hm_pos.le
    linarith
  have h_c_bd := log_linear_max_bound m.hη_pos m.hβ_pos hm1_pos hc_pos
  have h_res_id : m.β * m1 * m.portfolio K' f' w =
      m.β * m1 * m.resources K f L w - m.β * m1 * c := by
    dsimp [c]; ring
  have h_s1 := hs1 w K L hK.le hL0 hL1
  have h_coup := hC_coup w
  have h_f_term : (m.β * m1 - m_slope) * f ≤
      m1 * (((1 - m.β * (1 + m.r_s)) / (1 + m.r_s)) * φ_max * K) := by
    have hrs_ne : 1 + m.r_s ≠ 0 := by linarith [m.hrs_pos]
    have hnonneg : 0 ≤ 1 - m.β * (1 + m.r_s) := by linarith [m.himp]
    have h1 : -m_slope * (1 - m.β * (1 + m.r_s)) * f ≤
        -m_slope * (1 - m.β * (1 + m.r_s)) * (-φ_max * K) := by
      have : 0 ≤ m_slope * (1 - m.β * (1 + m.r_s)) := mul_nonneg hm_pos.le hnonneg
      nlinarith
    have h2 : -m_slope * (1 - m.β * (1 + m.r_s)) * (-φ_max * K) =
        m1 * (((1 - m.β * (1 + m.r_s)) / (1 + m.r_s)) * φ_max * K) := by
      dsimp [m1]; field_simp [hrs_ne]
    have hcoef : m.β * m1 - m_slope = -m_slope * (1 - m.β * (1 + m.r_s)) := by
      dsimp [m1]; ring
    linarith
  have h_alg : m.β * m1 * m.resources K f L w - Psi_2slope m m_slope C w K f =
      m1 * (m.β * m.F w K L -
        ((1 - m.β * m.q) - ((1 - m.β * (1 + m.r_s)) / (1 + m.r_s)) * φ_max) * K) +
      ((m.β * m1 - m_slope) * f -
        m1 * (((1 - m.β * (1 + m.r_s)) / (1 + m.r_s)) * φ_max * K)) - C w := by
    unfold Model2D.resources Psi_2slope; dsimp [m1]; ring
  unfold Model2D.utility gamma1 at *
  have h_beta_fut : m.β * markovAvg m.P (fun w' => Psi_2slope m m_slope C w' K' f') w ≤
      m.β * (m1 * m.portfolio K' f' w + markovAvg m.P C w) :=
    mul_le_mul_of_nonneg_left h_fut_le m.hβ_pos.le
  linarith

/-- Corolario del Lema 2: el mínimo puntual de dos super-soluciones es super-solución. -/
theorem lemma2_min_envelope_supersol (m : Model2D) (D : Regime → ℝ → ℝ → Prop)
    (Ψ1 Ψ2 : Regime → ℝ → ℝ → ℝ)
    (h1 : m.IsRepSuperSol D Ψ1) (h2 : m.IsRepSuperSol D Ψ2) :
    m.IsRepSuperSol D (fun w K f => min (Ψ1 w K f) (Ψ2 w K f)) := by
  intro w K f K' f' L hD hAct
  have hm1 : markovAvg m.P (fun w' => min (Ψ1 w' K' f') (Ψ2 w' K' f')) w ≤
      markovAvg m.P (fun w' => Ψ1 w' K' f') w :=
    markovAvg_mono m.hP_nonneg (fun w' => min_le_left _ _) w
  have hm2 : markovAvg m.P (fun w' => min (Ψ1 w' K' f') (Ψ2 w' K' f')) w ≤
      markovAvg m.P (fun w' => Ψ2 w' K' f') w :=
    markovAvg_mono m.hP_nonneg (fun w' => min_le_right _ _) w
  have hb1 := h1 w K f K' f' L hD hAct
  have hb2 := h2 w K f K' f' L hD hAct
  refine le_min ?_ ?_
  · linarith [mul_le_mul_of_nonneg_left hm1 m.hβ_pos.le]
  · linarith [mul_le_mul_of_nonneg_left hm2 m.hβ_pos.le]

/-- Invariancia de `(0, K_inv]` bajo default cuando `K_inv * (1 - q) ≥ Y_def_max`. -/
theorem default_Kinv_invariant (m : Model2D) {K_inv K K' L : ℝ}
    (hK_inv : m.Y_def_max ≤ K_inv * (1 - m.q))
    (hK : 0 ≤ K) (hK_le : K ≤ K_inv) (hDefAct : m.FeasibleDefAct K K' L w) :
    K' ≤ K_inv := by
  rcases hDefAct with ⟨_, hL0, hL1, hK'_lt⟩
  have hF_le : m.F_def w K L ≤ m.Y_def_max :=
    (m.hFdef_le w K L hK hL0 hL1).trans (m.hYdef_le w)
  have hres : m.resourcesDef K L w ≤ m.q * K_inv + m.Y_def_max := by
    unfold Model2D.resourcesDef
    nlinarith [m.hq_pos]
  linarith

/-- Término `γ_{2,ω}^{outer}` del Lema 2 (ec. 12). -/
def gamma2_outer (m : Model2D) (m_d K_inv : ℝ) (w : Regime) : ℝ :=
  m.η * Real.log (m.η / (m.β * m_d)) - m.η +
    m_d * (m.β * m.Y_def w - (1 - m.β * m.q) * K_inv)

/-- Envolvente partida `U_def` sobre `K > 0` para dominancia sobre default. -/
def U_def (Ψ_def : Regime → ℝ → ℝ) (m_d : ℝ) (C : Regime → ℝ) (K_inv : ℝ)
    (w : Regime) (K : ℝ) : ℝ :=
  if K ≤ K_inv then Ψ_def w K else m_d * K + C w

/-- Parte 3 del Lema 2: dominancia global partida sobre `Psi_def` en todo `K > 0, f ≥ -φ_max K`. -/
theorem lemma2_default_dominance (m : Model2D) (m_slope φ_max K_inv : ℝ)
    (hm_pos : 0 < m_slope)
    (hm_d_pos : 0 < m_slope * (1 + m.r_s - φ_max))
    (hK_inv : m.Y_def_max ≤ K_inv * (1 - m.q))
    (Ψ_def : Regime → ℝ → ℝ) (C : Regime → ℝ)
    (hDef_in : m.IsDefSuperSol (fun K => 0 < K ∧ K ≤ K_inv) Ψ_def)
    (h_in_dom : ∀ w K, 0 < K → K ≤ K_inv → Ψ_def w K ≤ m_slope * (1 + m.r_s - φ_max) * K + C w)
    (hC_outer : ∀ w, gamma2_outer m (m_slope * (1 + m.r_s - φ_max)) K_inv w +
      m.β * markovAvg m.P C w ≤ C w) :
    m.IsDefSuperSol (fun K => 0 < K) (U_def Ψ_def (m_slope * (1 + m.r_s - φ_max)) C K_inv) ∧
    (∀ w K f, 0 < K → -φ_max * K ≤ f →
      U_def Ψ_def (m_slope * (1 + m.r_s - φ_max)) C K_inv w K ≤
        m_slope * (1 + m.r_s - φ_max) * K + C w ∧
      m_slope * (1 + m.r_s - φ_max) * K + C w ≤ Psi_2slope m m_slope C w K f) := by
  set m_d := m_slope * (1 + m.r_s - φ_max)
  have hU_le : ∀ w K, 0 < K → U_def Ψ_def m_d C K_inv w K ≤ m_d * K + C w := by
    intro w K hK
    unfold U_def
    split_ifs with hle
    · exact h_in_dom w K hK hle
    · exact le_rfl
  refine ⟨?_, ?_⟩
  · intro w K K' L hK hDefAct
    rcases hDefAct with ⟨hK', hL0, hL1, hK'_lt⟩
    by_cases hle : K ≤ K_inv
    · have hK'_le := default_Kinv_invariant m hK_inv hK.le hle ⟨hK', hL0, hL1, hK'_lt⟩
      have hsub := hDef_in w K K' L ⟨hK, hle⟩ ⟨hK', hL0, hL1, hK'_lt⟩
      have heq1 : U_def Ψ_def m_d C K_inv w K = Ψ_def w K := by simp [U_def, hle]
      have heq2 : ∀ w', U_def Ψ_def m_d C K_inv w' K' = Ψ_def w' K' := fun w' => by simp [U_def, hK'_le]
      simpa [heq1, heq2] using hsub
    · push Not at hle
      have heq1 : U_def Ψ_def m_d C K_inv w K = m_d * K + C w := by simp [U_def, not_le.mpr hle]
      rw [heq1]
      set c := m.resourcesDef K L w - K'
      have hc_pos : 0 < c := sub_pos.mpr hK'_lt
      have h_fut : markovAvg m.P (fun w' => U_def Ψ_def m_d C K_inv w' K') w ≤
          m_d * K' + markovAvg m.P C w := by
        have h1 : markovAvg m.P (fun w' => U_def Ψ_def m_d C K_inv w' K') w ≤
            markovAvg m.P (fun w' => m_d * K' + C w') w :=
          markovAvg_mono m.hP_nonneg (fun w' => hU_le w' K' hK') w
        rwa [markovAvg_add, markovAvg_const m.P m.hP_sum] at h1
      have h_c_bd := log_linear_max_bound m.hη_pos m.hβ_pos hm_d_pos hc_pos
      have h_leis : (1 - m.η) * Real.log (1 - L) ≤ 0 := by
        have h1mL_pos : 0 < 1 - L := sub_pos.mpr hL1
        have h1mL_le : 1 - L ≤ 1 := by linarith
        exact mul_nonpos_of_nonneg_of_nonpos (sub_nonneg.mpr m.hη_lt.le) (Real.log_nonpos h1mL_pos.le h1mL_le)
      have hF_le : m.F_def w K L ≤ m.Y_def w := m.hFdef_le w K L hK.le hL0 hL1
      have h1mbq : 0 < 1 - m.β * m.q := by nlinarith [m.hβ_lt, m.hq_lt, m.hβ_pos, m.hq_pos]
      have hK_ineq : -(1 - m.β * m.q) * K ≤ -(1 - m.β * m.q) * K_inv := by nlinarith
      have hK'_id : m.β * m_d * K' = m.β * m_d * m.resourcesDef K L w - m.β * m_d * c := by
        dsimp [c]; ring
      have h_beta_fut : m.β * markovAvg m.P (fun w' => U_def Ψ_def m_d C K_inv w' K') w ≤
          m.β * (m_d * K' + markovAvg m.P C w) :=
        mul_le_mul_of_nonneg_left h_fut m.hβ_pos.le
      have h_coup := hC_outer w
      unfold Model2D.utility Model2D.resourcesDef gamma2_outer at *
      nlinarith [mul_le_mul_of_nonneg_left hF_le (mul_nonneg m.hβ_pos.le hm_d_pos.le)]
  · intro w K f hK hf_lo
    refine ⟨hU_le w K hK, ?_⟩
    unfold Psi_2slope
    have : m_d * K = m_slope * ((1 + m.r_s) * K - φ_max * K) := by dsimp [m_d]; ring
    nlinarith [mul_le_mul_of_nonneg_left hf_lo hm_pos.le]

end
end CegisBellman2D
