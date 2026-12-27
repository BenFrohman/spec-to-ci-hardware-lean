import HardwareCert.Spec
import HardwareCert.CadClearance
import HardwareCert.ElectricalBudget
import HardwareCert.SafetyFSM
import HardwareCert.ControlBounds
import HardwareCert.Semantics

-- Spec (2)
#print axioms HardwareCert.hasActiveFault_iff_mask_ne_zero
#print axioms HardwareCert.estop_implies_hasActiveFault

-- CadClearance (10)
#print axioms HardwareCert.cad_axial_cavity_fit_nominal
#print axioms HardwareCert.cad_axial_clearance_ge_four
#print axioms HardwareCert.cad_wall_thickness_sufficient
#print axioms HardwareCert.cad_housing_length_exact
#print axioms HardwareCert.cad_flange_bcd_clearance
#print axioms HardwareCert.cad_pilot_inside_bcd
#print axioms HardwareCert.cad_thread_engagement_sufficient
#print axioms HardwareCert.cad_heatsink_fin_span_fits
#print axioms HardwareCert.cad_carriage_in_cavity_for_all_pos
#print axioms HardwareCert.cad_all_nominal_invariants

-- ElectricalBudget (11)
#print axioms HardwareCert.elec_voltage_derating_margin
#print axioms HardwareCert.elec_current_derating_margin
#print axioms HardwareCert.elec_shunt_power_at_trip_exact
#print axioms HardwareCert.elec_shunt_power_derating_margin
#print axioms HardwareCert.elec_adc_voltage_no_saturation
#print axioms HardwareCert.elec_adc_scaling_no_int32_overflow
#print axioms HardwareCert.elec_deadtime_sufficient
#print axioms HardwareCert.elec_voltage_window_ordered
#print axioms HardwareCert.elec_thermal_thresholds_ordered
#print axioms HardwareCert.elec_steady_state_thermal_margin
#print axioms HardwareCert.elec_unscaled_shunt_adc_product_exceeds_int32

-- SafetyFSM (15)
#print axioms HardwareCert.fsm_estop_dominance
#print axioms HardwareCert.fsm_active_fault_latches
#print axioms HardwareCert.fsm_overcurrent_trips
#print axioms HardwareCert.fsm_overtemp_trips
#print axioms HardwareCert.fsm_voltage_out_of_range_trips
#print axioms HardwareCert.fsm_endstop_hit_trips
#print axioms HardwareCert.fsm_watchdog_or_stuck_trips
#print axioms HardwareCert.fsm_fault_latched_failsafe
#print axioms HardwareCert.fsm_latch_persists_without_reset
#print axioms HardwareCert.fsm_latch_persists_while_hot
#print axioms HardwareCert.fsm_latch_persists_during_cooldown
#print axioms HardwareCert.fsm_clean_recovery_to_ready
#print axioms HardwareCert.fsm_shoot_through_exclusion
#print axioms HardwareCert.fsm_disabled_or_zero_pwm_gates_off
#print axioms HardwareCert.fsm_init_tick_deenergized

-- ControlBounds (12)
#print axioms HardwareCert.clampInt_ge_lo
#print axioms HardwareCert.clampInt_le_hi
#print axioms HardwareCert.pwm_always_bounded
#print axioms HardwareCert.integral_always_bounded
#print axioms HardwareCert.soft_limit_low_blocks_negative_pwm
#print axioms HardwareCert.soft_limit_high_blocks_positive_pwm
#print axioms HardwareCert.thermal_step_ge_ambient
#print axioms HardwareCert.thermal_strict_decay_when_off
#print axioms HardwareCert.thermal_envelope_invariant
#print axioms HardwareCert.multi_step_estop_failsafe
#print axioms HardwareCert.end_to_end_system_soundness
#print axioms HardwareCert.thermal_envelope_strictly_below_abs_max

-- Semantics Lock (3)
#print axioms HardwareCert.intended_correspondence
#print axioms HardwareCert.formal_claim_holds
#print axioms HardwareCert.paper_claim_holds
