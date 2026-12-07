import CegisBellman2D.Basic
import Mathlib.Analysis.Calculus.MeanValue
import Mathlib.Analysis.Calculus.Deriv.Pow
import Mathlib.Analysis.Calculus.Deriv.Inv
import Mathlib.Analysis.SpecialFunctions.Pow.Real

/-!
# Lemma1Portfolio: Regularidad del spread y monotonicidad estricta de la cartera

Formaliza el Lema 1 (Sección 4.1, ecs. 8–10):
- `h_func(R0, ψ, x) = (2 * ψ * x^3) / (R0 + ψ * x^2)^2`
- `lemma1_edge_pos`: `a(K', -φ_ω K', ω) > 0` y es estrictamente creciente en `K' > 0`
- `lemma1_deriv_f_pos` y `lemma1_strictMono_f`: `∂_{f'} a > 0` y `StrictMonoOn` en `[-φ_ω K', ∞)`
  incluyendo el cruce continuo en `f' = 0`
- `lemma1_deriv_K_pos` y `lemma1_strictMono_K`: `∂_{K'} a = 1 - h(x) > 0` y `StrictMonoOn` en `K'`
- `lemma1_portfolio_pos`: `a(K', f', ω) > 0` en todo el dominio colateral factible.
-/

namespace CegisBellman2D

/-- Función `h(x) = 2 ψ x^3 / (R0 + ψ x^2)^2`. -/
noncomputable def h_func (R0 ψ x : ℝ) : ℝ :=
  (2 * ψ * x ^ 3) / (R0 + ψ * x ^ 2) ^ 2

/-- Bloque de hipótesis cerradas del Lema 1 por régimen. -/
structure Lemma1Hyps (m : Model2D) (w : Regime) : Prop where
  laffer : m.ψ w * (m.φ w) ^ 2 < m.R0 w
  h_lt_one : h_func (m.R0 w) (m.ψ w) (m.φ w) < 1
  edge_pos : m.φ w / (m.R0 w + m.ψ w * (m.φ w) ^ 2) < 1

lemma laffer_iff_sqrt {R0 ψ φ : ℝ} (_hR0 : 0 < R0) (hψ : 0 < ψ) (hφ : 0 ≤ φ) :
    ψ * φ ^ 2 < R0 ↔ φ < Real.sqrt (R0 / ψ) := by
  rw [Real.lt_sqrt hφ]
  constructor
  · intro h; rw [lt_div_iff₀ hψ]; nlinarith
  · intro h; rw [lt_div_iff₀ hψ] at h; nlinarith

lemma h_func_mono {R0 ψ x y : ℝ} (hR0 : 0 < R0) (hψ : 0 ≤ ψ)
    (hx : 0 ≤ x) (hxy : x ≤ y) (hy : ψ * y ^ 2 < R0) :
    h_func R0 ψ x ≤ h_func R0 ψ y := by
  unfold h_func
  have d_pos : ∀ z, 0 ≤ z → 0 < R0 + ψ * z ^ 2 := fun z _ => by positivity
  have dx : 0 < (R0 + ψ * x ^ 2) ^ 2 := pow_pos (d_pos x hx) 2
  have dy : 0 < (R0 + ψ * y ^ 2) ^ 2 := pow_pos (d_pos y (hx.trans hxy)) 2
  rw [div_le_div_iff₀ dx dy, ← sub_nonneg]
  have hfac :
      2 * ψ * y ^ 3 * (R0 + ψ * x ^ 2) ^ 2 - 2 * ψ * x ^ 3 * (R0 + ψ * y ^ 2) ^ 2 =
        2 * ψ * (y - x) *
          (R0 ^ 2 * (y ^ 2 + y * x + x ^ 2) + ψ * x ^ 2 * y ^ 2 * (2 * R0 - ψ * x * y)) := by
    ring
  rw [hfac]
  have hy_nonneg : 0 ≤ y := hx.trans hxy
  have h1 : 0 ≤ y - x := sub_nonneg.mpr hxy
  have h2 : 0 ≤ R0 ^ 2 * (y ^ 2 + y * x + x ^ 2) := by positivity
  have hxy_le_yy : ψ * x * y ≤ ψ * y ^ 2 := by
    have : x * y ≤ y * y := mul_le_mul_of_nonneg_right hxy hy_nonneg
    nlinarith
  have h3 : 0 ≤ 2 * R0 - ψ * x * y := by linarith
  have h4 : 0 ≤ ψ * x ^ 2 * y ^ 2 * (2 * R0 - ψ * x * y) := by positivity
  positivity

