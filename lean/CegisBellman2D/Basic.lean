import Mathlib.Analysis.SpecialFunctions.Log.Basic

/-!
# Basic: Primitivas del modelo de economía abierta 2D (`cegis-bellman` v0.2)

Define los regímenes Markovianos `G, B`, la estructura `Model2D`, el precio racional
del bono `bondPrice`, la cartera escalar `portfolio`, la utilidad logarítmica separable
y los predicados de factibilidad y super-solución de Bellman.
-/

namespace CegisBellman2D

inductive Regime
  | G
  | B
  deriving DecidableEq, Repr

/-- Promedio Markoviano explícito sobre dos regímenes `{G, B}`. -/
def markovAvg (P : Regime → Regime → ℝ) (f : Regime → ℝ) (w : Regime) : ℝ :=
  P w .G * f .G + P w .B * f .B

lemma markovAvg_mono {P : Regime → Regime → ℝ} {f g : Regime → ℝ}
    (hP : ∀ w w', 0 ≤ P w w') (hfg : ∀ w', f w' ≤ g w') (w : Regime) :
    markovAvg P f w ≤ markovAvg P g w := by
  unfold markovAvg
  exact add_le_add (mul_le_mul_of_nonneg_left (hfg .G) (hP w .G))
                   (mul_le_mul_of_nonneg_left (hfg .B) (hP w .B))

lemma markovAvg_add (P : Regime → Regime → ℝ) (f g : Regime → ℝ) (w : Regime) :
    markovAvg P (fun w' => f w' + g w') w = markovAvg P f w + markovAvg P g w := by
  unfold markovAvg; ring

lemma markovAvg_const (P : Regime → Regime → ℝ) (hP_sum : ∀ w, P w .G + P w .B = 1)
    (c : ℝ) (w : Regime) :
    markovAvg P (fun _ => c) w = c := by
  unfold markovAvg
  calc P w .G * c + P w .B * c = (P w .G + P w .B) * c := by ring
    _ = 1 * c := by rw [hP_sum w]
    _ = c := one_mul c

lemma markovAvg_smul (P : Regime → Regime → ℝ) (c : ℝ) (f : Regime → ℝ) (w : Regime) :
    markovAvg P (fun w' => c * f w') w = c * markovAvg P f w := by
  unfold markovAvg; ring

/-- Especificación primitiva del modelo bidimensional `(K_t, f_t, ω_t)`. -/
structure Model2D where
  β : ℝ
  q : ℝ
  η : ℝ
  r_s : ℝ
  χ_def : ℝ
  A : Regime → ℝ
  R0 : Regime → ℝ
  ψ : Regime → ℝ
  φ : Regime → ℝ
  P : Regime → Regime → ℝ
  F : Regime → ℝ → ℝ → ℝ
  F_def : Regime → ℝ → ℝ → ℝ
  Y_max : ℝ
  Y_def : Regime → ℝ
  Y_def_max : ℝ
  hβ_pos : 0 < β
  hβ_lt : β < 1
  hq_pos : 0 < q
  hq_lt : q < 1
  hη_pos : 0 < η
  hη_lt : η < 1
  hrs_pos : 0 < r_s
  himp : β * (1 + r_s) < 1
  hR0 : ∀ w, 1 + r_s ≤ R0 w
  hψ : ∀ w, 0 ≤ ψ w
  hφ : ∀ w, 0 ≤ φ w
  hP_nonneg : ∀ w w', 0 ≤ P w w'
  hP_sum : ∀ w, P w .G + P w .B = 1
  hF_nonneg : ∀ w K L, 0 ≤ K → 0 ≤ L → L < 1 → 0 ≤ F w K L
  hF_le : ∀ w K L, 0 ≤ K → 0 ≤ L → L < 1 → F w K L ≤ Y_max
  hFdef_nonneg : ∀ w K L, 0 ≤ K → 0 ≤ L → L < 1 → 0 ≤ F_def w K L
  hFdef_le : ∀ w K L, 0 ≤ K → 0 ≤ L → L < 1 → F_def w K L ≤ Y_def w
  hYdef_le : ∀ w, Y_def w ≤ Y_def_max

namespace Model2D

noncomputable def q_s (m : Model2D) : ℝ := 1 / (1 + m.r_s)

lemma q_s_pos (m : Model2D) : 0 < m.q_s := by
  unfold q_s; positivity [m.hrs_pos]

lemma q_s_mul_one_add_rs (m : Model2D) : m.q_s * (1 + m.r_s) = 1 := by
  unfold q_s
  have h : 1 + m.r_s ≠ 0 := by linarith [m.hrs_pos]
  field_simp

/-- Precio unitario del bono `Q(K', f', ω)`. -/
noncomputable def bondPrice (m : Model2D) (K' f' : ℝ) (w : Regime) : ℝ :=
  if 0 ≤ f' then m.q_s else 1 / (m.R0 w + m.ψ w * ((-f') / K') ^ 2)

/-- Cartera escalar post-decisión `a(K', f', ω) = K' + Q(K', f', ω) * f'`. -/
noncomputable def portfolio (m : Model2D) (K' f' : ℝ) (w : Regime) : ℝ :=
  K' + m.bondPrice K' f' w * f'

/-- Utilidad separable `u(c, L) = η ln c + (1 - η) ln(1 - L)`. -/
noncomputable def utility (m : Model2D) (c L : ℝ) : ℝ :=
  m.η * Real.log c + (1 - m.η) * Real.log (1 - L)

/-- Recursos disponibles en repago `R_ω(K, f, L) = q K + f + F_ω(K, L)`. -/
def resources (m : Model2D) (K f L : ℝ) (w : Regime) : ℝ :=
  m.q * K + f + m.F w K L

/-- Recursos disponibles en default autárquico `q K + F_def(K, L)`. -/
def resourcesDef (m : Model2D) (K L : ℝ) (w : Regime) : ℝ :=
  m.q * K + m.F_def w K L

/-- Estado factible en repago: `K > 0` y `f ≥ -φ_ω K`. -/
def FeasibleState (m : Model2D) (K f : ℝ) (w : Regime) : Prop :=
  0 < K ∧ -m.φ w * K ≤ f

/-- Acción factible de repago desde `(K, f, ω)`. -/
def FeasibleAct (m : Model2D) (K f K' f' L : ℝ) (w : Regime) : Prop :=
  0 < K' ∧ -m.φ w * K' ≤ f' ∧ 0 ≤ L ∧ L < 1 ∧ m.portfolio K' f' w < m.resources K f L w

/-- Acción factible en default autárquico desde `(K, ω)`. -/
def FeasibleDefAct (m : Model2D) (K K' L : ℝ) (w : Regime) : Prop :=
  0 < K' ∧ 0 ≤ L ∧ L < 1 ∧ K' < m.resourcesDef K L w

/-- Super-solución de Bellman en repago sobre el dominio `D`. -/
def IsRepSuperSol (m : Model2D) (D : Regime → ℝ → ℝ → Prop)
    (Ψ : Regime → ℝ → ℝ → ℝ) : Prop :=
  ∀ w K f K' f' L, D w K f → m.FeasibleAct K f K' f' L w →
    m.utility (m.resources K f L w - m.portfolio K' f' w) L +
      m.β * markovAvg m.P (fun w' => Ψ w' K' f') w ≤ Ψ w K f

/-- Super-solución de Bellman restringida a permanencia dentro de `M`. -/
def IsStaySuperSol (m : Model2D) (M : Regime → ℝ → ℝ → Prop)
    (B : Regime → ℝ → ℝ → ℝ) : Prop :=
  ∀ w K f K' f' L, M w K f → M w K' f' → m.FeasibleAct K f K' f' L w →
    m.utility (m.resources K f L w - m.portfolio K' f' w) L +
      m.β * markovAvg m.P (fun w' => B w' K' f') w ≤ B w K f

/-- Super-solución de Bellman en default autárquico sobre el dominio `D_K`. -/
def IsDefSuperSol (m : Model2D) (D_K : ℝ → Prop)
    (Ψ_def : Regime → ℝ → ℝ) : Prop :=
  ∀ w K K' L, D_K K → m.FeasibleDefAct K K' L w →
    m.utility (m.resourcesDef K L w - K') L +
      m.β * markovAvg m.P (fun w' => Ψ_def w' K') w ≤ Ψ_def w K

end Model2D
end CegisBellman2D
