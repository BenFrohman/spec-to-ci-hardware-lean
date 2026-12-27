#include "controller.h"

void lact_controller_init(ControllerState *st) {
    st->mode = MODE_INIT;
    st->latched_faults = FAULT_NONE;
    st->integral = 0;
    st->prev_error = 0;
    st->cooldown_ticks = 0;
}

ActuatorOutput lact_controller_step(ControllerState *st, const SensorInput *in) {
    ActuatorOutput out;
    uint32_t active = lact_detect_faults(in);
    out.active_faults = active;

    /* 1. Hardware E-stop and active-fault dominance (1-tick fail-safe) */
    if (in->estop_asserted || active != FAULT_NONE) {
        st->mode = MODE_FAULT_LATCHED;
        st->latched_faults |= active;
        st->integral = 0;
        st->prev_error = 0;
        st->cooldown_ticks = 0;
        out.mode = MODE_FAULT_LATCHED;
        out.latched_faults = st->latched_faults;
        out.pwm = 0;
        out.hbridge_en = false;
        out.high_side_cmd = false;
        out.low_side_cmd = false;
        return out;
    }

    /* 2. Fault-latched persistence and gated cooldown recovery */
    if (st->mode == MODE_FAULT_LATCHED) {
        if (in->reset_req && in->temp_dc <= LACT_T_CLEAR_DC &&
            st->cooldown_ticks >= LACT_COOLDOWN_MIN_TICKS) {
            st->mode = MODE_READY;
            st->latched_faults = FAULT_NONE;
            st->integral = 0;
            st->prev_error = 0;
            st->cooldown_ticks = 0;
        } else {
            if (in->temp_dc <= LACT_T_CLEAR_DC && st->cooldown_ticks < LACT_COOLDOWN_MIN_TICKS) {
                st->cooldown_ticks += 1;
            }
        }
        out.mode = st->mode;
        out.latched_faults = st->latched_faults;
        out.pwm = 0;
        out.hbridge_en = false;
        out.high_side_cmd = false;
        out.low_side_cmd = false;
        return out;
    }

    /* 3. Initialization tick is always de-energized */
    if (st->mode == MODE_INIT) {
        st->mode = MODE_READY;
        st->integral = 0;
        st->prev_error = 0;
        out.mode = MODE_READY;
        out.latched_faults = st->latched_faults;
        out.pwm = 0;
        out.hbridge_en = false;
        out.high_side_cmd = false;
        out.low_side_cmd = false;
        return out;
    }

    /* 4. Ready / Active mode transition */
    if (!in->enable_cmd) {
        st->mode = MODE_READY;
        st->integral = 0;
        st->prev_error = 0;
        out.mode = MODE_READY;
        out.latched_faults = st->latched_faults;
        out.pwm = 0;
        out.hbridge_en = false;
        out.high_side_cmd = false;
        out.low_side_cmd = false;
        return out;
    }

    /* 5. Active closed-loop fixed-point PID with anti-windup and soft limits */
    st->mode = MODE_ACTIVE;
    int32_t clamped_target = lact_clamp_i32(LACT_SOFT_MIN_UM, LACT_SOFT_MAX_UM, in->target_um);
    int32_t err = clamped_target - in->pos_um;
    int32_t next_integral = lact_clamp_i32(-LACT_I_CLAMP, LACT_I_CLAMP, st->integral + err);
    int32_t deriv = err - st->prev_error;

    int32_t raw_pid = (LACT_KP * err + LACT_KI * next_integral + LACT_KD * deriv) / LACT_PID_DIV;
    int32_t pwm = lact_clamp_i32(-LACT_PWM_MAX, LACT_PWM_MAX, raw_pid);

    /* Enforce soft travel limits: never drive outward past soft bounds */
    if (in->pos_um <= LACT_SOFT_MIN_UM && pwm < 0) {
        pwm = 0;
    }
    if (in->pos_um >= LACT_SOFT_MAX_UM && pwm > 0) {
        pwm = 0;
    }

    st->integral = next_integral;
    st->prev_error = err;

    out.mode = MODE_ACTIVE;
    out.latched_faults = st->latched_faults;
    out.pwm = pwm;
    out.hbridge_en = true;
    /* Shoot-through exclusion: high_side_cmd and low_side_cmd are mutually exclusive */
    out.high_side_cmd = (pwm > 0);
    out.low_side_cmd = (pwm < 0);
    return out;
}
