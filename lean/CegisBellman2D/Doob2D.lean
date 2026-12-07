import CegisBellman2D.Basic
import Mathlib.Algebra.BigOperators.Fin

/-!
# Doob2D: Teorema 2 — Converso estocástico de Doob en 2D

Formaliza la Sección 4.4 (ec. 15) en ambas modalidades:
1. Modalidad `prosperity_only` (casos deterministas):
   - `theorem2_det_stationary_escape`: escape en `≤ T` períodos bajo `β^T d_stay < m_inf`
   - `theorem2_det_nonstationary_chain`: escape en `≤ T_ns` períodos bajo cadena restringida a `M`
2. Modalidad `global_unconditional` (Caso 3 Markoviano):
   - Árboles finitos de historias Markovianas `pathProb` (`pathProb_nonneg`, `pathProb_sum_one`)
   - `doob_optional_stopping_2d`: cota de parada opcional en `τ_{M^c} ∧ T0`
   - `doob_escape_prob_lb`: cota uniforme `p_{T0} ≥ ε_0(T_0) > 0`
   - `doob_geometric_expected_time_ub`: dominación geométrica `∑_{t < N*T0} P(τ > t) ≤ T_0 / ε_0`.
-/

namespace CegisBellman2D

noncomputable section

open scoped BigOperators

/-! ### Modalidad 1: `prosperity_only` (casos deterministas) -/

/-- Lema inductivo para barrera estacionaria: mientras una trayectoria óptima permanezca
    en `M` durante `t` pasos, `V(x_0) - B(x_0) ≤ β^t * d_stay`. -/
