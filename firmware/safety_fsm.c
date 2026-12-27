#include "controller.h"

int32_t lact_clamp_i32(int32_t lo, int32_t hi, int32_t x) {
    if (x < lo) {
        return lo;
    }
    if (x > hi) {
        return hi;
    }
    return x;
}

uint32_t lact_detect_faults(const SensorInput *in) {
    uint32_t f = FAULT_NONE;
    if (in->estop_asserted) {
        f |= FAULT_ESTOP;
    }
    if (in->current_ma >= LACT_I_TRIP_MA) {
        f |= FAULT_OVERCURRENT;
    }
    if (in->temp_dc >= LACT_T_TRIP_DC) {
        f |= FAULT_OVERTEMP;
    }
    if (in->v_supply_mv < LACT_V_MIN_MV) {
        f |= FAULT_UNDERVOLT;
    }
    if (in->v_supply_mv > LACT_V_MAX_MV) {
        f |= FAULT_OVERVOLT;
    }
    if (in->endstop_min_hit || in->endstop_max_hit) {
        f |= FAULT_ENDSTOP;
    }
    if (in->watchdog_ticks >= LACT_WATCHDOG_MAX_TICKS) {
        f |= FAULT_WATCHDOG;
    }
    if (in->sensor_stuck_ticks >= LACT_STUCK_MAX_TICKS) {
        f |= FAULT_SENSOR_STUCK;
    }
    return f;
}

int32_t lact_thermal_step(int32_t temp_dc, int32_t pwm) {
    int32_t p = lact_clamp_i32(-LACT_PWM_MAX, LACT_PWM_MAX, pwm);
    int32_t heat = (p * p) / LACT_HEAT_DIV;
    int32_t cool = 0;
    if (temp_dc > LACT_T_AMBIENT_DC) {
        cool = (temp_dc - LACT_T_AMBIENT_DC + (LACT_COOL_DIV - 1)) / LACT_COOL_DIV;
    }
    int32_t next_t = temp_dc + heat - cool;
    if (next_t < LACT_T_AMBIENT_DC) {
        next_t = LACT_T_AMBIENT_DC;
    }
    return next_t;
}
