#include "../firmware/controller.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static SensorInput nominal_input(int32_t pos_um, int32_t target_um) {
    SensorInput in;
    in.pos_um = pos_um;
    in.target_um = target_um;
    in.current_ma = 1200;
    in.temp_dc = 300;
    in.v_supply_mv = 24000;
    in.estop_asserted = false;
    in.endstop_min_hit = false;
    in.endstop_max_hit = false;
    in.enable_cmd = true;
    in.reset_req = false;
    in.watchdog_ticks = 0;
    in.sensor_stuck_ticks = 0;
    return in;
}

static int run_step_response_test(void) {
    ControllerState st;
    lact_controller_init(&st);

    int32_t pos_um = 5000;
    int32_t vel_um = 0;
    int32_t temp_dc = LACT_T_AMBIENT_DC;
    int32_t target_um = 35000;

    for (int tick = 0; tick < 1200; ++tick) {
        SensorInput in = nominal_input(pos_um, target_um);
        in.temp_dc = temp_dc;
        in.current_ma = 500 + (abs(vel_um) * 2);
        ActuatorOutput out = lact_controller_step(&st, &in);

        if (out.high_side_cmd && out.low_side_cmd) {
            fprintf(stderr, "FAIL: shoot-through at tick %d\n", tick);
            return 1;
        }
        if (out.pwm < -LACT_PWM_MAX || out.pwm > LACT_PWM_MAX) {
            fprintf(stderr, "FAIL: pwm out of bounds at tick %d: %d\n", tick, out.pwm);
            return 1;
        }

        /* Simple discrete electro-mechanical plant */
        vel_um = (vel_um * 5) / 10 + out.pwm;
        pos_um += vel_um;
        if (pos_um <= 0 || pos_um >= LACT_STROKE_UM) {
            fprintf(stderr, "FAIL: overshot hard mechanical end-stop at tick %d: pos=%d\n", tick, pos_um);
            return 1;
        }
        temp_dc = lact_thermal_step(temp_dc, out.pwm);
        if (temp_dc > LACT_T_ENVELOPE_DC) {
            fprintf(stderr, "FAIL: temperature exceeded envelope: %d\n", temp_dc);
            return 1;
        }
    }

    int32_t final_err = abs(target_um - pos_um);
    if (final_err > 50) {
        fprintf(stderr, "FAIL: final tracking error %d um > 50 um deadband (pos=%d)\n", final_err, pos_um);
        return 1;
    }
    printf("[PASS] step_response: final_pos=%d um (err=%d um), final_temp=%d dC\n", pos_um, final_err, temp_dc);
    return 0;
}

static int check_fault_scenario(const char *name, SensorInput fault_in, uint32_t expected_bit) {
    ControllerState st;
    lact_controller_init(&st);
    SensorInput ok = nominal_input(20000, 30000);
    lact_controller_step(&st, &ok);
    ActuatorOutput active_out = lact_controller_step(&st, &ok);
    if (active_out.mode != MODE_ACTIVE || !active_out.hbridge_en) {
        fprintf(stderr, "FAIL (%s): did not enter ACTIVE\n", name);
        return 1;
    }

    ActuatorOutput out = lact_controller_step(&st, &fault_in);
    if (out.mode != MODE_FAULT_LATCHED || out.pwm != 0 || out.hbridge_en ||
        out.high_side_cmd || out.low_side_cmd || (out.latched_faults & expected_bit) == 0u) {
        fprintf(stderr, "FAIL (%s): fault did not latch fail-safe\n", name);
        return 1;
    }

    fault_in.reset_req = true;
    ActuatorOutput stay = lact_controller_step(&st, &fault_in);
    if (stay.mode != MODE_FAULT_LATCHED || stay.pwm != 0 || stay.hbridge_en) {
        fprintf(stderr, "FAIL (%s): escaped latch while fault active\n", name);
        return 1;
    }

    SensorInput clear_in = nominal_input(20000, 30000);
    clear_in.reset_req = true;
    clear_in.temp_dc = LACT_T_CLEAR_DC;
    for (int k = 0; k < LACT_COOLDOWN_MIN_TICKS; ++k) {
        ActuatorOutput cool_out = lact_controller_step(&st, &clear_in);
        if (cool_out.mode != MODE_FAULT_LATCHED || cool_out.pwm != 0 || cool_out.hbridge_en) {
            fprintf(stderr, "FAIL (%s): escaped latch before cooldown tick %d\n", name, k);
            return 1;
        }
    }

    ActuatorOutput rec = lact_controller_step(&st, &clear_in);
    if (rec.mode != MODE_READY || rec.pwm != 0 || rec.hbridge_en || rec.latched_faults != FAULT_NONE) {
        fprintf(stderr, "FAIL (%s): failed to recover after cooldown\n", name);
        return 1;
    }
    printf("[PASS] fault_injection_%s: latched, blocked premature reset, recovered cleanly\n", name);
    return 0;
}