lemma det_stay_gap_le (m : Model2D) (M : Regime → ℝ → ℝ → Prop)
    (V B : Regime → ℝ → ℝ → ℝ) (d_stay : ℝ)
    (hB_stay : m.IsStaySuperSol M B)
    (hV_le_stay : ∀ w K f, M w K f → V w K f - B w K f ≤ d_stay)
    (nextK nextf nextL : ℕ → Regime → ℝ → ℝ → ℝ)
    (hOpt : ∀ t w K f, M w K f →
      M w (nextK t w K f) (nextf t w K f) ∧
      m.FeasibleAct K f (nextK t w K f) (nextf t w K f) (nextL t w K f) w ∧
      V w K f ≤ m.utility (m.resources K f (nextL t w K f) w -
          m.portfolio (nextK t w K f) (nextf t w K f) w) (nextL t w K f) +
        m.β * markovAvg m.P (fun w' => V w' (nextK t w K f) (nextf t w K f)) w)
    (hM_all : ∀ t w K f w', M w K f → M w' (nextK t w K f) (nextf t w K f)) :
    ∀ t : ℕ, ∀ w K f, M w K f → V w K f - B w K f ≤ m.β ^ t * d_stay := by
  intro t
  induction t with
  | zero =>
    intro w K f hM
    simpa using hV_le_stay w K f hM
  | succ k ih =>
    intro w K f hM
    rcases hOpt k w K f hM with ⟨_, hAct, hV_bell⟩
    have hB_bell := hB_stay w K f (nextK k w K f) (nextf k w K f) (nextL k w K f)
      hM (hM_all k w K f w hM) hAct
    have h_avg_eq : markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f)) w -
        markovAvg m.P (fun w' => B w' (nextK k w K f) (nextf k w K f)) w =
        markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f) -
          B w' (nextK k w K f) (nextf k w K f)) w := by
      unfold markovAvg; ring
    have h_avg_le : markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f) -
        B w' (nextK k w K f) (nextf k w K f)) w ≤ m.β ^ k * d_stay := by
      have h1 : markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f) -
          B w' (nextK k w K f) (nextf k w K f)) w ≤
          markovAvg m.P (fun _ => m.β ^ k * d_stay) w :=
        markovAvg_mono m.hP_nonneg (fun w' => ih w' _ _ (hM_all k w K f w' hM)) w
      rwa [markovAvg_const m.P m.hP_sum] at h1
    have hmul := mul_le_mul_of_nonneg_left h_avg_le m.hβ_pos.le
    have h_sub : V w K f - B w K f ≤
        m.β * (markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f)) w -
          markovAvg m.P (fun w' => B w' (nextK k w K f) (nextf k w K f)) w) := by linarith
    calc V w K f - B w K f
        ≤ m.β * markovAvg m.P (fun w' => V w' (nextK k w K f) (nextf k w K f) -
            B w' (nextK k w K f) (nextf k w K f)) w := by rwa [← h_avg_eq]
      _ ≤ m.β * (m.β ^ k * d_stay) := hmul
      _ = m.β ^ (k + 1) * d_stay := by ring

/-- Teorema 2 (Modalidad 1 — barrera estacionaria): imposibilidad de permanecer `T` pasos en `M`
    cuando `β^T d_stay < m_inf`. -/
theorem theorem2_det_stationary_escape (m : Model2D) (M : Regime → ℝ → ℝ → Prop)
    (W V Ψ B : Regime → ℝ → ℝ → ℝ) (m_inf d_stay : ℝ) (T : ℕ)
    (hWV : ∀ w K f, M w K f → W w K f ≤ V w K f)
    (hVΨ : ∀ w K f, M w K f → V w K f ≤ Ψ w K f)
    (hm_inf : ∀ w K f, M w K f → m_inf ≤ W w K f - B w K f)
    (hd_stay : ∀ w K f, M w K f → Ψ w K f - B w K f ≤ d_stay)
    (hB_stay : m.IsStaySuperSol M B)
    (h_horizon : m.β ^ T * d_stay < m_inf)
    (nextK nextf nextL : ℕ → Regime → ℝ → ℝ → ℝ)
    (hM_all : ∀ t w K f w', M w K f → M w' (nextK t w K f) (nextf t w K f))
    (hOpt : ∀ t w K f, M w K f →
      M w (nextK t w K f) (nextf t w K f) ∧
      m.FeasibleAct K f (nextK t w K f) (nextf t w K f) (nextL t w K f) w ∧
      V w K f ≤ m.utility (m.resources K f (nextL t w K f) w -
          m.portfolio (nextK t w K f) (nextf t w K f) w) (nextL t w K f) +
        m.β * markovAvg m.P (fun w' => V w' (nextK t w K f) (nextf t w K f)) w) :
    ∀ w K f, M w K f → False := by
  intro w K f hM
  have h1 := hm_inf w K f hM
  have h2 : V w K f - B w K f ≤ m.β ^ T * d_stay :=
    det_stay_gap_le m M V B d_stay hB_stay
      (fun w' K' f' hm => (sub_le_sub_right (hVΨ w' K' f' hm) _).trans (hd_stay w' K' f' hm))
      nextK nextf nextL hOpt hM_all T w K f hM
  linarith [hWV w K f hM]

/-- Teorema 2 (Modalidad 1 — cadena no estacionaria): bajo el operador restringido a `M`,
    `T_rep^M V_{k-1} ≤ V_k` con `V_0 = Ψ` y `V_{T_ns} < W` en `M`, toda trayectoria escapa en `≤ T_ns`. -/
theorem theorem2_det_nonstationary_chain (m : Model2D) (M : Regime → ℝ → ℝ → Prop)
    (W V Ψ : Regime → ℝ → ℝ → ℝ) (T_ns : ℕ)
    (V_chain : Fin (T_ns + 1) → Regime → ℝ → ℝ → ℝ)
    (hV0 : ∀ w K f, M w K f → Ψ w K f ≤ V_chain ⟨0, Nat.succ_pos T_ns⟩ w K f)
    (hWV : ∀ w K f, M w K f → W w K f ≤ V w K f)
    (hVΨ : ∀ w K f, M w K f → V w K f ≤ Ψ w K f)
    (h_chain : ∀ k : Fin T_ns, ∀ w K f K' f' L,
      M w K f → M w K' f' → m.FeasibleAct K f K' f' L w →
      m.utility (m.resources K f L w - m.portfolio K' f' w) L +
        m.β * markovAvg m.P (fun w' => V_chain k.castSucc w' K' f') w ≤
        V_chain k.succ w K f)
    (h_close : ∀ w K f, M w K f → V_chain ⟨T_ns, Nat.lt_succ_self T_ns⟩ w K f < W w K f)
    (nextK nextf nextL : ℕ → Regime → ℝ → ℝ → ℝ)
    (hM_all : ∀ t w K f w', M w K f → M w' (nextK t w K f) (nextf t w K f))
    (hOpt : ∀ t w K f, M w K f →
      M w (nextK t w K f) (nextf t w K f) ∧
      m.FeasibleAct K f (nextK t w K f) (nextf t w K f) (nextL t w K f) w ∧
      V w K f ≤ m.utility (m.resources K f (nextL t w K f) w -
          m.portfolio (nextK t w K f) (nextf t w K f) w) (nextL t w K f) +
        m.β * markovAvg m.P (fun w' => V w' (nextK t w K f) (nextf t w K f)) w) :
    ∀ w K f, M w K f → False := by
  have h_ind : ∀ k : ℕ, ∀ hk : k ≤ T_ns, ∀ w K f, M w K f →
      V w K f ≤ V_chain ⟨k, Nat.lt_succ_of_le hk⟩ w K f := by
    intro k
    induction k with
    | zero =>
      intro _ w K f hM
      exact (hVΨ w K f hM).trans (hV0 w K f hM)
    | succ j ih =>
      intro hj w K f hM
      rcases hOpt j w K f hM with ⟨hM', hAct, hV_bell⟩
      have h_prev := fun w' => ih (Nat.le_of_succ_le hj) w' _ _ (hM_all j w K f w' hM)
      have h_avg := markovAvg_mono m.hP_nonneg h_prev w
      have h_ch := h_chain ⟨j, hj⟩ w K f (nextK j w K f) (nextf j w K f) (nextL j w K f)
        hM hM' hAct
      have h_mul := mul_le_mul_of_nonneg_left h_avg m.hβ_pos.le
      change m.utility (m.resources K f (nextL j w K f) w -
          m.portfolio (nextK j w K f) (nextf j w K f) w) (nextL j w K f) +
          m.β * markovAvg m.P (fun w' => V_chain ⟨j, Nat.lt_succ_of_le (Nat.le_of_succ_le hj)⟩ w'
            (nextK j w K f) (nextf j w K f)) w ≤
          V_chain ⟨j + 1, Nat.lt_succ_of_le hj⟩ w K f at h_ch
      linarith
  intro w K f hM
  have h_le := h_ind T_ns (le_refl T_ns) w K f hM
  have h_lt := h_close w K f hM
  linarith [hWV w K f hM]

/-! ### Modalidad 2: `global_unconditional` (Caso 3 Markoviano) -/

/-- Probabilidad exacta de una historia finita `hist : Fin n → Regime` partiendo de `w0`. -/
def pathProb (P : Regime → Regime → ℝ) : ∀ (n : ℕ), Regime → (Fin n → Regime) → ℝ
  | 0, _, _ => 1
  | n + 1, w0, hist =>
    P w0 (hist 0) * pathProb P n (hist 0) (fun i => hist i.succ)

lemma pathProb_nonneg {P : Regime → Regime → ℝ} (hP : ∀ w w', 0 ≤ P w w') :
    ∀ n w0 hist, 0 ≤ pathProb P n w0 hist
  | 0, _, _ => zero_le_one
  | n + 1, w0, hist =>
    mul_nonneg (hP w0 (hist 0)) (pathProb_nonneg hP n (hist 0) (fun i => hist i.succ))

instance : Fintype Regime where
  elems := {.G, .B}
  complete x := by cases x <;> simp

lemma sum_regime (f : Regime → ℝ) : (∑ w : Regime, f w) = f .G + f .B := by
  have h : (Finset.univ : Finset Regime) = {.G, .B} := by decide
  rw [h, Finset.sum_pair (by decide)]

lemma pathProb_sum_one {P : Regime → Regime → ℝ} (hP_sum : ∀ w, P w .G + P w .B = 1) :
    ∀ n w0, (∑ hist : Fin n → Regime, pathProb P n w0 hist) = 1
  | 0, _ => by simp [pathProb]
  | n + 1, w0 => by
    rw [← (Fin.consEquiv (fun _ => Regime)).sum_comp (fun hist => pathProb P (n + 1) w0 hist)]
    simp only [Fin.consEquiv_apply, pathProb, Fin.cons_zero, Fin.cons_succ]
    rw [Fintype.sum_prod_type]
    simp_rw [← Finset.mul_sum, pathProb_sum_one hP_sum n, mul_one]
    rw [sum_regime, hP_sum w0]

open Classical

/-- Estado de la trayectoria inducida por `(πK, πf)` tras `n` choques `hist : Fin n → Regime`. -/
def trajState (πK πf : Regime → ℝ → ℝ → ℝ) (w0 : Regime) (K0 f0 : ℝ) :
    ∀ (n : ℕ), (Fin n → Regime) → Regime × ℝ × ℝ
  | 0, _ => (w0, K0, f0)
  | n + 1, hist =>
    let st := trajState πK πf w0 K0 f0 n (fun i => hist i.castSucc)
    (hist ⟨n, Nat.lt_succ_self n⟩, πK st.1 st.2.1 st.2.2, πf st.1 st.2.1 st.2.2)

/-- Predicado de permanencia en `M` durante todos los instantes `0..n`. -/
def allInM (M : Regime → ℝ → ℝ → Prop) (πK πf : Regime → ℝ → ℝ → ℝ)
    (w0 : Regime) (K0 f0 : ℝ) : ∀ (n : ℕ), (Fin n → Regime) → Prop
  | 0, _ => M w0 K0 f0
  | n + 1, hist =>
    allInM M πK πf w0 K0 f0 n (fun i => hist i.castSucc) ∧
      let st := trajState πK πf w0 K0 f0 (n + 1) hist
      M st.1 st.2.1 st.2.2

/-- Último régimen visitado tras `n` choques `hist : Fin n → Regime`. -/
def lastRegime (w0 : Regime) : ∀ (n : ℕ), (Fin n → Regime) → Regime
  | 0, _ => w0
  | n + 1, hist => hist ⟨n, Nat.lt_succ_self n⟩

lemma trajState_fst (πK πf : Regime → ℝ → ℝ → ℝ) (w0 : Regime) (K0 f0 : ℝ) :
    ∀ (n : ℕ) (hist : Fin n → Regime),
      (trajState πK πf w0 K0 f0 n hist).1 = lastRegime w0 n hist
  | 0, _ => rfl
  | _ + 1, _ => rfl

lemma lastRegime_succ (w0 : Regime) (n : ℕ) (hist : Fin (n + 1) → Regime) :
    lastRegime w0 (n + 1) hist = lastRegime (hist 0) n (fun i => hist i.succ) := by
  cases n <;> rfl

/-- Probabilidad acumulada al paso `n` escrita por extensión al final `Fin.snoc`. -/
lemma pathProb_snoc (P : Regime → Regime → ℝ) :
    ∀ (n : ℕ) (w0 : Regime) (hist : Fin n → Regime) (w_last : Regime),
      pathProb P (n + 1) w0 (Fin.snoc hist w_last) =
        pathProb P n w0 hist * P (lastRegime w0 n hist) w_last := by
  intro n
  induction n with
  | zero =>
    intro w0 hist w_last
    simp [pathProb, lastRegime, Fin.snoc]
  | succ k ih =>
    intro w0 hist w_last
    have h0 : Fin.snoc (α := fun _ => Regime) hist w_last 0 = hist 0 := by
      dsimp [Fin.snoc]
    have hsucc : (fun i : Fin (k + 1) => Fin.snoc (α := fun _ => Regime) hist w_last i.succ) =
        Fin.snoc (α := fun _ => Regime) (fun i : Fin k => hist i.succ) w_last := by
      ext i
      dsimp [Fin.snoc]
      split_ifs with h1 h2
      · congr 1
      · omega
      · omega
      · rfl
    change P w0 (Fin.snoc (α := fun _ => Regime) hist w_last 0) *
        pathProb P (k + 1) (Fin.snoc (α := fun _ => Regime) hist w_last 0)
          (fun i => Fin.snoc (α := fun _ => Regime) hist w_last i.succ) =
      (P w0 (hist 0) * pathProb P k (hist 0) (fun i => hist i.succ)) *
        P (lastRegime w0 (k + 1) hist) w_last
    rw [h0, hsucc, ih (hist 0), ← lastRegime_succ]
    ring

/-- Teorema 2 (Modalidad 2 — Parada Opcional de Doob en 2D):
    `W(x_0) ≤ V(x_0) ≤ B(x_0) + p_{T0} β d_exit + (1 - p_{T0}) β^{T0} d_stay`. -/
theorem doob_optional_stopping_2d (m : Model2D) (M : Regime → ℝ → ℝ → Prop)
    (W V Ψ B : Regime → ℝ → ℝ → ℝ) (d_stay d_exit : ℝ) (T0 : ℕ) (hT0 : 0 < T0)
    (hd_exit_nn : 0 ≤ d_exit)
    (πK πf πL : Regime → ℝ → ℝ → ℝ)
    (hWV : ∀ w K f, M w K f → W w K f ≤ V w K f)
    (hV_stay : ∀ w K f, M w K f → V w K f ≤ Ψ w K f ∧ Ψ w K f - B w K f ≤ d_stay)
    (hV_exit : ∀ w K f, ¬ M w K f → V w K f ≤ Ψ w K f ∧ Ψ w K f - B w K f ≤ d_exit)
    (hB_super : m.IsRepSuperSol M B)
    (hV_opt : ∀ w K f, M w K f →
      m.FeasibleAct K f (πK w K f) (πf w K f) (πL w K f) w ∧
      V w K f ≤ m.utility (m.resources K f (πL w K f) w -
          m.portfolio (πK w K f) (πf w K f) w) (πL w K f) +
        m.β * markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w)
    (w0 : Regime) (K0 f0 : ℝ) (hM0 : M w0 K0 f0) :
    let p_T0 := ∑ hist : Fin T0 → Regime,
      if allInM M πK πf w0 K0 f0 T0 hist then 0 else pathProb m.P T0 w0 hist
    W w0 K0 f0 ≤ V w0 K0 f0 ∧
    V w0 K0 f0 ≤ B w0 K0 f0 + p_T0 * (m.β * d_exit) + (1 - p_T0) * (m.β ^ T0 * d_stay) := by
  intro p_T0
  have h_gap_step : ∀ w K f, M w K f →
      V w K f - B w K f ≤
        m.β * markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f) - B w' (πK w K f) (πf w K f)) w := by
    intro w K f hm
    rcases hV_opt w K f hm with ⟨hAct, hV_bell⟩
    have hB_bell := hB_super w K f (πK w K f) (πf w K f) (πL w K f) hm hAct
    have hm_eq : markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w -
        markovAvg m.P (fun w' => B w' (πK w K f) (πf w K f)) w =
        markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f) - B w' (πK w K f) (πf w K f)) w := by
      unfold markovAvg; ring
    have h_mul_eq : m.β * markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f) - B w' (πK w K f) (πf w K f)) w =
        m.β * markovAvg m.P (fun w' => V w' (πK w K f) (πf w K f)) w -
          m.β * markovAvg m.P (fun w' => B w' (πK w K f) (πf w K f)) w := by
      rw [← hm_eq]; ring
    linarith
  have h_ind : ∀ k : ℕ, 0 < k →
      V w0 K0 f0 - B w0 K0 f0 ≤
        ∑ hist : Fin k → Regime, pathProb m.P k w0 hist *
          (if allInM M πK πf w0 K0 f0 k hist then
            let st := trajState πK πf w0 K0 f0 k hist
            m.β ^ k * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
          else m.β * d_exit) := by
    intro k hk
    induction k with
    | zero => exact absurd hk (Nat.lt_irrefl 0)
    | succ n ih =>
      by_cases hn0 : n = 0
      · subst hn0
        have h1 := h_gap_step w0 K0 f0 hM0
        have h_sum1 : (∑ hist : Fin 1 → Regime, pathProb m.P 1 w0 hist *
            (if allInM M πK πf w0 K0 f0 1 hist then
              let st := trajState πK πf w0 K0 f0 1 hist
              m.β ^ 1 * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
            else m.β * d_exit)) =
            ∑ w' : Regime, m.P w0 w' *
              (if M w' (πK w0 K0 f0) (πf w0 K0 f0) then
                m.β * (V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0))
              else m.β * d_exit) := by
          rw [← (Fin.consEquiv (fun _ => Regime)).sum_comp
            (fun hist => pathProb m.P 1 w0 hist *
              (if allInM M πK πf w0 K0 f0 1 hist then
                let st := trajState πK πf w0 K0 f0 1 hist
                m.β ^ 1 * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
              else m.β * d_exit))]
          rw [Fintype.sum_prod_type]
          simp [pathProb, allInM, trajState, hM0]
        rw [h_sum1]
        have h_term : ∀ w' : Regime,
            m.β * (m.P w0 w' * (V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0))) ≤
              m.P w0 w' * (if M w' (πK w0 K0 f0) (πf w0 K0 f0) then
                m.β * (V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0))
              else m.β * d_exit) := by
          intro w'
          split_ifs with hm'
          · ring_nf; exact le_rfl
          · have hve := hV_exit w' (πK w0 K0 f0) (πf w0 K0 f0) hm'
            have hle : V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0) ≤ d_exit := by
              linarith [hve.1, hve.2]
            have hm_nn : 0 ≤ m.β * m.P w0 w' := mul_nonneg m.hβ_pos.le (m.hP_nonneg w0 w')
            nlinarith
        have h_sum_le :
            (∑ w' : Regime, m.β * (m.P w0 w' * (V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0)))) ≤
            (∑ w' : Regime, m.P w0 w' *
              (if M w' (πK w0 K0 f0) (πf w0 K0 f0) then
                m.β * (V w' (πK w0 K0 f0) (πf w0 K0 f0) - B w' (πK w0 K0 f0) (πf w0 K0 f0))
              else m.β * d_exit)) :=
          Finset.sum_le_sum (fun w' _ => h_term w')
        rw [← Finset.mul_sum, sum_regime] at h_sum_le
        unfold markovAvg at h1
        linarith
      · have hn_pos : 0 < n := Nat.pos_of_ne_zero hn0
        have ih_n := ih hn_pos
        rw [← (Fin.snocEquiv (fun _ : Fin (n + 1) => Regime)).sum_comp
          (fun hist => pathProb m.P (n + 1) w0 hist *
            (if allInM M πK πf w0 K0 f0 (n + 1) hist then
              let st := trajState πK πf w0 K0 f0 (n + 1) hist
              m.β ^ (n + 1) * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
            else m.β * d_exit))]
        rw [Fintype.sum_prod_type, Finset.sum_comm]
        have h_congr :
            (∑ hist : Fin n → Regime, ∑ w_last : Regime,
              pathProb m.P (n + 1) w0 ((Fin.snocEquiv (fun _ : Fin (n + 1) => Regime)) (w_last, hist)) *
                (if allInM M πK πf w0 K0 f0 (n + 1) ((Fin.snocEquiv (fun _ : Fin (n + 1) => Regime)) (w_last, hist)) then
                  let st := trajState πK πf w0 K0 f0 (n + 1) ((Fin.snocEquiv (fun _ : Fin (n + 1) => Regime)) (w_last, hist))
                  m.β ^ (n + 1) * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
                else m.β * d_exit)) =
            (∑ hist : Fin n → Regime, ∑ w_last : Regime,
              pathProb m.P (n + 1) w0 (Fin.snoc hist w_last) *
                (if allInM M πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) then
                  let st := trajState πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last)
                  m.β ^ (n + 1) * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
                else m.β * d_exit)) := by
          refine Finset.sum_congr rfl (fun hist _ => Finset.sum_congr rfl (fun w_last _ => ?_))
          rfl
        rw [h_congr]
        refine ih_n.trans (Finset.sum_le_sum (fun hist _ => ?_))
        have hp_nn : 0 ≤ pathProb m.P n w0 hist := pathProb_nonneg m.hP_nonneg n w0 hist
        by_cases hall : allInM M πK πf w0 K0 f0 n hist
        · simp only [hall, ite_true]
          set st := trajState πK πf w0 K0 f0 n hist
          have hm_st : M st.1 st.2.1 st.2.2 := by
            cases n with
            | zero => exact absurd hn_pos (Nat.lt_irrefl 0)
            | succ k => exact hall.2
          have h_st_gap := h_gap_step st.1 st.2.1 st.2.2 hm_st
          have h_beta_n : 0 ≤ m.β ^ n := pow_nonneg m.hβ_pos.le n
          have h_step : m.β ^ n * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2) ≤
              ∑ w_last : Regime, m.P st.1 w_last *
                (if M w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) then
                  m.β ^ (n + 1) * (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                    B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))
                else m.β * d_exit) := by
            have h_each : ∀ w_last : Regime,
                m.β ^ (n + 1) * (m.P st.1 w_last *
                  (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                    B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))) ≤
                  m.P st.1 w_last *
                    (if M w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) then
                      m.β ^ (n + 1) * (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                        B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))
                    else m.β * d_exit) := by
              intro w_last
              split_ifs with hm'
              · ring_nf; exact le_rfl
              · have hve := hV_exit w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) hm'
                have hle : V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                    B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) ≤ d_exit := by
                  linarith [hve.1, hve.2]
                have hpow_le : m.β ^ (n + 1) ≤ m.β := by
                  have := pow_le_pow_of_le_one m.hβ_pos.le m.hβ_lt.le (Nat.succ_pos n)
                  simpa using this
                have h1 : m.β ^ (n + 1) *
                    (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2)) ≤ m.β * d_exit := by
                  calc m.β ^ (n + 1) *
                      (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                        B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))
                      ≤ m.β ^ (n + 1) * d_exit := mul_le_mul_of_nonneg_left hle (pow_nonneg m.hβ_pos.le _)
                    _ ≤ m.β * d_exit := mul_le_mul_of_nonneg_right hpow_le hd_exit_nn
                have h_res := mul_le_mul_of_nonneg_left h1 (m.hP_nonneg st.1 w_last)
                linarith
            have h_sum_each :
                (∑ w_last : Regime, m.β ^ (n + 1) *
                  (m.P st.1 w_last *
                    (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2)))) ≤
                (∑ w_last : Regime, m.P st.1 w_last *
                  (if M w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) then
                    m.β ^ (n + 1) * (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))
                  else m.β * d_exit)) :=
              Finset.sum_le_sum (fun w_last _ => h_each w_last)
            rw [← Finset.mul_sum, sum_regime] at h_sum_each
            unfold markovAvg at h_st_gap
            have hmul := mul_le_mul_of_nonneg_left h_st_gap h_beta_n
            calc m.β ^ n * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
                ≤ m.β ^ n * (m.β * (m.P st.1 .G * (V .G (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B .G (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2)) +
                    m.P st.1 .B * (V .B (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B .B (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2)))) := hmul
              _ = m.β ^ (n + 1) * (m.P st.1 .G * (V .G (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B .G (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2)) +
                    m.P st.1 .B * (V .B (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                      B .B (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))) := by ring
              _ ≤ _ := h_sum_each
          have h_eq_rhs : (∑ w_last : Regime, pathProb m.P (n + 1) w0 (Fin.snoc hist w_last) *
              (if allInM M πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) then
                let st' := trajState πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last)
                m.β ^ (n + 1) * (V st'.1 st'.2.1 st'.2.2 - B st'.1 st'.2.1 st'.2.2)
              else m.β * d_exit)) =
              pathProb m.P n w0 hist * ∑ w_last : Regime, m.P st.1 w_last *
                (if M w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) then
                  m.β ^ (n + 1) * (V w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) -
                    B w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2))
                else m.β * d_exit) := by
            rw [Finset.mul_sum]
            refine Finset.sum_congr rfl (fun w_last _ => ?_)
            rw [pathProb_snoc, ← trajState_fst πK πf w0 K0 f0 n hist]
            have h_snoc_init : (fun i : Fin n => Fin.snoc (α := fun _ => Regime) hist w_last i.castSucc) = hist := by
              ext i; dsimp [Fin.snoc]; simp [i.isLt]
            have h_snoc_last : Fin.snoc (α := fun _ => Regime) hist w_last ⟨n, Nat.lt_succ_self n⟩ = w_last := by
              dsimp [Fin.snoc]; simp
            have h_all_eq : allInM M πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) ↔
                M w_last (πK st.1 st.2.1 st.2.2) (πf st.1 st.2.1 st.2.2) := by
              simp [allInM, trajState, h_snoc_last, hall, st]
            have h_st_eq : trajState πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) =
                (w_last, πK st.1 st.2.1 st.2.2, πf st.1 st.2.1 st.2.2) := by
              simp [trajState, h_snoc_last, st]
            simp only [h_all_eq, h_st_eq]
            ring
          rw [h_eq_rhs]
          exact mul_le_mul_of_nonneg_left h_step hp_nn
        · simp only [hall, ite_false]
          have h_eq_rhs : (∑ w_last : Regime, pathProb m.P (n + 1) w0 (Fin.snoc hist w_last) *
              (if allInM M πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) then
                let st' := trajState πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last)
                m.β ^ (n + 1) * (V st'.1 st'.2.1 st'.2.2 - B st'.1 st'.2.1 st'.2.2)
              else m.β * d_exit)) =
              pathProb m.P n w0 hist * (m.β * d_exit) := by
            have h_not : ∀ w_last, ¬ allInM M πK πf w0 K0 f0 (n + 1) (Fin.snoc hist w_last) := by
              intro w_last h
              have h_snoc_init : (fun i : Fin n => Fin.snoc (α := fun _ => Regime) hist w_last i.castSucc) = hist := by
                ext i; dsimp [Fin.snoc]; simp [i.isLt]
              exact hall (by simpa [allInM, h_snoc_init] using h.1)
            simp_rw [h_not, ite_false, pathProb_snoc]
            rw [← Finset.sum_mul, ← Finset.mul_sum, sum_regime, m.hP_sum, mul_one]
          rw [h_eq_rhs]
  refine ⟨hWV w0 K0 f0 hM0, ?_⟩
  have hT := h_ind T0 hT0
  have h_bound : (∑ hist : Fin T0 → Regime, pathProb m.P T0 w0 hist *
      (if allInM M πK πf w0 K0 f0 T0 hist then
        let st := trajState πK πf w0 K0 f0 T0 hist
        m.β ^ T0 * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
      else m.β * d_exit)) ≤
      p_T0 * (m.β * d_exit) + (1 - p_T0) * (m.β ^ T0 * d_stay) := by
    have h_each : ∀ hist : Fin T0 → Regime,
        pathProb m.P T0 w0 hist *
          (if allInM M πK πf w0 K0 f0 T0 hist then
            let st := trajState πK πf w0 K0 f0 T0 hist
            m.β ^ T0 * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2)
          else m.β * d_exit) ≤
          (if allInM M πK πf w0 K0 f0 T0 hist then 0 else pathProb m.P T0 w0 hist * (m.β * d_exit)) +
          (if allInM M πK πf w0 K0 f0 T0 hist then pathProb m.P T0 w0 hist * (m.β ^ T0 * d_stay) else 0) := by
      intro hist
      have hp_nn := pathProb_nonneg m.hP_nonneg T0 w0 hist
      split_ifs with hall
      · set st := trajState πK πf w0 K0 f0 T0 hist
        have hm_st : M st.1 st.2.1 st.2.2 := by
          cases T0 with
          | zero => exact absurd hT0 (Nat.lt_irrefl 0)
          | succ k => exact hall.2
        have hvs := hV_stay st.1 st.2.1 st.2.2 hm_st
        have hle : V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2 ≤ d_stay := by linarith [hvs.1, hvs.2]
        have h1 : m.β ^ T0 * (V st.1 st.2.1 st.2.2 - B st.1 st.2.1 st.2.2) ≤ m.β ^ T0 * d_stay :=
          mul_le_mul_of_nonneg_left hle (pow_nonneg m.hβ_pos.le T0)
        nlinarith
      · simp
    have h_sum_each := Finset.sum_le_sum (s := Finset.univ) (fun hist _ => h_each hist)
    rw [Finset.sum_add_distrib] at h_sum_each
    have h_sum1 : (∑ hist : Fin T0 → Regime,
        if allInM M πK πf w0 K0 f0 T0 hist then 0 else pathProb m.P T0 w0 hist * (m.β * d_exit)) =
        p_T0 * (m.β * d_exit) := by
      dsimp [p_T0]; rw [Finset.sum_mul]
      refine Finset.sum_congr rfl (fun hist _ => ?_)
      split_ifs <;> simp
    have h_sum_all := pathProb_sum_one m.hP_sum T0 w0
    have h_sum2 : (∑ hist : Fin T0 → Regime,
        if allInM M πK πf w0 K0 f0 T0 hist then pathProb m.P T0 w0 hist * (m.β ^ T0 * d_stay) else 0) =
        (1 - p_T0) * (m.β ^ T0 * d_stay) := by
      have h_comp : (∑ hist : Fin T0 → Regime,
          if allInM M πK πf w0 K0 f0 T0 hist then pathProb m.P T0 w0 hist else 0) = 1 - p_T0 := by
        have h_add : (∑ hist : Fin T0 → Regime,
            ((if allInM M πK πf w0 K0 f0 T0 hist then pathProb m.P T0 w0 hist else 0) +
             (if allInM M πK πf w0 K0 f0 T0 hist then 0 else pathProb m.P T0 w0 hist))) = 1 := by
          rw [← h_sum_all]
          refine Finset.sum_congr rfl (fun hist _ => ?_)
          split_ifs <;> ring
        rw [Finset.sum_add_distrib] at h_add
        linarith
      rw [← h_comp, Finset.sum_mul]
      refine Finset.sum_congr rfl (fun hist _ => ?_)
      split_ifs <;> simp
    linarith [h_sum_each, h_sum1, h_sum2]
  linarith

