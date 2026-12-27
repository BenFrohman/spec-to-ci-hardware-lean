/-!
# HardwareCert.Spec

Single-source formal specification for the LACT-24V-50 24V closed-loop linear actuator
and thermal-protected H-bridge controller. All constants and integer transition rules
match `spec/hardware_spec.json`, `cad/params.scad`, `eda/bom.json`, and `firmware/`
bit-for-bit.
-/

namespace HardwareCert

structure CadParams where
  strokeMm : Nat
  leadscrewPitchMm : Nat
  carriageLenMm : Nat
  endstopMarginMm : Nat
  cavityLenMm : Nat
  wallThicknessMm : Nat
  minWallMm : Nat
  housingLenMm : Nat
  housingWidthMm : Nat
  housingHeightMm : Nat
  motorBcdMm : Nat
  boltHoleRMm : Nat
  minEdgeMm : Nat
  pilotBoreRMm : Nat
  flangeWidthMm : Nat
  threadEngagementMm : Nat
  minThreadEngagementMm : Nat
  finCount : Nat
  finThicknessMm : Nat
  finGapMm : Nat
  finHeightMm : Nat
  deriving Repr, DecidableEq

def nominalCad : CadParams :=
  { strokeMm := 50
    leadscrewPitchMm := 4
    carriageLenMm := 30
    endstopMarginMm := 5
    cavityLenMm := 94
    wallThicknessMm := 4
    minWallMm := 3
    housingLenMm := 102
    housingWidthMm := 64
    housingHeightMm := 52
    motorBcdMm := 44
    boltHoleRMm := 2
    minEdgeMm := 3
    pilotBoreRMm := 11
    flangeWidthMm := 56
    threadEngagementMm := 6
    minThreadEngagementMm := 4
    finCount := 7
    finThicknessMm := 2
    finGapMm := 4
    finHeightMm := 12 }

structure ElecParams where
  vSupplyNomMv : Nat
  vSupplyMinMv : Nat
  vSupplyMaxMv : Nat
  vTvsClampMv : Nat
  vMosfetDsMaxMv : Nat
  vRail5vMv : Nat
  vRail3v3Mv : Nat
  iNomMa : Nat
  iTripMa : Nat
  iMosfetContMa : Nat
  rDsOnMohm : Nat
  rShuntMohm : Nat
  pShuntRatedMw : Nat
  shuntAmpGain : Nat
  adcMax : Nat
  deadtimeNs : Nat
  minDeadtimeNs : Nat
  deratingNum : Nat
  deratingDen : Nat
  tAmbientDc : Nat
  tClearDc : Nat
  tTripDc : Nat
  tEnvelopeDc : Nat
  tAbsMaxDc : Nat
  heatsinkRthDcPerW : Nat
  maxSteadyPowerMw : Nat
  deriving Repr, DecidableEq

def nominalElec : ElecParams :=
  { vSupplyNomMv := 24000
    vSupplyMinMv := 18000
    vSupplyMaxMv := 28000
    vTvsClampMv := 33000
    vMosfetDsMaxMv := 60000
    vRail5vMv := 5000
    vRail3v3Mv := 3300
    iNomMa := 5000
    iTripMa := 8000
    iMosfetContMa := 15000
    rDsOnMohm := 12
    rShuntMohm := 20
    pShuntRatedMw := 3000
    shuntAmpGain := 20
    adcMax := 4095
    deadtimeNs := 250
    minDeadtimeNs := 100
    deratingNum := 3
    deratingDen := 2
    tAmbientDc := 250
    tClearDc := 650
    tTripDc := 850
    tEnvelopeDc := 1050
    tAbsMaxDc := 1250
    heatsinkRthDcPerW := 60
    maxSteadyPowerMw := 1900 }