static int eval_single_step_cli(int argc, char **argv) {
    if (argc != 19) {
        fprintf(stderr, "Usage: %s --eval-step <17 integer args>\n", argv[0]);
        return 2;
    }
    ControllerState st;
    st.mode = (FsmMode)atoi(argv[2]);
    st.latched_faults = (uint32_t)strtoul(argv[3], NULL, 10);
    st.integral = (int32_t)atoi(argv[4]);
    st.prev_error = (int32_t)atoi(argv[5]);
    st.cooldown_ticks = (int32_t)atoi(argv[6]);

    SensorInput in;
    in.pos_um = (int32_t)atoi(argv[7]);
    in.target_um = (int32_t)atoi(argv[8]);
    in.current_ma = (int32_t)atoi(argv[9]);
    in.temp_dc = (int32_t)atoi(argv[10]);
    in.v_supply_mv = (int32_t)atoi(argv[11]);
    in.estop_asserted = atoi(argv[12]) != 0;
    in.endstop_min_hit = atoi(argv[13]) != 0;
    in.endstop_max_hit = atoi(argv[14]) != 0;
    in.enable_cmd = atoi(argv[15]) != 0;
    in.reset_req = atoi(argv[16]) != 0;
    in.watchdog_ticks = (int32_t)atoi(argv[17]);
    in.sensor_stuck_ticks = (int32_t)atoi(argv[18]);

    ActuatorOutput out = lact_controller_step(&st, &in);
    int32_t next_temp = lact_thermal_step(in.temp_dc, out.pwm);
    printf("%d %u %u %d %d %d %d %d %d %d %d\n",
           (int)out.mode, out.active_faults, out.latched_faults, out.pwm,
           out.hbridge_en ? 1 : 0, out.high_side_cmd ? 1 : 0, out.low_side_cmd ? 1 : 0,
           st.integral, st.prev_error, st.cooldown_ticks, next_temp);
    return 0;
}

int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "--eval-step") == 0) {
        return eval_single_step_cli(argc, argv);
    }

    int rc = 0;
    rc |= run_step_response_test();

    SensorInput f;
    f = nominal_input(20000, 30000); f.estop_asserted = true;
    rc |= check_fault_scenario("estop", f, FAULT_ESTOP);

    f = nominal_input(20000, 30000); f.current_ma = LACT_I_TRIP_MA;
    rc |= check_fault_scenario("overcurrent", f, FAULT_OVERCURRENT);

    f = nominal_input(20000, 30000); f.temp_dc = LACT_T_TRIP_DC;
    rc |= check_fault_scenario("overtemp", f, FAULT_OVERTEMP);

    f = nominal_input(20000, 30000); f.v_supply_mv = LACT_V_MIN_MV - 500;
    rc |= check_fault_scenario("undervolt", f, FAULT_UNDERVOLT);

    f = nominal_input(20000, 30000); f.v_supply_mv = LACT_V_MAX_MV + 500;
    rc |= check_fault_scenario("overvolt", f, FAULT_OVERVOLT);

    f = nominal_input(20000, 30000); f.endstop_max_hit = true;
    rc |= check_fault_scenario("endstop", f, FAULT_ENDSTOP);

    f = nominal_input(20000, 30000); f.watchdog_ticks = LACT_WATCHDOG_MAX_TICKS;
    rc |= check_fault_scenario("watchdog", f, FAULT_WATCHDOG);

    f = nominal_input(20000, 30000); f.sensor_stuck_ticks = LACT_STUCK_MAX_TICKS;
    rc |= check_fault_scenario("sensor_stuck", f, FAULT_SENSOR_STUCK);

    if (rc == 0) {
        printf("[PASS] All 9 C11 closed-loop simulation and fault-injection tests passed.\n");
    }
    return rc;
}