/-- Cota de probabilidad de escape de Doob (ec. 15):
    `p_{T0} ≥ ε_0(T_0) = (m_inf - β^{T0} d_stay) / (β d_exit - β^{T0} d_stay) > 0`. -/
theorem doob_escape_prob_lb {β m_inf d_stay d_exit p_T0 : ℝ} {T0 : ℕ}
    (h_doob : m_inf ≤ p_T0 * (β * d_exit) + (1 - p_T0) * (β ^ T0 * d_stay))
    (h_num : 0 < m_inf - β ^ T0 * d_stay)
    (h_den : 0 < β * d_exit - β ^ T0 * d_stay) :
    (m_inf - β ^ T0 * d_stay) / (β * d_exit - β ^ T0 * d_stay) ≤ p_T0 ∧
    0 < (m_inf - β ^ T0 * d_stay) / (β * d_exit - β ^ T0 * d_stay) := by
  refine ⟨?_, div_pos h_num h_den⟩
  rw [div_le_iff₀ h_den]
  linarith

/-- Dominación geométrica por bloques de longitud `T0`:
    si `P(τ > k * T0) ≤ (1 - ε0)^k`, entonces `∑_{t < N * T0} P(τ > t) ≤ T0 / ε0`. -/
theorem doob_geometric_expected_time_ub {T0 : ℕ} (_hT0 : 0 < T0) {ε0 : ℝ}
    (hε0_pos : 0 < ε0) (hε0_le : ε0 ≤ 1)
    (prob_gt : ℕ → ℝ) (_h_nn : ∀ t, 0 ≤ prob_gt t) (h_anti : Antitone prob_gt)
    (h_geom : ∀ k : ℕ, prob_gt (k * T0) ≤ (1 - ε0) ^ k) :
    ∀ N : ℕ, (∑ t ∈ Finset.range (N * T0), prob_gt t) ≤ (T0 : ℝ) / ε0 := by
  intro N
  have h_block : ∀ k : ℕ,
      (∑ j ∈ Finset.range T0, prob_gt (k * T0 + j)) ≤ (T0 : ℝ) * (1 - ε0) ^ k := by
    intro k
    have h1 : (∑ j ∈ Finset.range T0, prob_gt (k * T0 + j)) ≤
        ∑ _j ∈ Finset.range T0, prob_gt (k * T0) :=
      Finset.sum_le_sum (fun j _ => h_anti (Nat.le_add_right _ _))
    simp only [Finset.sum_const, Finset.card_range, nsmul_eq_mul] at h1
    exact h1.trans (mul_le_mul_of_nonneg_left (h_geom k) (Nat.cast_nonneg T0))
  have h_split : ∀ n : ℕ,
      (∑ t ∈ Finset.range (n * T0), prob_gt t) =
        ∑ k ∈ Finset.range n, ∑ j ∈ Finset.range T0, prob_gt (k * T0 + j) := by
    intro n
    induction n with
    | zero => simp
    | succ k ih =>
      rw [Nat.succ_mul, Finset.sum_range_add, ih, Finset.sum_range_succ]
  rw [h_split N]
  have h_sum_blocks :
      (∑ k ∈ Finset.range N, ∑ j ∈ Finset.range T0, prob_gt (k * T0 + j)) ≤
        ∑ k ∈ Finset.range N, (T0 : ℝ) * (1 - ε0) ^ k :=
    Finset.sum_le_sum (fun k _ => h_block k)
  have h_geom_sum : (∑ k ∈ Finset.range N, (1 - ε0) ^ k) ≤ 1 / ε0 := by
    have h1m_nn : 0 ≤ 1 - ε0 := sub_nonneg.mpr hε0_le
    have h_eq : ∀ n : ℕ, (∑ k ∈ Finset.range n, (1 - ε0) ^ k) * ε0 = 1 - (1 - ε0) ^ n := by
      intro n
      induction n with
      | zero => simp
      | succ m ihm =>
        rw [Finset.sum_range_succ, add_mul, ihm]
        ring
    have h_pow_nn : 0 ≤ (1 - ε0) ^ N := pow_nonneg h1m_nn N
    rw [le_div_iff₀ hε0_pos]
    linarith [h_eq N]
  calc (∑ k ∈ Finset.range N, ∑ j ∈ Finset.range T0, prob_gt (k * T0 + j))
      ≤ ∑ k ∈ Finset.range N, (T0 : ℝ) * (1 - ε0) ^ k := h_sum_blocks
    _ = (T0 : ℝ) * ∑ k ∈ Finset.range N, (1 - ε0) ^ k := by rw [← Finset.mul_sum]
    _ ≤ (T0 : ℝ) * (1 / ε0) := mul_le_mul_of_nonneg_left h_geom_sum (Nat.cast_nonneg T0)
    _ = (T0 : ℝ) / ε0 := by ring

end
end CegisBellman2D
