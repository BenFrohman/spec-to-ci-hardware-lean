import HardwareCert.Spec

/-!
# HardwareCert.SafetyFSM

Machine-checked safety state-machine invariants for the LACT-24V-50 firmware:
1-tick E-stop dominance, active-fault latching, fail-safe outputs, cooldown-gated
latch persistence, clean recovery, and H-bridge shoot-through exclusion.
-/

namespace HardwareCert

theorem fsm_estop_dominance (st : ControllerState) (inp : SensorInput)
    (hestop : inp.estopAsserted = true) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  simp [controllerStep, hestop]

theorem fsm_active_fault_latches (st : ControllerState) (inp : SensorInput)
    (hf : hasActiveFault inp = true) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  have hne : detectFaultMask inp ≠ 0 := (hasActiveFault_iff_mask_ne_zero inp).mp hf
  simp [controllerStep, hne]

theorem fsm_overcurrent_trips (st : ControllerState) (inp : SensorInput)
    (hoc : inp.currentMa ≥ iTripMa) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  apply fsm_active_fault_latches
  simp only [hasActiveFault, detectFaultMask, hoc, ↓reduceIte, decide_eq_true_eq]
  omega

theorem fsm_overtemp_trips (st : ControllerState) (inp : SensorInput)
    (hot : inp.tempDc ≥ tTripDc) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  apply fsm_active_fault_latches
  simp only [hasActiveFault, detectFaultMask, hot, ↓reduceIte, decide_eq_true_eq]
  omega

theorem fsm_voltage_out_of_range_trips (st : ControllerState) (inp : SensorInput)
    (hv : inp.vSupplyMv < vMinMv ∨ inp.vSupplyMv > vMaxMv) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  apply fsm_active_fault_latches
  rcases hv with hlo | hhi
  · simp only [hasActiveFault, detectFaultMask, hlo, ↓reduceIte, decide_eq_true_eq]
    omega
  · simp only [hasActiveFault, detectFaultMask, hhi, ↓reduceIte, decide_eq_true_eq]
    omega

theorem fsm_endstop_hit_trips (st : ControllerState) (inp : SensorInput)
    (hes : inp.endstopMinHit = true ∨ inp.endstopMaxHit = true) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  apply fsm_active_fault_latches
  rcases hes with h1 | h2
  · simp only [hasActiveFault, detectFaultMask, h1, Bool.true_or, ↓reduceIte, decide_eq_true_eq]
    omega
  · simp only [hasActiveFault, detectFaultMask, h2, Bool.or_true, ↓reduceIte, decide_eq_true_eq]
    omega

theorem fsm_watchdog_or_stuck_trips (st : ControllerState) (inp : SensorInput)
    (hws : inp.watchdogTicks ≥ watchdogMaxTicks ∨ inp.sensorStuckTicks ≥ stuckMaxTicks) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  apply fsm_active_fault_latches
  rcases hws with hw | hs
  · simp only [hasActiveFault, detectFaultMask, hw, ↓reduceIte, decide_eq_true_eq]
    omega
  · simp only [hasActiveFault, detectFaultMask, hs, ↓reduceIte, decide_eq_true_eq]
    omega

theorem fsm_fault_latched_failsafe (st : ControllerState) (inp : SensorInput) :
    (controllerStep st inp).2.mode = .faultLatched →
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false ∧
    (controllerStep st inp).2.highSideCmd = false ∧
    (controllerStep st inp).2.lowSideCmd = false := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · intro _; simp
  · cases mode
    · intro hm; simp at hm
    · dsimp only; split <;> (intro hm; simp at hm)
    · dsimp only; split <;> (intro hm; simp at hm)
    · dsimp only; split
      · intro hm; simp at hm
      · intro _; simp

theorem fsm_latch_persists_without_reset (st : ControllerState) (inp : SensorInput)
    (hm : st.mode = .faultLatched) (hr : inp.resetReq = false) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  unfold controllerStep; dsimp only
  split
  · simp
  · simp [hm, hr]

theorem fsm_latch_persists_while_hot (st : ControllerState) (inp : SensorInput)
    (hm : st.mode = .faultLatched) (hhot : inp.tempDc > tClearDc) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  have hnotle : ¬ (inp.tempDc ≤ tClearDc) := by omega
  unfold controllerStep; dsimp only
  split
  · simp
  · simp [hm, hnotle]

theorem fsm_latch_persists_during_cooldown (st : ControllerState) (inp : SensorInput)
    (hm : st.mode = .faultLatched) (hcd : st.cooldownTicks < cooldownMinTicks) :
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  have hnotge : ¬ (st.cooldownTicks ≥ cooldownMinTicks) := by omega
  unfold controllerStep; dsimp only
  split
  · simp
  · simp [hm, hnotge]

theorem fsm_clean_recovery_to_ready (st : ControllerState) (inp : SensorInput)
    (hm : st.mode = .faultLatched)
    (hno : detectFaultMask inp = 0)
    (hestop : inp.estopAsserted = false)
    (hr : inp.resetReq = true)
    (hcool : inp.tempDc ≤ tClearDc)
    (hcd : st.cooldownTicks ≥ cooldownMinTicks) :
    (controllerStep st inp).2.mode = .ready ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false ∧
    (controllerStep st inp).1.latchedFaults = 0 := by
  unfold controllerStep
  simp [hestop, hno, hm, hr, hcool, hcd]

theorem fsm_shoot_through_exclusion (st : ControllerState) (inp : SensorInput) :
    ¬ ((controllerStep st inp).2.highSideCmd = true ∧
       (controllerStep st inp).2.lowSideCmd = true) := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · simp
  · cases mode
    · simp
    · dsimp only; split
      · simp
      · simp only [decide_eq_true_eq]; omega
    · dsimp only; split
      · simp
      · simp only [decide_eq_true_eq]; omega
    · dsimp only; split <;> simp

theorem fsm_disabled_or_zero_pwm_gates_off (st : ControllerState) (inp : SensorInput) :
    ((controllerStep st inp).2.hbridgeEn = false ∨ (controllerStep st inp).2.pwm = 0) →
    (controllerStep st inp).2.highSideCmd = false ∧
    (controllerStep st inp).2.lowSideCmd = false := by
  rcases st with ⟨mode, latched, integral, prevErr, cooldown⟩
  unfold controllerStep; dsimp only
  split
  · intro _; simp
  · cases mode
    · intro _; simp
    · dsimp only; split
      · intro _; simp
      · intro h
        rcases h with hhb | hpwm
        · simp at hhb
        · dsimp only at hpwm ⊢; rw [hpwm]; decide
    · dsimp only; split
      · intro _; simp
      · intro h
        rcases h with hhb | hpwm
        · simp at hhb
        · dsimp only at hpwm ⊢; rw [hpwm]; decide
    · dsimp only; split <;> (intro _; simp)

theorem fsm_init_tick_deenergized (st : ControllerState) (inp : SensorInput)
    (hi : st.mode = .init) :
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false := by
  unfold controllerStep; dsimp only
  split
  · simp
  · simp [hi]

end HardwareCert
