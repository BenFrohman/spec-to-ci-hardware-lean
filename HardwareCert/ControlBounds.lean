import HardwareCert.Spec
import HardwareCert.CadClearance
import HardwareCert.ElectricalBudget
import HardwareCert.SafetyFSM

/-!
# HardwareCert.ControlBounds

Machine-checked fixed-point PID clamping, anti-windup bounds, soft-limit directional
blocking, discrete thermal decay and inductive thermal envelope, multi-step E-stop
safety, and end-to-end system soundness.
-/

namespace HardwareCert

theorem clampInt_ge_lo (lo hi x : Int) (h : lo ≤ hi) : lo ≤ clampInt lo hi x := by
  unfold clampInt
  split
  · omega
  · split <;> omega

theorem clampInt_le_hi (lo hi x : Int) (h : lo ≤ hi) : clampInt lo hi x ≤ hi := by
  unfold clampInt
  split
  · omega
  · split <;> omega

private theorem computeActivePwm_bounds (st : ControllerState) (inp : SensorInput) :
    -pwmMax ≤ computeActivePwm st inp ∧ computeActivePwm st inp ≤ pwmMax := by
  unfold computeActivePwm; dsimp only
  have hbound : -pwmMax ≤ pwmMax := by decide
  have hc1 : -pwmMax ≤ clampInt (-pwmMax) pwmMax
      ((pidKp * (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm) +
        pidKi * clampInt (-iClamp) iClamp (st.integral + (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm)) +
        pidKd * (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm - st.prevError)).tdiv pidDiv) :=
    clampInt_ge_lo _ _ _ hbound
  have hc2 : clampInt (-pwmMax) pwmMax
      ((pidKp * (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm) +
        pidKi * clampInt (-iClamp) iClamp (st.integral + (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm)) +
        pidKd * (clampInt softMinUm softMaxUm inp.targetUm - inp.posUm - st.prevError)).tdiv pidDiv) ≤ pwmMax :=
    clampInt_le_hi _ _ _ hbound
  simp only [pwmMax] at hc1 hc2 ⊢
  split
  · omega
  · split <;> omega

theorem pwm_always_bounded (st : ControllerState) (inp : SensorInput) :
    -pwmMax ≤ (controllerStep st inp).2.pwm ∧ (controllerStep st inp).2.pwm ≤ pwmMax := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · simp [pwmMax]
  · cases mode
    · simp [pwmMax]
    · dsimp only; split
      · simp [pwmMax]
      · exact computeActivePwm_bounds _ inp
    · dsimp only; split
      · simp [pwmMax]
      · exact computeActivePwm_bounds _ inp
    · dsimp only; split <;> simp [pwmMax]

theorem integral_always_bounded (st : ControllerState) (inp : SensorInput)
    (hin : -iClamp ≤ st.integral ∧ st.integral ≤ iClamp) :
    -iClamp ≤ (controllerStep st inp).1.integral ∧ (controllerStep st inp).1.integral ≤ iClamp := by
  have hbound : -iClamp ≤ iClamp := by decide
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · simp [iClamp]
  · cases mode
    · simp [iClamp]
    · dsimp only; split
      · simp [iClamp]
      · exact ⟨clampInt_ge_lo _ _ _ hbound, clampInt_le_hi _ _ _ hbound⟩
    · dsimp only; split
      · simp [iClamp]
      · exact ⟨clampInt_ge_lo _ _ _ hbound, clampInt_le_hi _ _ _ hbound⟩
    · dsimp only; split
      · simp [iClamp]
      · exact hin

private theorem computeActivePwm_soft_low (st : ControllerState) (inp : SensorInput)
    (hlo : inp.posUm ≤ softMinUm) : 0 ≤ computeActivePwm st inp := by
  have hnotgt : ¬ (inp.posUm ≥ softMaxUm) := by
    simp only [softMinUm, softMaxUm] at hlo ⊢; omega
  unfold computeActivePwm; dsimp only
  simp only [hlo, hnotgt, decide_true, Bool.true_and, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceIte]
  split
  · omega
  · rename_i hneg; simp only [decide_eq_true_eq] at hneg; omega

theorem soft_limit_low_blocks_negative_pwm (st : ControllerState) (inp : SensorInput)
    (hlo : inp.posUm ≤ softMinUm) :
    0 ≤ (controllerStep st inp).2.pwm := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · simp
  · cases mode
    · simp
    · dsimp only; split
      · simp
      · exact computeActivePwm_soft_low _ inp hlo
    · dsimp only; split
      · simp
      · exact computeActivePwm_soft_low _ inp hlo
    · dsimp only; split <;> simp

private theorem computeActivePwm_soft_high (st : ControllerState) (inp : SensorInput)
    (hhi : inp.posUm ≥ softMaxUm) : computeActivePwm st inp ≤ 0 := by
  have hnotle : ¬ (inp.posUm ≤ softMinUm) := by
    simp only [softMinUm, softMaxUm] at hhi ⊢; omega
  unfold computeActivePwm; dsimp only
  simp only [hhi, hnotle, decide_true, Bool.true_and, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceIte]
  split
  · omega
  · rename_i hpos; simp only [decide_eq_true_eq] at hpos; omega

