#ifndef LACT_CONTROLLER_H
#define LACT_CONTROLLER_H

#include <stdbool.h>
#include <stdint.h>

/* Synchronized with spec/hardware_spec.json and HardwareCert/Spec.lean */
#define LACT_STROKE_UM            50000
#define LACT_SOFT_MIN_UM           2000
#define LACT_SOFT_MAX_UM          48000
#define LACT_V_MIN_MV             18000
#define LACT_V_MAX_MV             28000
#define LACT_I_TRIP_MA             8000
#define LACT_T_AMBIENT_DC           250
#define LACT_T_CLEAR_DC             650
#define LACT_T_TRIP_DC              850
#define LACT_T_ENVELOPE_DC         1050
#define LACT_T_ABS_MAX_DC          1250
#define LACT_PWM_MAX               1000
#define LACT_KP                       8
#define LACT_KI                       1
#define LACT_KD                       2
#define LACT_PID_DIV               1024
#define LACT_I_CLAMP              50000
#define LACT_COOLDOWN_MIN_TICKS      20
#define LACT_WATCHDOG_MAX_TICKS      10
#define LACT_STUCK_MAX_TICKS         25
#define LACT_HEAT_DIV             50000
#define LACT_COOL_DIV                10

/* Fault bitmask flags */
#define FAULT_NONE          0x00u
#define FAULT_ESTOP         0x01u
#define FAULT_OVERCURRENT   0x02u
#define FAULT_OVERTEMP      0x04u
#define FAULT_UNDERVOLT     0x08u
#define FAULT_OVERVOLT      0x10u
#define FAULT_ENDSTOP       0x20u
#define FAULT_WATCHDOG      0x40u
#define FAULT_SENSOR_STUCK  0x80u

typedef enum {
    MODE_INIT = 0,
    MODE_READY = 1,
    MODE_ACTIVE = 2,
    MODE_FAULT_LATCHED = 3
} FsmMode;

typedef struct {
    int32_t pos_um;
    int32_t target_um;
    int32_t current_ma;
    int32_t temp_dc;
    int32_t v_supply_mv;
    bool estop_asserted;
    bool endstop_min_hit;
    bool endstop_max_hit;
    bool enable_cmd;
    bool reset_req;
    int32_t watchdog_ticks;
    int32_t sensor_stuck_ticks;
} SensorInput;

typedef struct {
    FsmMode mode;
    uint32_t latched_faults;
    int32_t integral;
    int32_t prev_error;
    int32_t cooldown_ticks;
} ControllerState;

typedef struct {
    FsmMode mode;
    uint32_t active_faults;
    uint32_t latched_faults;
    int32_t pwm;
    bool hbridge_en;
    bool high_side_cmd;
    bool low_side_cmd;
} ActuatorOutput;

int32_t lact_clamp_i32(int32_t lo, int32_t hi, int32_t x);
uint32_t lact_detect_faults(const SensorInput *in);
int32_t lact_thermal_step(int32_t temp_dc, int32_t pwm);
void lact_controller_init(ControllerState *st);
ActuatorOutput lact_controller_step(ControllerState *st, const SensorInput *in);

#endif /* LACT_CONTROLLER_H */
