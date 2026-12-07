import CegisBellman2D.Basic
import CegisBellman2D.Lemma1Portfolio
import CegisBellman2D.TwoStageBellman
import CegisBellman2D.Lemma2MarkovTail
import CegisBellman2D.Doob2D

/-!
# Main: Exportación consolidada de teoremas principales de `cegis-bellman` v0.2
-/

namespace CegisBellman2D

/-- Paquete consolidado de garantías analíticas de `cegis-bellman` v0.2 (d = 2). -/
abbrev thm_lemma1_portfolio_pos := @lemma1_portfolio_pos
abbrev thm_lemma1_strictMono_f := @lemma1_strictMono_f
abbrev thm_lemma1_strictMono_K := @lemma1_strictMono_K
abbrev thm_two_stage_upper := @theorem1_two_stage_upper
abbrev thm_global_value_upper := @theorem1_global_value_upper
abbrev thm_witness_lower := @theorem1_witness_lower
abbrev thm_phi_seg_concaveOn := @Pwl1D.phi_seg_concaveOn
abbrev thm_lemma2_log_tail := @lemma2_log_tail
abbrev thm_lemma2_2slope_markov := @lemma2_2slope_markov
abbrev thm_lemma2_default_dominance := @lemma2_default_dominance
abbrev thm_det_stationary_escape := @theorem2_det_stationary_escape
abbrev thm_det_nonstationary_chain := @theorem2_det_nonstationary_chain
abbrev thm_doob_optional_stopping_2d := @doob_optional_stopping_2d
abbrev thm_doob_escape_prob_lb := @doob_escape_prob_lb
abbrev thm_doob_geometric_expected_time_ub := @doob_geometric_expected_time_ub

end CegisBellman2D
