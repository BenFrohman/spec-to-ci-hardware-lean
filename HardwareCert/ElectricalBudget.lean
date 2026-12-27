import HardwareCert.Spec

/-!
# HardwareCert.ElectricalBudget

Machine-checked electrical derating (>= 1.5x), shunt power budget, ADC scaling
non-saturation and int32 non-overflow, dead-time margin, and steady-state thermal budget.
-/

namespace HardwareCert

theorem elec_voltage_derating_margin :
    nominalElec.vMosfetDsMaxMv * nominalElec.deratingDen ≥
      nominalElec.vSupplyMaxMv * nominalElec.deratingNum := by
  decide

theorem elec_current_derating_margin :
    nominalElec.iMosfetContMa * nominalElec.deratingDen ≥
      nominalElec.iTripMa * nominalElec.deratingNum := by
  decide

theorem elec_shunt_power_at_trip_exact :
    (nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000 = 1280 := by
  decide

theorem elec_shunt_power_derating_margin :
    nominalElec.pShuntRatedMw * nominalElec.deratingDen ≥
      ((nominalElec.iTripMa * nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000000) *
        nominalElec.deratingNum := by
  decide

theorem elec_adc_voltage_no_saturation :
    ((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain ≤
      nominalElec.vRail3v3Mv := by
  decide

theorem elec_adc_scaling_no_int32_overflow :
    ((nominalElec.iTripMa * nominalElec.rShuntMohm) / 1000) * nominalElec.shuntAmpGain * nominalElec.adcMax <
      2147483648 := by
  decide

theorem elec_deadtime_sufficient :
    nominalElec.deadtimeNs ≥ nominalElec.minDeadtimeNs := by
  decide

theorem elec_voltage_window_ordered :
    nominalElec.vSupplyMinMv < nominalElec.vSupplyNomMv ∧
    nominalElec.vSupplyNomMv < nominalElec.vSupplyMaxMv ∧
    nominalElec.vSupplyMaxMv < nominalElec.vTvsClampMv ∧
    nominalElec.vTvsClampMv < nominalElec.vMosfetDsMaxMv := by
  decide

theorem elec_thermal_thresholds_ordered :
    nominalElec.tAmbientDc < nominalElec.tClearDc ∧
    nominalElec.tClearDc < nominalElec.tTripDc ∧
    nominalElec.tTripDc < nominalElec.tEnvelopeDc ∧
    nominalElec.tEnvelopeDc < nominalElec.tAbsMaxDc := by
  decide

theorem elec_steady_state_thermal_margin :
    nominalElec.tAmbientDc +
      (nominalElec.maxSteadyPowerMw * nominalElec.heatsinkRthDcPerW) / 1000 <
      nominalElec.tTripDc := by
  decide

theorem elec_unscaled_shunt_adc_product_exceeds_int32 :
    nominalElec.iTripMa * nominalElec.rShuntMohm * nominalElec.shuntAmpGain * nominalElec.adcMax >
      2147483648 := by
  decide

end HardwareCert
