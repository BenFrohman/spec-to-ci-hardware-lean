import HardwareCert.Spec
import HardwareCert.CadClearance
import HardwareCert.ElectricalBudget
import HardwareCert.SafetyFSM
import HardwareCert.ControlBounds

/-!
# HardwareCert.Semantics (Truth Gate / Semantics Lock)

Paper file: `paper/main.tex`
Paper SHA-256: `41f56dfc7f22b9085180090dc4fa5db729284b3494fe63bfe1c90795aa01dea2`

This module defines `formal_claim` (the machine-checked Lean 4 development across
CAD clearance, electrical derating, safety FSM, and control/thermal bounds) and
`paper_claim` (an independent literal transcription of Theorems 1--4 in `paper/main.tex`,
never referencing or aliasing `formal_claim`), and proves
`intended_correspondence : formal_claim ↔ paper_claim` without `Iff.rfl` or `rfl`.
-/

namespace HardwareCert

/-- Aggregated machine-checked claims across all 23 theorem groups of HardwareCert. -/
def formal_claim : Prop :=
  -- 1. Axial cavity fit & >= 4mm assembly clearance
  ((nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm <
      nominalCad.cavityLenMm) ∧
   (nominalCad.cavityLenMm -
      (nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm) ≥ 4)) ∧
  -- 2. Wall thickness & housing length
  ((nominalCad.wallThicknessMm ≥ nominalCad.minWallMm) ∧
   (nominalCad.housingLenMm = nominalCad.cavityLenMm + 2 * nominalCad.wallThicknessMm)) ∧
  -- 3. Flange BCD clearance & pilot bore inside BCD
  ((nominalCad.motorBcdMm + 2 * nominalCad.boltHoleRMm + 2 * nominalCad.minEdgeMm ≤
      nominalCad.flangeWidthMm) ∧
   (2 * nominalCad.pilotBoreRMm + 2 * nominalCad.boltHoleRMm < nominalCad.motorBcdMm)) ∧
  -- 4. Thread engagement & heatsink fin span
  ((nominalCad.threadEngagementMm ≥ nominalCad.minThreadEngagementMm) ∧
   (nominalCad.finCount * nominalCad.finThicknessMm +
      (nominalCad.finCount - 1) * nominalCad.finGapMm ≤
      nominalCad.housingWidthMm - 2 * nominalCad.wallThicknessMm)) ∧
  -- 5. Universal carriage containment across full stroke
  (∀ posMm : Nat, posMm ≤ nominalCad.strokeMm →
    nominalCad.wallThicknessMm + nominalCad.endstopMarginMm + posMm + nominalCad.carriageLenMm ≤
      nominalCad.wallThicknessMm + nominalCad.cavityLenMm - nominalCad.endstopMarginMm) ∧
  -- 6. MOSFET voltage & current derating >= 1.5x
  ((nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen ≥
      nominalElec.vSupplyMaxMv * nominalElec.deratingNum) ∧
   (nominalElec.iMosfetContMa * nominalElec.deratingDen ≥
      nominalElec.iTripMa * nominalElec.deratingNum)) ∧
  -- 7. Shunt power at trip = 1280 mW & >= 1.5x power derating
  (((nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000 = 1280) ∧
   (nominalElec.pShuntRatedMw * nominalElec.deratingDen ≥
      ((nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000) *
        nominalElec.deratingNum)) ∧
  -- 8. ADC voltage non-saturation & int32 scaling non-overflow
  ((((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain ≤
      nominalElec.vRail3v3Mv) ∧
   (((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain *
      nominalElec.adcMax < 2147483648)) ∧
  -- 9. Dead-time, rail ordering, thermal threshold ordering, steady-state margin
  ((nominalElec.deadtimeNs ≥ nominalElec.minDeadtimeNs) ∧
   (nominalElec.vSupplyMinMv < nominalElec.vSupplyNomMv ∧
    nominalElec.vSupplyNomMv < nominalElec.vSupplyMaxMv ∧
    nominalElec.vSupplyMaxMv < nominalElec.vTvsClampMv ∧
    nominalElec.vTvsClampMv < nominalElec.vMosfetDsMaxMv) ∧
   (nominalElec.tAmbientDc < nominalElec.tClearDc ∧
    nominalElec.tClearDc < nominalElec.tTripDc ∧
    nominalElec.tTripDc < nominalElec.tEnvelopeDc ∧
    nominalElec.tEnvelopeDc < nominalElec.tAbsMaxDc) ∧
   (nominalElec.tAmbientDc +
      (nominalElec.maxSteadyPowerMw * nominalElec.heatsinkRthDcPerW) / 1000 <
      nominalElec.tTripDc)) ∧
  -- 10. 1-tick E-stop dominance
  (∀ st inp, inp.estopAsserted = true →
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false) ∧
  -- 11. Active fault latching
  (∀ st inp, hasActiveFault inp = true →
    (controllerStep st inp).2.mode = .faultLatched ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false) ∧
  -- 12. Fault-latched fail-safe output
  (∀ st inp, (controllerStep st inp).2.mode = .faultLatched →
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false ∧
    (controllerStep st inp).2.highSideCmd = false ∧
    (controllerStep st inp).2.lowSideCmd = false) ∧
  -- 13. Fault-latch persistence (no reset, hot, cooldown)
  ((∀ st inp, st.mode = .faultLatched → inp.resetReq = false →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, st.mode = .faultLatched → inp.tempDc > tClearDc →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, st.mode = .faultLatched → st.cooldownTicks < cooldownMinTicks →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false)) ∧
  -- 14. Clean recovery to READY
  (∀ st inp, st.mode = .faultLatched → detectFaultMask inp = 0 →
    inp.estopAsserted = false → inp.resetReq = true →
    inp.tempDc ≤ tClearDc → st.cooldownTicks ≥ cooldownMinTicks →
    (controllerStep st inp).2.mode = .ready ∧
    (controllerStep st inp).2.pwm = 0 ∧
    (controllerStep st inp).2.hbridgeEn = false ∧
    (controllerStep st inp).1.latchedFaults = 0) ∧
  -- 15. Shoot-through exclusion, disabled/zero-PWM gates off, init tick de-energized
  ((∀ st inp, ¬ ((controllerStep st inp).2.highSideCmd = true ∧
                 (controllerStep st inp).2.lowSideCmd = true)) ∧
   (∀ st inp, ((controllerStep st inp).2.hbridgeEn = false ∨ (controllerStep st inp).2.pwm = 0) →
      (controllerStep st inp).2.highSideCmd = false ∧
      (controllerStep st inp).2.lowSideCmd = false) ∧
   (∀ st inp, st.mode = .init →
      (controllerStep st inp).2.pwm = 0 ∧ (controllerStep st inp).2.hbridgeEn = false)) ∧
  -- 16. PWM bounds & integral anti-windup bounds
  ((∀ st inp, -pwmMax ≤ (controllerStep st inp).2.pwm ∧ (controllerStep st inp).2.pwm ≤ pwmMax) ∧
   (∀ st inp, -iClamp ≤ st.integral ∧ st.integral ≤ iClamp →
      -iClamp ≤ (controllerStep st inp).1.integral ∧ (controllerStep st inp).1.integral ≤ iClamp)) ∧
  -- 17. Soft-limit directional blocking
  ((∀ st inp, inp.posUm ≤ softMinUm → 0 ≤ (controllerStep st inp).2.pwm) ∧
   (∀ st inp, inp.posUm ≥ softMaxUm → (controllerStep st inp).2.pwm ≤ 0)) ∧
  -- 18. Ambient floor & strict cooling when PWM = 0
  ((∀ t pwm, tAmbientDc ≤ thermalStep t pwm) ∧
   (∀ t, tAmbientDc < t → thermalStep t 0 < t ∧ tAmbientDc ≤ thermalStep t 0)) ∧
  -- 19. Inductive thermal envelope
  (∀ t pwm, tAmbientDc ≤ t → t ≤ tEnvelopeDc → thermalStep t pwm ≤ tEnvelopeDc) ∧
  -- 20. Multi-step E-stop safety & end-to-end system soundness
  ((∀ n st inputs, (∀ k, (inputs k).estopAsserted = true) →
      (controllerStep (runSteps n st inputs) (inputs n)).2.mode = .faultLatched ∧
      (controllerStep (runSteps n st inputs) (inputs n)).2.pwm = 0 ∧
      (controllerStep (runSteps n st inputs) (inputs n)).2.hbridgeEn = false) ∧
   ((nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm <
      nominalCad.cavityLenMm) ∧
    (nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen ≥
      nominalElec.vSupplyMaxMv * nominalElec.deratingNum) ∧
    (nominalElec.iMosfetContMa * nominalElec.deratingDen ≥
      nominalElec.iTripMa * nominalElec.deratingNum) ∧
    (∀ st inp, ¬ ((controllerStep st inp).2.highSideCmd = true ∧
                  (controllerStep st inp).2.lowSideCmd = true)) ∧
    (∀ st inp, -pwmMax ≤ (controllerStep st inp).2.pwm ∧
               (controllerStep st inp).2.pwm ≤ pwmMax) ∧
    (∀ t pwm, tAmbientDc ≤ t → t ≤ tEnvelopeDc → thermalStep t pwm ≤ tEnvelopeDc))) ∧
  -- 21. Unscaled shunt-ADC product exceeds signed 32-bit range
  (nominalElec.iTripMa * nominalElec.rShuntMohm * nominalElec.shuntAmpGain * nominalElec.adcMax >
    2147483648) ∧
  -- 22. Inductive thermal envelope stays strictly below the absolute maximum
  (∀ t pwm, tAmbientDc ≤ t → t ≤ tEnvelopeDc → thermalStep t pwm < tAbsMaxDc) ∧
  -- 23. Channel-specific fault trips: overcurrent, overtemperature, supply window, end-stops, watchdog/stuck sensor
  ((∀ st inp, inp.currentMa ≥ iTripMa →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, inp.tempDc ≥ tTripDc →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, inp.vSupplyMv < vMinMv ∨ inp.vSupplyMv > vMaxMv →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, inp.endstopMinHit = true ∨ inp.endstopMaxHit = true →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false) ∧
   (∀ st inp, inp.watchdogTicks ≥ watchdogMaxTicks ∨ inp.sensorStuckTicks ≥ stuckMaxTicks →
      (controllerStep st inp).2.mode = .faultLatched ∧
      (controllerStep st inp).2.pwm = 0 ∧
      (controllerStep st inp).2.hbridgeEn = false))

/--
Independent literal Lean transcription of Theorems 1--4 in `paper/main.tex`
(path: `paper/main.tex`, SHA-256: `41f56dfc7f22b9085180090dc4fa5db729284b3494fe63bfe1c90795aa01dea2`, Sections 3--4, pp. 2--3).

Verbatim English claims covered:
- Theorem 1 (Parametric CAD Clearance & Non-Interference): axial cavity fit with >= 4 mm
  clearance, wall >= minWall, housingLen = cavityLen + 2*wall, flange BCD & pilot bore
  clearances, thread engagement >= 4 mm, heatsink fin span <= interior width, and universal
  carriage containment across 0..50 mm stroke.
- Theorem 2 (Electrical Derating, ADC Scaling, & Thermal Budget): >= 1.5x MOSFET voltage
  and current derating, shunt dissipation 1280 mW with >= 1.5x power derating, ADC voltage
  <= 3300 mV with int32 non-overflow, 250 ns dead-time >= 100 ns, ordered voltage/thermal
  windows, and steady-state temperature strictly below trip.
- Theorem 3 (Safety FSM Dominance, Latching, & Shoot-Through Exclusion): 1-tick E-stop
  dominance, 8-channel fault latching, fail-safe FAULT_LATCHED outputs, latch persistence
  under missing reset / hot / cooldown, clean recovery to READY, shoot-through exclusion,
  disabled/zero-PWM gates off, and INIT de-energized.
- Theorem 4 (Fixed-Point Control Bounds, Soft Limits, & Thermal Envelope): global PWM
  clamp [-1000, 1000], anti-windup clamp [-50000, 50000], directional soft-limit blocking,
  ambient lower bound and strict off-state cooling, inductive thermal envelope <= 105.0 C,
  multi-step E-stop safety, and end-to-end system soundness.
- The unscaled shunt-ADC product 8000 * 20 * 20 * 4095 exceeds 2^31.
- The inductive thermal envelope stays strictly below the 125.0 C absolute limit.
- Each listed fault channel (overcurrent, overtemperature, supply window, end-stops,
  watchdog timeout, stuck sensor) latches FAULT_LATCHED with pwm = 0 and hbridgeEn = false.
-/
def paper_claim : Prop :=
  -- P1. Axial cavity fit & clearance
  (nominalCad.cavityLenMm > nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm ∧
   4 ≤ nominalCad.cavityLenMm - (nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm)) ∧
  -- P2. Wall thickness & housing length
  (nominalCad.minWallMm ≤ nominalCad.wallThicknessMm ∧
   nominalCad.cavityLenMm + 2 * nominalCad.wallThicknessMm = nominalCad.housingLenMm) ∧
  -- P3. Flange BCD & pilot bore
  (nominalCad.flangeWidthMm ≥ nominalCad.motorBcdMm + 2 * nominalCad.boltHoleRMm + 2 * nominalCad.minEdgeMm ∧
   nominalCad.motorBcdMm > 2 * nominalCad.pilotBoreRMm + 2 * nominalCad.boltHoleRMm) ∧
  -- P4. Fastener thread engagement & heatsink fin span
  (nominalCad.minThreadEngagementMm ≤ nominalCad.threadEngagementMm ∧
   nominalCad.housingWidthMm - 2 * nominalCad.wallThicknessMm ≥
     nominalCad.finCount * nominalCad.finThicknessMm + (nominalCad.finCount - 1) * nominalCad.finGapMm) ∧
  -- P5. Universal carriage containment
  (∀ p : Nat, p ≤ nominalCad.strokeMm →
    nominalCad.wallThicknessMm + nominalCad.cavityLenMm - nominalCad.endstopMarginMm ≥
      nominalCad.wallThicknessMm + nominalCad.endstopMarginMm + p + nominalCad.carriageLenMm) ∧
  -- P6. MOSFET voltage & current derating >= 1.5x
  (nominalElec.vSupplyMaxMv * nominalElec.deratingNum ≤ nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen ∧
   nominalElec.iTripMa * nominalElec.deratingNum ≤ nominalElec.iMosfetContMa * nominalElec.deratingDen) ∧
  -- P7. Shunt power & derating
  (1280 = (nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000 ∧
   ((nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000) * nominalElec.deratingNum ≤
     nominalElec.pShuntRatedMw * nominalElec.deratingDen) ∧
  -- P8. ADC non-saturation & int32 non-overflow
  (nominalElec.vRail3v3Mv ≥ ((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain ∧
   2147483648 > ((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain * nominalElec.adcMax) ∧
  -- P9. Dead-time, rail ordering, thermal ordering, steady-state margin
  (nominalElec.minDeadtimeNs ≤ nominalElec.deadtimeNs ∧
   (nominalElec.vMosfetDsMaxMv > nominalElec.vTvsClampMv ∧
    nominalElec.vTvsClampMv > nominalElec.vSupplyMaxMv ∧
    nominalElec.vSupplyMaxMv > nominalElec.vSupplyNomMv ∧
    nominalElec.vSupplyNomMv > nominalElec.vSupplyMinMv) ∧
   (nominalElec.tAbsMaxDc > nominalElec.tEnvelopeDc ∧
    nominalElec.tEnvelopeDc > nominalElec.tTripDc ∧
    nominalElec.tTripDc > nominalElec.tClearDc ∧
    nominalElec.tClearDc > nominalElec.tAmbientDc) ∧
   nominalElec.tTripDc > nominalElec.tAmbientDc + (nominalElec.maxSteadyPowerMw * nominalElec.heatsinkRthDcPerW) / 1000) ∧
  -- P10. 1-tick E-stop dominance
  (∀ s u, u.estopAsserted = true →
    (controllerStep s u).2.hbridgeEn = false ∧
    (controllerStep s u).2.pwm = 0 ∧
    (controllerStep s u).2.mode = .faultLatched) ∧
  -- P11. 8-channel fault latching
  (∀ s u, detectFaultMask u ≠ 0 →
    (controllerStep s u).2.hbridgeEn = false ∧
    (controllerStep s u).2.pwm = 0 ∧
    (controllerStep s u).2.mode = .faultLatched) ∧
  -- P12. Fail-safe output invariant
  (∀ s u, (controllerStep s u).2.mode = .faultLatched →
    (controllerStep s u).2.lowSideCmd = false ∧
    (controllerStep s u).2.highSideCmd = false ∧
    (controllerStep s u).2.hbridgeEn = false ∧
    (controllerStep s u).2.pwm = 0) ∧
  -- P13. Latch persistence
  ((∀ s u, s.mode = .faultLatched → u.resetReq = false →
      (controllerStep s u).2.hbridgeEn = false ∧ (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, s.mode = .faultLatched → tClearDc < u.tempDc →
      (controllerStep s u).2.hbridgeEn = false ∧ (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, s.mode = .faultLatched → s.cooldownTicks < cooldownMinTicks →
      (controllerStep s u).2.hbridgeEn = false ∧ (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched)) ∧
  -- P14. Clean recovery to READY
  (∀ s u, s.mode = .faultLatched → detectFaultMask u = 0 →
    u.estopAsserted = false → u.resetReq = true →
    u.tempDc ≤ tClearDc → cooldownMinTicks ≤ s.cooldownTicks →
    (controllerStep s u).1.latchedFaults = 0 ∧
    (controllerStep s u).2.hbridgeEn = false ∧
    (controllerStep s u).2.pwm = 0 ∧
    (controllerStep s u).2.mode = .ready) ∧
  -- P15. Shoot-through exclusion, disabled/zero-PWM gates off, init de-energized
  ((∀ s u, ¬ ((controllerStep s u).2.lowSideCmd = true ∧ (controllerStep s u).2.highSideCmd = true)) ∧
   (∀ s u, ((controllerStep s u).2.pwm = 0 ∨ (controllerStep s u).2.hbridgeEn = false) →
      (controllerStep s u).2.lowSideCmd = false ∧ (controllerStep s u).2.highSideCmd = false) ∧
   (∀ s u, s.mode = .init →
      (controllerStep s u).2.hbridgeEn = false ∧ (controllerStep s u).2.pwm = 0)) ∧
  -- P16. PWM & integral bounds
  ((∀ s u, (controllerStep s u).2.pwm ≤ pwmMax ∧ -pwmMax ≤ (controllerStep s u).2.pwm) ∧
   (∀ s u, s.integral ≤ iClamp ∧ -iClamp ≤ s.integral →
      (controllerStep s u).1.integral ≤ iClamp ∧ -iClamp ≤ (controllerStep s u).1.integral)) ∧
  -- P17. Soft limits
  ((∀ s u, u.posUm ≤ softMinUm → (controllerStep s u).2.pwm ≥ 0) ∧
   (∀ s u, softMaxUm ≤ u.posUm → (controllerStep s u).2.pwm ≤ 0)) ∧
  -- P18. Ambient floor & strict cooling when PWM = 0
  ((∀ t p, thermalStep t p ≥ tAmbientDc) ∧
   (∀ t, t > tAmbientDc → thermalStep t 0 ≥ tAmbientDc ∧ thermalStep t 0 < t)) ∧
  -- P19. Inductive thermal envelope
  (∀ t p, tAmbientDc ≤ t → t ≤ tEnvelopeDc → tEnvelopeDc ≥ thermalStep t p) ∧
  -- P20. Multi-step E-stop & end-to-end system soundness
  ((∀ n s us, (∀ k, (us k).estopAsserted = true) →
      (controllerStep (runSteps n s us) (us n)).2.hbridgeEn = false ∧
      (controllerStep (runSteps n s us) (us n)).2.pwm = 0 ∧
      (controllerStep (runSteps n s us) (us n)).2.mode = .faultLatched) ∧
   ((nominalCad.cavityLenMm > nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm) ∧
    (nominalElec.vSupplyMaxMv * nominalElec.deratingNum ≤ nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen) ∧
    (nominalElec.iTripMa * nominalElec.deratingNum ≤ nominalElec.iMosfetContMa * nominalElec.deratingDen) ∧
    (∀ s u, ¬ ((controllerStep s u).2.lowSideCmd = true ∧ (controllerStep s u).2.highSideCmd = true)) ∧
    (∀ s u, (controllerStep s u).2.pwm ≤ pwmMax ∧ -pwmMax ≤ (controllerStep s u).2.pwm) ∧
    (∀ t p, tAmbientDc ≤ t → t ≤ tEnvelopeDc → tEnvelopeDc ≥ thermalStep t p))) ∧
  -- P21. Unscaled shunt-ADC product exceeds signed 32-bit range
  (2147483648 < nominalElec.iTripMa * nominalElec.rShuntMohm * nominalElec.shuntAmpGain * nominalElec.adcMax) ∧
  -- P22. Inductive thermal envelope stays strictly below the absolute maximum
  (∀ t p, tAmbientDc ≤ t → t ≤ tEnvelopeDc → tAbsMaxDc > thermalStep t p) ∧
  -- P23. Channel-specific fault trips
  ((∀ s u, u.currentMa ≥ iTripMa →
      (controllerStep s u).2.hbridgeEn = false ∧
      (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, u.tempDc ≥ tTripDc →
      (controllerStep s u).2.hbridgeEn = false ∧
      (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, u.vSupplyMv < vMinMv ∨ u.vSupplyMv > vMaxMv →
      (controllerStep s u).2.hbridgeEn = false ∧
      (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, u.endstopMinHit = true ∨ u.endstopMaxHit = true →
      (controllerStep s u).2.hbridgeEn = false ∧
      (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched) ∧
   (∀ s u, u.watchdogTicks ≥ watchdogMaxTicks ∨ u.sensorStuckTicks ≥ stuckMaxTicks →
      (controllerStep s u).2.hbridgeEn = false ∧
      (controllerStep s u).2.pwm = 0 ∧
      (controllerStep s u).2.mode = .faultLatched))

theorem intended_correspondence : formal_claim ↔ paper_claim := by
  constructor
  · intro h
    rcases h with ⟨⟨h1a, h1b⟩, ⟨h2a, h2b⟩, ⟨h3a, h3b⟩, ⟨h4a, h4b⟩, h5, ⟨h6a, h6b⟩, ⟨h7a, h7b⟩,
      ⟨h8a, h8b⟩, ⟨h9a, ⟨h9b1, h9b2, h9b3, h9b4⟩, ⟨h9c1, h9c2, h9c3, h9c4⟩, h9d⟩,
      h10, h11, h12, ⟨h13a, h13b, h13c⟩, h14, ⟨h15a, h15b, h15c⟩, ⟨h16a, h16b⟩,
      ⟨h17a, h17b⟩, ⟨h18a, h18b⟩, h19, ⟨h20a, ⟨he1, he2, he3, he4, he5, he6⟩⟩, h21, h22, ⟨h23a, h23b, h23c, h23d, h23e⟩⟩
    refine ⟨⟨h1a, h1b⟩, ⟨h2a, h2b.symm⟩, ⟨h3a, h3b⟩, ⟨h4a, h4b⟩, h5, ⟨h6a, h6b⟩,
      ⟨h7a.symm, h7b⟩, ⟨h8a, h8b⟩,
      ⟨h9a, ⟨h9b4, h9b3, h9b2, h9b1⟩, ⟨h9c4, h9c3, h9c2, h9c1⟩, h9d⟩, ?_, ?_, ?_,
      ⟨?_, ?_, ?_⟩, ?_, ⟨?_, ?_, ?_⟩, ⟨?_, ?_⟩, ⟨h17a, h17b⟩, ⟨h18a, ?_⟩, h19,
      ⟨?_, ⟨he1, he2, he3, ?_, ?_, he6⟩⟩, h21, h22, ⟨?_, ?_, ?_, ?_, ?_⟩⟩
    · intro s u he; have ⟨a, b, c⟩ := h10 s u he; exact ⟨c, b, a⟩
    · intro s u hne
      have hf : hasActiveFault u = true := (hasActiveFault_iff_mask_ne_zero u).mpr hne
      have ⟨a, b, c⟩ := h11 s u hf; exact ⟨c, b, a⟩
    · intro s u hm; have ⟨a, b, c, d⟩ := h12 s u hm; exact ⟨d, c, b, a⟩
    · intro s u hm hr; have ⟨a, b, c⟩ := h13a s u hm hr; exact ⟨c, b, a⟩
    · intro s u hm hh; have ⟨a, b, c⟩ := h13b s u hm hh; exact ⟨c, b, a⟩
    · intro s u hm hc; have ⟨a, b, c⟩ := h13c s u hm hc; exact ⟨c, b, a⟩
    · intro s u hm hno he hr ht hc
      have ⟨a, b, c, d⟩ := h14 s u hm hno he hr ht hc; exact ⟨d, c, b, a⟩
    · intro s u ⟨hl, hh⟩; exact h15a s u ⟨hh, hl⟩
    · intro s u hor
      have ⟨a, b⟩ := h15b s u (Or.symm hor); exact ⟨b, a⟩
    · intro s u hi; have ⟨a, b⟩ := h15c s u hi; exact ⟨b, a⟩
    · intro s u; have ⟨a, b⟩ := h16a s u; exact ⟨b, a⟩
    · intro s u ⟨ha, hb⟩; have ⟨c, d⟩ := h16b s u ⟨hb, ha⟩; exact ⟨d, c⟩
    · intro t ht; have ⟨a, b⟩ := h18b t ht; exact ⟨b, a⟩
    · intro n s us he; have ⟨a, b, c⟩ := h20a n s us he; exact ⟨c, b, a⟩
    · intro s u ⟨hl, hh⟩; exact he4 s u ⟨hh, hl⟩
    · intro s u; have ⟨a, b⟩ := he5 s u; exact ⟨b, a⟩
    · intro s u hoc; have ⟨a, b, c⟩ := h23a s u hoc; exact ⟨c, b, a⟩
    · intro s u hot; have ⟨a, b, c⟩ := h23b s u hot; exact ⟨c, b, a⟩
    · intro s u hv; have ⟨a, b, c⟩ := h23c s u hv; exact ⟨c, b, a⟩
    · intro s u hes; have ⟨a, b, c⟩ := h23d s u hes; exact ⟨c, b, a⟩
    · intro s u hws; have ⟨a, b, c⟩ := h23e s u hws; exact ⟨c, b, a⟩
  · intro h
    rcases h with ⟨⟨h1a, h1b⟩, ⟨h2a, h2b⟩, ⟨h3a, h3b⟩, ⟨h4a, h4b⟩, h5, ⟨h6a, h6b⟩, ⟨h7a, h7b⟩,
      ⟨h8a, h8b⟩, ⟨h9a, ⟨h9b4, h9b3, h9b2, h9b1⟩, ⟨h9c4, h9c3, h9c2, h9c1⟩, h9d⟩,
      h10, h11, h12, ⟨h13a, h13b, h13c⟩, h14, ⟨h15a, h15b, h15c⟩, ⟨h16a, h16b⟩,
      ⟨h17a, h17b⟩, ⟨h18a, h18b⟩, h19, ⟨h20a, ⟨he1, he2, he3, he4, he5, he6⟩⟩, h21, h22, ⟨h23a, h23b, h23c, h23d, h23e⟩⟩
    refine ⟨⟨h1a, h1b⟩, ⟨h2a, h2b.symm⟩, ⟨h3a, h3b⟩, ⟨h4a, h4b⟩, h5, ⟨h6a, h6b⟩,
      ⟨h7a.symm, h7b⟩, ⟨h8a, h8b⟩,
      ⟨h9a, ⟨h9b1, h9b2, h9b3, h9b4⟩, ⟨h9c1, h9c2, h9c3, h9c4⟩, h9d⟩, ?_, ?_, ?_,
      ⟨?_, ?_, ?_⟩, ?_, ⟨?_, ?_, ?_⟩, ⟨?_, ?_⟩, ⟨h17a, h17b⟩, ⟨h18a, ?_⟩, h19,
      ⟨?_, ⟨he1, he2, he3, ?_, ?_, he6⟩⟩, h21, h22, ⟨?_, ?_, ?_, ?_, ?_⟩⟩
    · intro s u he; have ⟨c, b, a⟩ := h10 s u he; exact ⟨a, b, c⟩
    · intro s u hf
      have hne : detectFaultMask u ≠ 0 := (hasActiveFault_iff_mask_ne_zero u).mp hf
      have ⟨c, b, a⟩ := h11 s u hne; exact ⟨a, b, c⟩
    · intro s u hm; have ⟨d, c, b, a⟩ := h12 s u hm; exact ⟨a, b, c, d⟩
    · intro s u hm hr; have ⟨c, b, a⟩ := h13a s u hm hr; exact ⟨a, b, c⟩
    · intro s u hm hh; have ⟨c, b, a⟩ := h13b s u hm hh; exact ⟨a, b, c⟩
    · intro s u hm hc; have ⟨c, b, a⟩ := h13c s u hm hc; exact ⟨a, b, c⟩
    · intro s u hm hno he hr ht hc
      have ⟨d, c, b, a⟩ := h14 s u hm hno he hr ht hc; exact ⟨a, b, c, d⟩
    · intro s u ⟨hh, hl⟩; exact h15a s u ⟨hl, hh⟩
    · intro s u hor
      have ⟨b, a⟩ := h15b s u (Or.symm hor); exact ⟨a, b⟩
    · intro s u hi; have ⟨b, a⟩ := h15c s u hi; exact ⟨a, b⟩
    · intro s u; have ⟨b, a⟩ := h16a s u; exact ⟨a, b⟩
    · intro s u ⟨hb, ha⟩; have ⟨d, c⟩ := h16b s u ⟨ha, hb⟩; exact ⟨c, d⟩
    · intro t ht; have ⟨b, a⟩ := h18b t ht; exact ⟨a, b⟩
    · intro n s us he; have ⟨c, b, a⟩ := h20a n s us he; exact ⟨a, b, c⟩
    · intro s u ⟨hh, hl⟩; exact he4 s u ⟨hl, hh⟩
    · intro s u; have ⟨b, a⟩ := he5 s u; exact ⟨a, b⟩
    · intro s u hoc; have ⟨c, b, a⟩ := h23a s u hoc; exact ⟨a, b, c⟩
    · intro s u hot; have ⟨c, b, a⟩ := h23b s u hot; exact ⟨a, b, c⟩
    · intro s u hv; have ⟨c, b, a⟩ := h23c s u hv; exact ⟨a, b, c⟩
    · intro s u hes; have ⟨c, b, a⟩ := h23d s u hes; exact ⟨a, b, c⟩
    · intro s u hws; have ⟨c, b, a⟩ := h23e s u hws; exact ⟨a, b, c⟩

theorem formal_claim_holds : formal_claim :=
  ⟨⟨cad_axial_cavity_fit_nominal, cad_axial_clearance_ge_four⟩,
   ⟨cad_wall_thickness_sufficient, cad_housing_length_exact⟩,
   ⟨cad_flange_bcd_clearance, cad_pilot_inside_bcd⟩,
   ⟨cad_thread_engagement_sufficient, cad_heatsink_fin_span_fits⟩,
   cad_carriage_in_cavity_for_all_pos,
   ⟨elec_voltage_derating_margin, elec_current_derating_margin⟩,
   ⟨elec_shunt_power_at_trip_exact, elec_shunt_power_derating_margin⟩,
   ⟨elec_adc_voltage_no_saturation, elec_adc_scaling_no_int32_overflow⟩,
   ⟨elec_deadtime_sufficient, elec_voltage_window_ordered,
    elec_thermal_thresholds_ordered, elec_steady_state_thermal_margin⟩,
   fsm_estop_dominance,
   fsm_active_fault_latches,
   fsm_fault_latched_failsafe,
   ⟨fsm_latch_persists_without_reset, fsm_latch_persists_while_hot,
    fsm_latch_persists_during_cooldown⟩,
   fsm_clean_recovery_to_ready,
   ⟨fsm_shoot_through_exclusion, fsm_disabled_or_zero_pwm_gates_off,
    fsm_init_tick_deenergized⟩,
   ⟨pwm_always_bounded, integral_always_bounded⟩,
   ⟨soft_limit_low_blocks_negative_pwm, soft_limit_high_blocks_positive_pwm⟩,
   ⟨thermal_step_ge_ambient, thermal_strict_decay_when_off⟩,
   thermal_envelope_invariant,
   ⟨multi_step_estop_failsafe, end_to_end_system_soundness⟩,
   elec_unscaled_shunt_adc_product_exceeds_int32,
   thermal_envelope_strictly_below_abs_max,
   ⟨fsm_overcurrent_trips, fsm_overtemp_trips, fsm_voltage_out_of_range_trips,
    fsm_endstop_hit_trips, fsm_watchdog_or_stuck_trips⟩⟩

theorem paper_claim_holds : paper_claim :=
  intended_correspondence.mp formal_claim_holds

end HardwareCert