lemma portfolio_nonneg_f {m : Model2D} {K' f' : ℝ} {w : Regime} (hf : 0 ≤ f') :
    m.portfolio K' f' w = K' + m.q_s * f' := by
  simp [Model2D.portfolio, Model2D.bondPrice, hf]

lemma portfolio_neg_f {m : Model2D} {K' f' : ℝ} {w : Regime} (hf : f' < 0) :
    m.portfolio K' f' w = K' + f' / (m.R0 w + m.ψ w * ((-f') / K') ^ 2) := by
  have hnot : ¬ (0 ≤ f') := not_le.mpr hf
  simp [Model2D.portfolio, Model2D.bondPrice, hnot]
  ring

/-- Sobre la arista colateral `f' = -φ_ω K'`, la cartera `a(K', -φ_ω K', ω)` es positiva y creciente. -/
theorem lemma1_edge_pos (m : Model2D) (w : Regime) (h : Lemma1Hyps m w) :
    (∀ K', 0 < K' → 0 < m.portfolio K' (-m.φ w * K') w) ∧
    StrictMonoOn (fun K' => m.portfolio K' (-m.φ w * K') w) (Set.Ioi 0) := by
  have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
  have hden_pos : 0 < m.R0 w + m.ψ w * (m.φ w) ^ 2 := by positivity [m.hψ w]
  have hc_pos : 0 < 1 - m.φ w / (m.R0 w + m.ψ w * (m.φ w) ^ 2) := sub_pos.mpr h.edge_pos
  have hedge_eq : ∀ K', 0 < K' →
      m.portfolio K' (-m.φ w * K') w =
        K' * (1 - m.φ w / (m.R0 w + m.ψ w * (m.φ w) ^ 2)) := by
    intro K' hK'
    by_cases hφ0 : m.φ w = 0
    · simp [hφ0, Model2D.portfolio, Model2D.bondPrice]
    · have hφ_pos : 0 < m.φ w := lt_of_le_of_ne (m.hφ w) (Ne.symm hφ0)
      have hf_neg : -m.φ w * K' < 0 := by nlinarith
      rw [portfolio_neg_f hf_neg]
      have hratio : (-(-m.φ w * K')) / K' = m.φ w := by
        have hne : K' ≠ 0 := ne_of_gt hK'
        field_simp
      rw [hratio]
      ring
  refine ⟨?_, ?_⟩
  · intro K' hK'
    rw [hedge_eq K' hK']
    exact mul_pos hK' hc_pos
  · intro K1 hK1 K2 hK2 hK12
    dsimp only
    rw [hedge_eq K1 hK1, hedge_eq K2 hK2]
    exact mul_lt_mul_of_pos_right hK12 hc_pos

/-- Derivada respecto de `f'` en la región de deuda `(-φ_ω K', 0)`. -/
theorem lemma1_deriv_f_pos (m : Model2D) (w : Regime) (h : Lemma1Hyps m w)
    {K' f' : ℝ} (hK' : 0 < K') (hf_lo : -m.φ w * K' ≤ f') (hf_hi : f' < 0) :
    let x := (-f') / K'
    let g := m.R0 w + m.ψ w * x ^ 2
    HasDerivAt (fun f => m.portfolio K' f w) ((m.R0 w - m.ψ w * x ^ 2) / g ^ 2) f' ∧
      0 < (m.R0 w - m.ψ w * x ^ 2) / g ^ 2 := by
  have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
  have hψ_nn : 0 ≤ m.ψ w := m.hψ w
  have hx_nn : 0 ≤ (-f') / K' := div_nonneg (by linarith) hK'.le
  have hx_le : (-f') / K' ≤ m.φ w := by
    rw [div_le_iff₀ hK']
    linarith
  have hg_pos : 0 < m.R0 w + m.ψ w * ((-f') / K') ^ 2 := by positivity
  have hnum_pos : 0 < m.R0 w - m.ψ w * ((-f') / K') ^ 2 := by
    have : m.ψ w * ((-f') / K') ^ 2 ≤ m.ψ w * (m.φ w) ^ 2 :=
      mul_le_mul_of_nonneg_left (pow_le_pow_left₀ hx_nn hx_le 2) hψ_nn
    linarith [h.laffer]
  refine ⟨?_, div_pos hnum_pos (pow_pos hg_pos 2)⟩
  -- Equivalencia local con la fórmula racional en una vecindad de f' < 0
  have hev : (fun f => m.portfolio K' f w) =ᶠ[nhds f']
      (fun f => K' + f / (m.R0 w + m.ψ w * ((-f) / K') ^ 2)) := by
    filter_upwards [ eventually_lt_nhds hf_hi ] with f hf
    exact portfolio_neg_f hf
  refine HasDerivAt.congr_of_eventuallyEq ?_ hev
  have hg_ne : m.R0 w + m.ψ w * ((-f') / K') ^ 2 ≠ 0 := ne_of_gt hg_pos
  have hK_ne : K' ≠ 0 := ne_of_gt hK'
  have hd_x : HasDerivAt (fun f => (-f) / K') (-1 / K') f' := by
    simpa [neg_div] using ((hasDerivAt_id f').neg.div_const K')
  have hd_x2 : HasDerivAt (fun f => ((-f) / K') ^ 2) (2 * ((-f') / K') * (-1 / K')) f' := by
    have hmul := hd_x.mul hd_x
    have heq : (fun f => ((-f) / K') ^ 2) = (fun f => ((-f) / K') * ((-f) / K')) := by
      ext f; ring
    rw [heq]
    convert hmul using 1
    ring
  have hd_g : HasDerivAt (fun f => m.R0 w + m.ψ w * ((-f) / K') ^ 2)
      (m.ψ w * (2 * ((-f') / K') * (-1 / K'))) f' :=
    (hd_x2.const_mul (m.ψ w)).const_add (m.R0 w)
  have hd_div := (hasDerivAt_id f').div hd_g hg_ne
  have hd_all : HasDerivAt (fun f => K' + f / (m.R0 w + m.ψ w * ((-f) / K') ^ 2)) _ f' :=
    hd_div.const_add K'
  dsimp only [id_eq] at hd_all
  convert hd_all using 1
  field_simp [hg_ne, hK_ne]
  ring

/-- Monotonicidad estricta de `f' ↦ a(K', f', ω)` en `[-φ_ω K', ∞)`, incluyendo el cruce `f' = 0`. -/
theorem lemma1_strictMono_f (m : Model2D) (w : Regime) (h : Lemma1Hyps m w)
    {K' : ℝ} (hK' : 0 < K') :
    StrictMonoOn (fun f' => m.portfolio K' f' w) (Set.Ici (-m.φ w * K')) := by
  intro f1 hf1 f2 hf2 hf12
  dsimp only
  have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
  have hψ_nn : 0 ≤ m.ψ w := m.hψ w
  by_cases hf1_nn : 0 ≤ f1
  · have hf2_nn : 0 ≤ f2 := hf1_nn.trans hf12.le
    rw [portfolio_nonneg_f hf1_nn, portfolio_nonneg_f hf2_nn]
    linarith [mul_lt_mul_of_pos_left hf12 m.q_s_pos]
  · have hf1_neg : f1 < 0 := lt_of_not_ge hf1_nn
    by_cases hf2_nn : 0 ≤ f2
    · rw [portfolio_neg_f hf1_neg, portfolio_nonneg_f hf2_nn]
      have hg1_pos : 0 < m.R0 w + m.ψ w * ((-f1) / K') ^ 2 := by positivity
      have hterm_neg : f1 / (m.R0 w + m.ψ w * ((-f1) / K') ^ 2) < 0 :=
        div_neg_of_neg_of_pos hf1_neg hg1_pos
      have hterm_nn : 0 ≤ m.q_s * f2 := mul_nonneg m.q_s_pos.le hf2_nn
      linarith
    · have hf2_neg : f2 < 0 := lt_of_not_ge hf2_nn
      rw [portfolio_neg_f hf1_neg, portfolio_neg_f hf2_neg]
      have hg1_pos : 0 < m.R0 w + m.ψ w * ((-f1) / K') ^ 2 := by positivity
      have hg2_pos : 0 < m.R0 w + m.ψ w * ((-f2) / K') ^ 2 := by positivity
      rw [add_lt_add_iff_left, div_lt_div_iff₀ hg1_pos hg2_pos, ← sub_pos]
      have hnum :
          f2 * (m.R0 w + m.ψ w * ((-f1) / K') ^ 2) - f1 * (m.R0 w + m.ψ w * ((-f2) / K') ^ 2) =
            (f2 - f1) * (m.R0 w - m.ψ w * ((-f1) / K') * ((-f2) / K')) := by
        field_simp [ne_of_gt hK']
        ring
      rw [hnum]
      have h_d1 : (-f1) / K' ≤ m.φ w := by rw [div_le_iff₀ hK']; linarith [hf1.out]
      have h_d2_nn : 0 ≤ (-f2) / K' := div_nonneg (by linarith) hK'.le
      have h_d2_le : (-f2) / K' ≤ m.φ w := by
        have : -f2 ≤ -f1 := by linarith
        exact (div_le_div_of_nonneg_right this hK'.le).trans h_d1
      have hprod : m.ψ w * ((-f1) / K') * ((-f2) / K') ≤ m.ψ w * (m.φ w) ^ 2 := by
        have : ((-f1) / K') * ((-f2) / K') ≤ m.φ w * m.φ w :=
          mul_le_mul h_d1 h_d2_le h_d2_nn (m.hφ w)
        nlinarith [sq (m.φ w)]
      have h_laff : 0 < m.R0 w - m.ψ w * ((-f1) / K') * ((-f2) / K') := by linarith [h.laffer]
      exact mul_pos (sub_pos.mpr hf12) h_laff

/-- Derivada respecto de `K'` en la región de deuda: `∂_{K'} a = 1 - h(-f'/K') > 0`. -/
theorem lemma1_deriv_K_pos (m : Model2D) (w : Regime) (h : Lemma1Hyps m w)
    {K' f' : ℝ} (hK' : 0 < K') (hf_lo : -m.φ w * K' ≤ f') (hf_neg : f' < 0) :
    let x := (-f') / K'
    HasDerivAt (fun K => m.portfolio K f' w) (1 - h_func (m.R0 w) (m.ψ w) x) K' ∧
      0 < 1 - h_func (m.R0 w) (m.ψ w) x := by
  have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
  have hx_nn : 0 ≤ (-f') / K' := div_nonneg (by linarith) hK'.le
  have hx_le : (-f') / K' ≤ m.φ w := by rw [div_le_iff₀ hK']; linarith
  have hh_le : h_func (m.R0 w) (m.ψ w) ((-f') / K') ≤ h_func (m.R0 w) (m.ψ w) (m.φ w) :=
    h_func_mono hR0_pos (m.hψ w) hx_nn hx_le h.laffer
  refine ⟨?_, by linarith [h.h_lt_one]⟩
  have heq : (fun K => m.portfolio K f' w) =
      (fun K => K + f' / (m.R0 w + m.ψ w * ((-f') / K) ^ 2)) := by
    ext K; exact portfolio_neg_f hf_neg
  rw [heq]
  have hK_ne : K' ≠ 0 := ne_of_gt hK'
  have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
  have hg_pos : 0 < m.R0 w + m.ψ w * ((-f') / K') ^ 2 := by positivity [m.hψ w]
  have hg_ne : m.R0 w + m.ψ w * ((-f') / K') ^ 2 ≠ 0 := ne_of_gt hg_pos
  have hd_inv : HasDerivAt (fun K => (-f') / K) ((-f') * (-1 / K' ^ 2)) K' := by
    have h1 : HasDerivAt (fun K => K⁻¹) (-(K' ^ 2)⁻¹) K' := hasDerivAt_inv hK_ne
    have h2 := h1.const_mul (-f')
    have heq : (fun K => (-f') / K) = (fun K => (-f') * K⁻¹) := by ext K; simp [div_eq_mul_inv]
    rw [heq]
    convert h2 using 1
    ring
  have hd_x2 : HasDerivAt (fun K => ((-f') / K) ^ 2) (2 * ((-f') / K') * ((-f') * (-1 / K' ^ 2))) K' := by
    have hmul := hd_inv.mul hd_inv
    have heq : (fun K => ((-f') / K) ^ 2) = (fun K => ((-f') / K) * ((-f') / K)) := by
      ext K; ring
    rw [heq]
    convert hmul using 1
    ring
  have hd_g : HasDerivAt (fun K => m.R0 w + m.ψ w * ((-f') / K) ^ 2)
      (m.ψ w * (2 * ((-f') / K') * ((-f') * (-1 / K' ^ 2)))) K' :=
    (hd_x2.const_mul (m.ψ w)).const_add (m.R0 w)
  have hd_div : HasDerivAt (fun K => f' / (m.R0 w + m.ψ w * ((-f') / K) ^ 2))
      ((-f' * (m.ψ w * (2 * ((-f') / K') * ((-f') * (-1 / K' ^ 2))))) /
        (m.R0 w + m.ψ w * ((-f') / K') ^ 2) ^ 2) K' := by
    have h1 := hd_g.inv hg_ne
    have h2 := h1.const_mul f'
    have heq : (fun K => f' / (m.R0 w + m.ψ w * ((-f') / K) ^ 2)) =
        (fun K => f' * (m.R0 w + m.ψ w * ((-f') / K) ^ 2)⁻¹) := by
      ext K; simp [div_eq_mul_inv]
    rw [heq]
    convert h2 using 1
    ring
  have hd_all : HasDerivAt (fun K => K + f' / (m.R0 w + m.ψ w * ((-f') / K) ^ 2)) _ K' :=
    (hasDerivAt_id K').add hd_div
  convert hd_all using 1
  unfold h_func
  field_simp [hK_ne, hg_ne]
  ring

/-- Monotonicidad estricta de `K' ↦ a(K', f', ω)` sobre el dominio colateral factible. -/
theorem lemma1_strictMono_K (m : Model2D) (w : Regime) (h : Lemma1Hyps m w) (f' : ℝ) :
    StrictMonoOn (fun K' => m.portfolio K' f' w) {K' | 0 < K' ∧ -m.φ w * K' ≤ f'} := by
  intro K1 hK1 K2 hK2 hK12
  dsimp only
  by_cases hf_nn : 0 ≤ f'
  · rw [portfolio_nonneg_f hf_nn, portfolio_nonneg_f hf_nn]
    linarith
  · have hf_neg : f' < 0 := lt_of_not_ge hf_nn
    have hD_pos : 0 < -f' := neg_pos.mpr hf_neg
    have hφ_pos : 0 < m.φ w := by
      have : -m.φ w * K1 < 0 := lt_of_le_of_lt hK1.2 hf_neg
      by_contra hle
      have h0 : m.φ w = 0 := le_antisymm (not_lt.mp hle) (m.hφ w)
      simp [h0] at this
    have hR0_pos : 0 < m.R0 w := by linarith [m.hrs_pos, m.hR0 w]
    have hψ_nn : 0 ≤ m.ψ w := m.hψ w
    set x1 := (-f') / K1
    set x2 := (-f') / K2
    have hx1_nn : 0 ≤ x1 := div_nonneg hD_pos.le hK1.1.le
    have hx2_pos : 0 < x2 := div_pos hD_pos hK2.1
    have hx2_lt_x1 : x2 < x1 := div_lt_div_of_pos_left hD_pos hK1.1 hK12
    have hx1_le_φ : x1 ≤ m.φ w := by
      dsimp [x1]; rw [div_le_iff₀ hK1.1]; linarith [hK1.2]
    have hg1_pos : 0 < m.R0 w + m.ψ w * x1 ^ 2 := by positivity
    have hg2_pos : 0 < m.R0 w + m.ψ w * x2 ^ 2 := by positivity
    rw [portfolio_neg_f hf_neg, portfolio_neg_f hf_neg]
    -- Basta probar (-f')/g1 - (-f')/g2 < K2 - K1
    rw [← sub_pos]
    have h_alg :
        (K2 + f' / (m.R0 w + m.ψ w * x2 ^ 2)) - (K1 + f' / (m.R0 w + m.ψ w * x1 ^ 2)) =
          (K2 - K1) * (1 - m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2) /
            ((m.R0 w + m.ψ w * x1 ^ 2) * (m.R0 w + m.ψ w * x2 ^ 2))) := by
      have hf1 : f' = -K1 * x1 := by dsimp [x1]; field_simp [ne_of_gt hK1.1]
      have hf2 : f' = -K2 * x2 := by dsimp [x2]; field_simp [ne_of_gt hK2.1]
      have hg1_ne : m.R0 w + m.ψ w * x1 ^ 2 ≠ 0 := ne_of_gt hg1_pos
      have hg2_ne : m.R0 w + m.ψ w * x2 ^ 2 ≠ 0 := ne_of_gt hg2_pos
      have h_diff_f : f' / (m.R0 w + m.ψ w * x2 ^ 2) - f' / (m.R0 w + m.ψ w * x1 ^ 2) =
          (K2 - K1) * (-m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2)) /
            ((m.R0 w + m.ψ w * x1 ^ 2) * (m.R0 w + m.ψ w * x2 ^ 2)) := by
        rw [div_sub_div _ _ hg2_ne hg1_ne]
        congr 1
        · have h1 : x1 ^ 2 * f' = x1 ^ 2 * (-K2 * x2) := by rw [hf2]
          have h2 : x2 ^ 2 * f' = x2 ^ 2 * (-K1 * x1) := by rw [hf1]
          have h_eq : K1 * x1 = K2 * x2 := by linarith [hf1, hf2]
          calc f' * (m.R0 w + m.ψ w * x1 ^ 2) - (m.R0 w + m.ψ w * x2 ^ 2) * f'
              = m.ψ w * (x1 ^ 2 * f' - x2 ^ 2 * f') := by ring
            _ = m.ψ w * (x1 ^ 2 * (-K2 * x2) - x2 ^ 2 * (-K1 * x1)) := by rw [h1, h2]
            _ = (K2 - K1) * (-m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2)) := by
                linear_combination -m.ψ w * x1 * x2 * h_eq
        · ring
      rw [show (K2 + f' / (m.R0 w + m.ψ w * x2 ^ 2)) - (K1 + f' / (m.R0 w + m.ψ w * x1 ^ 2)) =
          (K2 - K1) + (f' / (m.R0 w + m.ψ w * x2 ^ 2) - f' / (m.R0 w + m.ψ w * x1 ^ 2)) by ring]
      rw [h_diff_f]
      ring
    rw [h_alg]
    have h_key : m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2) /
        ((m.R0 w + m.ψ w * x1 ^ 2) * (m.R0 w + m.ψ w * x2 ^ 2)) ≤
        h_func (m.R0 w) (m.ψ w) x1 := by
      unfold h_func
      rw [div_le_div_iff₀ (mul_pos hg1_pos hg2_pos) (pow_pos hg1_pos 2), ← sub_nonneg]
      have hfac :
          2 * m.ψ w * x1 ^ 3 * ((m.R0 w + m.ψ w * x1 ^ 2) * (m.R0 w + m.ψ w * x2 ^ 2)) -
            m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2) * (m.R0 w + m.ψ w * x1 ^ 2) ^ 2 =
            m.ψ w * (m.R0 w + m.ψ w * x1 ^ 2) * x1 * (x1 - x2) *
              (m.R0 w * (2 * x1 + x2) - m.ψ w * x1 ^ 2 * x2) := by ring
      rw [hfac]
      have hx1_laff : m.ψ w * x1 ^ 2 < m.R0 w := by
        have : m.ψ w * x1 ^ 2 ≤ m.ψ w * (m.φ w) ^ 2 :=
          mul_le_mul_of_nonneg_left (pow_le_pow_left₀ hx1_nn hx1_le_φ 2) hψ_nn
        linarith [h.laffer]
      have h_inner : 0 ≤ m.R0 w * (2 * x1 + x2) - m.ψ w * x1 ^ 2 * x2 := by nlinarith
      have h_sub_nn : 0 ≤ x1 - x2 := sub_nonneg.mpr hx2_lt_x1.le
      positivity
    have hh1 : h_func (m.R0 w) (m.ψ w) x1 ≤ h_func (m.R0 w) (m.ψ w) (m.φ w) :=
      h_func_mono hR0_pos hψ_nn hx1_nn hx1_le_φ h.laffer
    have h_lt1 : 0 < 1 - m.ψ w * (x1 ^ 2 * x2 + x1 * x2 ^ 2) /
        ((m.R0 w + m.ψ w * x1 ^ 2) * (m.R0 w + m.ψ w * x2 ^ 2)) := by
      linarith [h.h_lt_one]
    exact mul_pos (sub_pos.mpr hK12) h_lt1

/-- Positividad estricta de la cartera `a(K', f', ω) > 0` en todo estado factible. -/
theorem lemma1_portfolio_pos (m : Model2D) (w : Regime) (h : Lemma1Hyps m w)
    {K' f' : ℝ} (hK' : 0 < K') (hf' : -m.φ w * K' ≤ f') :
    0 < m.portfolio K' f' w := by
  have h1 := (lemma1_edge_pos m w h).1 K' hK'
  have h2 := (lemma1_strictMono_f m w h hK').monotoneOn (by simp) hf' hf'
  exact lt_of_lt_of_le h1 h2

end CegisBellman2D
