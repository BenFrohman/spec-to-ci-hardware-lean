"""Automated Hardware, EDA, Firmware, and Differential Lean-Model CI Suite."""

from __future__ import annotations

import random
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HARNESS = ROOT / "sim" / "test_harness"

SOFT_MIN_UM = 2000
SOFT_MAX_UM = 48000
V_MIN_MV = 18000
V_MAX_MV = 28000
I_TRIP_MA = 8000
T_AMBIENT_DC = 250
T_CLEAR_DC = 650
T_TRIP_DC = 850
PWM_MAX = 1000
KP, KI, KD, PID_DIV = 8, 1, 2, 1024
I_CLAMP = 50000
COOLDOWN_MIN = 20
WDT_MAX = 10
STUCK_MAX = 25
HEAT_DIV = 50000
COOL_DIV = 10

MODE_INIT, MODE_READY, MODE_ACTIVE, MODE_FAULT_LATCHED = 0, 1, 2, 3


def tdiv(a: int, b: int) -> int:
    q = abs(a) // abs(b)
    return -q if (a < 0) ^ (b < 0) else q


def clamp(lo: int, hi: int, x: int) -> int:
    return lo if x < lo else (hi if x > hi else x)


def model_thermal_step(temp_dc: int, pwm: int) -> int:
    p = clamp(-PWM_MAX, PWM_MAX, pwm)
    heat = (p * p) // HEAT_DIV
    cool = (temp_dc - T_AMBIENT_DC + (COOL_DIV - 1)) // COOL_DIV if temp_dc > T_AMBIENT_DC else 0
    nxt = temp_dc + heat - cool
    return T_AMBIENT_DC if nxt < T_AMBIENT_DC else nxt


def model_step(st: tuple[int, int, int, int, int], inp: tuple[int, ...]) -> tuple[int, ...]:
    mode, latched, integral, prev_err, cooldown = st
    pos, target, curr, temp, v_mv, estop, es_min, es_max, en, rst, wdt, stuck = inp

    active = 0
    if estop:
        active |= 0x01
    if curr >= I_TRIP_MA:
        active |= 0x02
    if temp >= T_TRIP_DC:
        active |= 0x04
    if v_mv < V_MIN_MV:
        active |= 0x08
    if v_mv > V_MAX_MV:
        active |= 0x10
    if es_min or es_max:
        active |= 0x20
    if wdt >= WDT_MAX:
        active |= 0x40
    if stuck >= STUCK_MAX:
        active |= 0x80

    if estop or active != 0:
        n_latched = latched | active
        return (MODE_FAULT_LATCHED, active, n_latched, 0, 0, 0, 0, 0, 0, 0, model_thermal_step(temp, 0))

    if mode == MODE_FAULT_LATCHED:
        if rst and temp <= T_CLEAR_DC and cooldown >= COOLDOWN_MIN:
            return (MODE_READY, active, 0, 0, 0, 0, 0, 0, 0, 0, model_thermal_step(temp, 0))
        n_cd = cooldown + 1 if (temp <= T_CLEAR_DC and cooldown < COOLDOWN_MIN) else cooldown
        return (MODE_FAULT_LATCHED, active, latched, 0, 0, 0, 0, integral, prev_err, n_cd, model_thermal_step(temp, 0))

    if mode == MODE_INIT:
        return (MODE_READY, active, latched, 0, 0, 0, 0, 0, 0, cooldown, model_thermal_step(temp, 0))

    if not en:
        return (MODE_READY, active, latched, 0, 0, 0, 0, 0, 0, cooldown, model_thermal_step(temp, 0))

    clamped_target = clamp(SOFT_MIN_UM, SOFT_MAX_UM, target)
    err = clamped_target - pos
    n_int = clamp(-I_CLAMP, I_CLAMP, integral + err)
    deriv = err - prev_err
    raw_pid = tdiv(KP * err + KI * n_int + KD * deriv, PID_DIV)
    pwm = clamp(-PWM_MAX, PWM_MAX, raw_pid)
    if pos <= SOFT_MIN_UM and pwm < 0:
        pwm = 0
    if pos >= SOFT_MAX_UM and pwm > 0:
        pwm = 0
    hs = 1 if pwm > 0 else 0
    ls = 1 if pwm < 0 else 0
    return (MODE_ACTIVE, active, latched, pwm, 1, hs, ls, n_int, err, cooldown, model_thermal_step(temp, pwm))


def test_cad_verification() -> None:
    proc = subprocess.run([sys.executable, str(ROOT / "scripts/verify_cad.py")], capture_output=True, text=True)
    assert proc.returncode == 0, proc.stderr


def test_eda_verification() -> None:
    proc = subprocess.run([sys.executable, str(ROOT / "scripts/verify_eda.py")], capture_output=True, text=True)
    assert proc.returncode == 0, proc.stderr


def test_c11_closed_loop_and_fault_injection() -> None:
    assert HARNESS.exists(), "Compile sim/test_harness before running pytest"
    proc = subprocess.run([str(HARNESS)], capture_output=True, text=True)
    assert proc.returncode == 0, f"{proc.stdout}\n{proc.stderr}"


def test_differential_1000_random_traces_match_c11_bit_for_bit() -> None:
    """Verify 1,000 randomized state-transition & control steps match C11 firmware bit-for-bit."""
    rng = random.Random(20261227)
    for _ in range(1000):
        st = (
            rng.choice([MODE_INIT, MODE_READY, MODE_ACTIVE, MODE_FAULT_LATCHED]),
            rng.randint(0, 255),
            rng.randint(-I_CLAMP, I_CLAMP),
            rng.randint(-50000, 50000),
            rng.randint(0, COOLDOWN_MIN + 5),
        )
        inp = (
            rng.randint(0, 50000),
            rng.randint(0, 50000),
            rng.randint(0, 10000),
            rng.randint(250, 950),
            rng.randint(16000, 30000),
            rng.choice([0, 0, 0, 1]),
            rng.choice([0, 0, 0, 0, 1]),
            rng.choice([0, 0, 0, 0, 1]),
            rng.choice([0, 1]),
            rng.choice([0, 1]),
            rng.randint(0, 12),
            rng.randint(0, 28),
        )
        expected = model_step(st, inp)
        args = [str(HARNESS), "--eval-step", *[str(x) for x in (*st, *inp)]]
        proc = subprocess.run(args, capture_output=True, text=True, check=True)
        actual = tuple(int(tok) for tok in proc.stdout.strip().split())
        assert actual == expected, f"Mismatch on st={st}, inp={inp}: C={actual} vs Model={expected}"
        mode_out, _af, _lf, pwm_out, hb_en, hs, ls, n_int, _pe, _cd, _nt = actual
        assert not (hs == 1 and ls == 1), "Shoot-through violation!"
        assert -PWM_MAX <= pwm_out <= PWM_MAX
        assert -I_CLAMP <= n_int <= I_CLAMP
        if mode_out == MODE_FAULT_LATCHED:
            assert pwm_out == 0 and hb_en == 0 and hs == 0 and ls == 0