theorem soft_limit_high_blocks_positive_pwm (st : ControllerState) (inp : SensorInput)
    (hhi : inp.posUm ≥ softMaxUm) :
    (controllerStep st inp).2.pwm ≤ 0 := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · simp
  · cases mode
    · simp
    · dsimp only; split
      · simp
      · exact computeActivePwm_soft_high _ inp hhi
    · dsimp only; split
      · simp
      · exact computeActivePwm_soft_high _ inp hhi
    · dsimp only; split <;> simp

theorem thermal_step_ge_ambient (t pwm : Int) :
    tAmbientDc ≤ thermalStep t pwm := by
  unfold thermalStep
  dsimp only
  split <;> omega

theorem thermal_strict_decay_when_off (t : Int) (hgt : tAmbientDc < t) :
    thermalStep t 0 < t ∧ tAmbientDc ≤ thermalStep t 0 := by
  unfold thermalStep
  have hclamp : clampInt (-pwmMax) pwmMax 0 = 0 := by decide
  rw [hclamp]
  simp only [tAmbientDc, heatDiv, coolDiv] at hgt ⊢
  have hcond : t > 250 := by omega
  simp only [hcond, ↓reduceIte]
  have hcool_ge : (t - 250 + (10 - 1)) / 10 ≥ 1 := by omega
  have hcool_le : (t - 250 + (10 - 1)) / 10 ≤ t - 250 := by omega
  split <;> omega

private theorem sq_le_million (p : Int) (h1 : -1000 ≤ p) (h2 : p ≤ 1000) :
    p * p ≤ 1000000 := by
  have hnonneg : 0 ≤ (1000 - p) * (1000 + p) := by
    apply Int.mul_nonneg <;> omega
  have hident : (1000 - p) * (1000 + p) = 1000000 - p * p := by
    have := Int.mul_add (1000 - p) 1000 p
    have := Int.sub_mul 1000 p 1000
    have := Int.sub_mul 1000 p p
    omega
  omega

theorem thermal_envelope_invariant (t pwm : Int)
    (hlo : tAmbientDc ≤ t) (hhi : t ≤ tEnvelopeDc) :
    thermalStep t pwm ≤ tEnvelopeDc := by
  unfold thermalStep; dsimp only
  have hbound : -pwmMax ≤ pwmMax := by decide
  have hp1 : -pwmMax ≤ clampInt (-pwmMax) pwmMax pwm := clampInt_ge_lo _ _ _ hbound
  have hp2 : clampInt (-pwmMax) pwmMax pwm ≤ pwmMax := clampInt_le_hi _ _ _ hbound
  generalize clampInt (-pwmMax) pwmMax pwm = p at hp1 hp2 ⊢
  simp only [pwmMax] at hp1 hp2
  have hsq : p * p ≤ 1000000 := sq_le_million p hp1 hp2
  have hheat : p * p / heatDiv ≤ 20 := by
    simp only [heatDiv]; omega
  simp only [tAmbientDc, tEnvelopeDc, coolDiv] at hlo hhi ⊢
  by_cases hgt : t > 250
  · simp only [hgt, ↓reduceIte]
    split <;> omega
  · simp only [hgt, ↓reduceIte]
    split <;> omega

theorem multi_step_estop_failsafe (n : Nat) (st : ControllerState) (inputs : Nat → SensorInput)
    (hestop : ∀ k, (inputs k).estopAsserted = true) :
    (controllerStep (runSteps n st inputs) (inputs n)).2.mode = .faultLatched ∧
    (controllerStep (runSteps n st inputs) (inputs n)).2.pwm = 0 ∧
    (controllerStep (runSteps n st inputs) (inputs n)).2.hbridgeEn = false := by
  exact fsm_estop_dominance (runSteps n st inputs) (inputs n) (hestop n)

theorem end_to_end_system_soundness :
    (nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm <
      nominalCad.cavityLenMm) ∧
    (nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen ≥
      nominalElec.vSupplyMaxMv * nominalElec.deratingNum) ∧
    (nominalElec.iMosfetContMa * nominalElec.deratingDen ≥
      nominalElec.iTripMa * nominalElec.deratingNum) ∧
    (∀ st inp, ¬ ((controllerStep st inp).2.highSideCmd = true ∧
                  (controllerStep st inp).2.lowSideCmd = true)) ∧
    (∀ st inp, -pwmMax ≤ (controllerStep st inp).2.pwm ∧
               (controllerStep st inp).2.pwm ≤ pwmMax) ∧
    (∀ t pwm, tAmbientDc ≤ t → t ≤ tEnvelopeDc → thermalStep t pwm ≤ tEnvelopeDc) := by
  exact ⟨cad_axial_cavity_fit_nominal, elec_voltage_derating_margin, elec_current_derating_margin,
    fsm_shoot_through_exclusion, pwm_always_bounded, thermal_envelope_invariant⟩

theorem thermal_envelope_strictly_below_abs_max (t pwm : Int)
    (hlo : tAmbientDc ≤ t) (hhi : t ≤ tEnvelopeDc) :
    thermalStep t pwm < tAbsMaxDc := by
  have henv : thermalStep t pwm ≤ tEnvelopeDc := thermal_envelope_invariant t pwm hlo hhi
  have hlt : tEnvelopeDc < tAbsMaxDc := by decide
  omega

end HardwareCert