-- Control & safety thresholds synchronized with firmware/controller.h
def softMinUm : Int := 2000
def softMaxUm : Int := 48000
def vMinMv : Int := 18000
def vMaxMv : Int := 28000
def iTripMa : Int := 8000
def tAmbientDc : Int := 250
def tClearDc : Int := 650
def tTripDc : Int := 850
def tEnvelopeDc : Int := 1050
def tAbsMaxDc : Int := 1250
def pwmMax : Int := 1000
def pidKp : Int := 8
def pidKi : Int := 1
def pidKd : Int := 2
def pidDiv : Int := 1024
def iClamp : Int := 50000
def cooldownMinTicks : Int := 20
def watchdogMaxTicks : Int := 10
def stuckMaxTicks : Int := 25
def heatDiv : Int := 50000
def coolDiv : Int := 10

inductive FsmMode where
  | init
  | ready
  | active
  | faultLatched
  deriving Repr, DecidableEq

structure SensorInput where
  posUm : Int
  targetUm : Int
  currentMa : Int
  tempDc : Int
  vSupplyMv : Int
  estopAsserted : Bool
  endstopMinHit : Bool
  endstopMaxHit : Bool
  enableCmd : Bool
  resetReq : Bool
  watchdogTicks : Int
  sensorStuckTicks : Int
  deriving Repr, DecidableEq

structure ControllerState where
  mode : FsmMode
  latchedFaults : Nat
  integral : Int
  prevError : Int
  cooldownTicks : Int
  deriving Repr, DecidableEq

structure ActuatorOutput where
  mode : FsmMode
  activeFaults : Nat
  latchedFaults : Nat
  pwm : Int
  hbridgeEn : Bool
  highSideCmd : Bool
  lowSideCmd : Bool
  deriving Repr, DecidableEq

def clampInt (lo hi x : Int) : Int :=
  if x < lo then lo else if x > hi then hi else x

def detectFaultMask (inp : SensorInput) : Nat :=
  (if inp.estopAsserted then 1 else 0) +
  (if inp.currentMa ≥ iTripMa then 2 else 0) +
  (if inp.tempDc ≥ tTripDc then 4 else 0) +
  (if inp.vSupplyMv < vMinMv then 8 else 0) +
  (if inp.vSupplyMv > vMaxMv then 16 else 0) +
  (if inp.endstopMinHit || inp.endstopMaxHit then 32 else 0) +
  (if inp.watchdogTicks ≥ watchdogMaxTicks then 64 else 0) +
  (if inp.sensorStuckTicks ≥ stuckMaxTicks then 128 else 0)

def hasActiveFault (inp : SensorInput) : Bool :=
  decide (detectFaultMask inp ≠ 0)

def thermalStep (tempDc pwm : Int) : Int :=
  let p := clampInt (-pwmMax) pwmMax pwm
  let heat := (p * p) / heatDiv
  let cool := if tempDc > tAmbientDc then (tempDc - tAmbientDc + (coolDiv - 1)) / coolDiv else 0
  let nextT := tempDc + heat - cool
  if nextT < tAmbientDc then tAmbientDc else nextT

def computeActivePwm (st : ControllerState) (inp : SensorInput) : Int :=
  let clampedTarget := clampInt softMinUm softMaxUm inp.targetUm
  let err := clampedTarget - inp.posUm
  let nInt := clampInt (-iClamp) iClamp (st.integral + err)
  let deriv := err - st.prevError
  let rawPid := Int.tdiv (pidKp * err + pidKi * nInt + pidKd * deriv) pidDiv
  let pwm0 := clampInt (-pwmMax) pwmMax rawPid
  let pwm1 := if inp.posUm ≤ softMinUm && pwm0 < 0 then 0 else pwm0
  if inp.posUm ≥ softMaxUm && pwm1 > 0 then 0 else pwm1

