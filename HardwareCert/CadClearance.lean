import HardwareCert.Spec

/-!
# HardwareCert.CadClearance

Machine-checked geometric clearance, non-interference, wall-thickness, bolt-circle,
fastener engagement, and heatsink fin-span theorems for the LACT-24V-50 CAD assembly.
-/

namespace HardwareCert

theorem cad_axial_cavity_fit_nominal :
    nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm <
      nominalCad.cavityLenMm := by
  decide

theorem cad_axial_clearance_ge_four :
    nominalCad.cavityLenMm -
      (nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm) ≥ 4 := by
  decide

theorem cad_wall_thickness_sufficient :
    nominalCad.wallThicknessMm ≥ nominalCad.minWallMm := by
  decide

theorem cad_housing_length_exact :
    nominalCad.housingLenMm = nominalCad.cavityLenMm + 2 * nominalCad.wallThicknessMm := by
  decide

theorem cad_flange_bcd_clearance :
    nominalCad.motorBcdMm + 2 * nominalCad.boltHoleRMm + 2 * nominalCad.minEdgeMm ≤
      nominalCad.flangeWidthMm := by
  decide

theorem cad_pilot_inside_bcd :
    2 * nominalCad.pilotBoreRMm + 2 * nominalCad.boltHoleRMm < nominalCad.motorBcdMm := by
  decide

theorem cad_thread_engagement_sufficient :
    nominalCad.threadEngagementMm ≥ nominalCad.minThreadEngagementMm := by
  decide

theorem cad_heatsink_fin_span_fits :
    nominalCad.finCount * nominalCad.finThicknessMm +
      (nominalCad.finCount - 1) * nominalCad.finGapMm ≤
      nominalCad.housingWidthMm - 2 * nominalCad.wallThicknessMm := by
  decide

theorem cad_carriage_in_cavity_for_all_pos (posMm : Nat) (hpos : posMm ≤ nominalCad.strokeMm) :
    nominalCad.wallThicknessMm + nominalCad.endstopMarginMm + posMm + nominalCad.carriageLenMm ≤
      nominalCad.wallThicknessMm + nominalCad.cavityLenMm - nominalCad.endstopMarginMm := by
  simp only [nominalCad] at hpos ⊢
  omega

theorem cad_all_nominal_invariants :
    (nominalCad.strokeMm + nominalCad.carriageLenMm + 2 * nominalCad.endstopMarginMm <
      nominalCad.cavityLenMm) ∧
    (nominalCad.wallThicknessMm ≥ nominalCad.minWallMm) ∧
    (nominalCad.housingLenMm = nominalCad.cavityLenMm + 2 * nominalCad.wallThicknessMm) ∧
    (nominalCad.motorBcdMm + 2 * nominalCad.boltHoleRMm + 2 * nominalCad.minEdgeMm ≤
      nominalCad.flangeWidthMm) ∧
    (2 * nominalCad.pilotBoreRMm + 2 * nominalCad.boltHoleRMm < nominalCad.motorBcdMm) ∧
    (nominalCad.threadEngagementMm ≥ nominalCad.minThreadEngagementMm) ∧
    (nominalCad.finCount * nominalCad.finThicknessMm +
      (nominalCad.finCount - 1) * nominalCad.finGapMm ≤
      nominalCad.housingWidthMm - 2 * nominalCad.wallThicknessMm) := by
  exact ⟨cad_axial_cavity_fit_nominal, cad_wall_thickness_sufficient, cad_housing_length_exact,
    cad_flange_bcd_clearance, cad_pilot_inside_bcd, cad_thread_engagement_sufficient,
    cad_heatsink_fin_span_fits⟩

end HardwareCert