def controllerStep (st : ControllerState) (inp : SensorInput) : ControllerState × ActuatorOutput :=
  let active := detectFaultMask inp
  if inp.estopAsserted || active ≠ 0 then
    let nLatched := st.latchedFaults ||| active
    let nSt : ControllerState :=
      { mode := .faultLatched
        latchedFaults := nLatched
        integral := 0
        prevError := 0
        cooldownTicks := 0 }
    let out : ActuatorOutput :=
      { mode := .faultLatched
        activeFaults := active
        latchedFaults := nLatched
        pwm := 0
        hbridgeEn := false
        highSideCmd := false
        lowSideCmd := false }
    (nSt, out)
  else
    match st.mode with
    | .faultLatched =>
      if inp.resetReq && decide (inp.tempDc ≤ tClearDc) && decide (st.cooldownTicks ≥ cooldownMinTicks) then
        let nSt : ControllerState :=
          { mode := .ready
            latchedFaults := 0
            integral := 0
            prevError := 0
            cooldownTicks := 0 }
        let out : ActuatorOutput :=
          { mode := .ready
            activeFaults := active
            latchedFaults := 0
            pwm := 0
            hbridgeEn := false
            highSideCmd := false
            lowSideCmd := false }
        (nSt, out)
      else
        let nCd :=
          if inp.tempDc ≤ tClearDc && st.cooldownTicks < cooldownMinTicks then
            st.cooldownTicks + 1
          else
            st.cooldownTicks
        let nSt : ControllerState := { st with cooldownTicks := nCd }
        let out : ActuatorOutput :=
          { mode := .faultLatched
            activeFaults := active
            latchedFaults := st.latchedFaults
            pwm := 0
            hbridgeEn := false
            highSideCmd := false
            lowSideCmd := false }
        (nSt, out)
    | .init =>
      let nSt : ControllerState :=
        { mode := .ready
          latchedFaults := st.latchedFaults
          integral := 0
          prevError := 0
          cooldownTicks := st.cooldownTicks }
      let out : ActuatorOutput :=
        { mode := .ready
          activeFaults := active
          latchedFaults := st.latchedFaults
          pwm := 0
          hbridgeEn := false
          highSideCmd := false
          lowSideCmd := false }
      (nSt, out)
    | .ready | .active =>
      if !inp.enableCmd then
        let nSt : ControllerState :=
          { mode := .ready
            latchedFaults := st.latchedFaults
            integral := 0
            prevError := 0
            cooldownTicks := st.cooldownTicks }
        let out : ActuatorOutput :=
          { mode := .ready
            activeFaults := active
            latchedFaults := st.latchedFaults
            pwm := 0
            hbridgeEn := false
            highSideCmd := false
            lowSideCmd := false }
        (nSt, out)
      else
        let clampedTarget := clampInt softMinUm softMaxUm inp.targetUm
        let err := clampedTarget - inp.posUm
        let nInt := clampInt (-iClamp) iClamp (st.integral + err)
        let pwm := computeActivePwm st inp
        let nSt : ControllerState :=
          { mode := .active
            latchedFaults := st.latchedFaults
            integral := nInt
            prevError := err
            cooldownTicks := st.cooldownTicks }
        let out : ActuatorOutput :=
          { mode := .active
            activeFaults := active
            latchedFaults := st.latchedFaults
            pwm := pwm
            hbridgeEn := true
            highSideCmd := decide (pwm > 0)
            lowSideCmd := decide (pwm < 0) }
        (nSt, out)

def runSteps (n : Nat) (st : ControllerState) (inputs : Nat → SensorInput) : ControllerState :=
  match n with
  | 0 => st
  | k + 1 => (controllerStep (runSteps k st inputs) (inputs k)).1

theorem hasActiveFault_iff_mask_ne_zero (inp : SensorInput) :
    hasActiveFault inp = true ↔ detectFaultMask inp ≠ 0 := by
  simp [hasActiveFault]

theorem estop_implies_hasActiveFault (inp : SensorInput) (h : inp.estopAsserted = true) :
    hasActiveFault inp = true := by
  simp only [hasActiveFault, detectFaultMask, h, ↓reduceIte, decide_eq_true_eq]
  omega

end HardwareCert
