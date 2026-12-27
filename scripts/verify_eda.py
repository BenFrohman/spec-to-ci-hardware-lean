#!/usr/bin/env python3
"""Verify schematic netlist ERC, power rails, safety interlocks, BOM derating, and thermal budget."""

from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    spec = json.loads((root / "spec/hardware_spec.json").read_text(encoding="utf-8"))
    elec = spec["electrical"]
    therm = spec["thermal"]
    bom = json.loads((root / "eda/bom.json").read_text(encoding="utf-8"))
    pinmap = json.loads((root / "eda/pinmap.json").read_text(encoding="utf-8"))
    net_lines = (root / "eda/controller.net").read_text(encoding="utf-8").splitlines()

    net_counts: Counter[str] = Counter()
    components: set[str] = set()
    for raw in net_lines:
        line = raw.split(";")[0].strip()
        if not line or line.startswith("*") or line.startswith("."):
            continue
        tokens = line.split()
        if len(tokens) < 4:
            print(f"[FAIL] Malformed netlist line: {raw}", file=sys.stderr)
            return 1
        ref = tokens[0]
        nets = tokens[1:-1]
        components.add(ref)
        for n in nets:
            net_counts[n] += 1

    floating = [n for n, c in net_counts.items() if c < 2]
    if floating:
        print(f"[FAIL] Floating nets detected in ERC: {floating}", file=sys.stderr)
        return 1

    required_nets = [
        "VIN_24V", "V5_REG", "V3V3_MCU", "GND", "ESTOP_N",
        "CS_P", "CS_N", "I_SENSE_ADC", "TEMP_ADC", "VSENSE_ADC",
        "ENDSTOP_MIN", "ENDSTOP_MAX", "WDT_KICK", "WDT_RST_N"
    ]
    missing_nets = [n for n in required_nets if n not in net_counts]
    if missing_nets:
        print(f"[FAIL] Missing required power/safety nets: {missing_nets}", file=sys.stderr)
        return 1

    required_refs = ["D_TVS", "D_FB1", "D_FB2", "R_ESTOP_PD", "R_SHUNT", "R_KEL_P", "R_KEL_N", "U5_CSA", "TH1_NTC", "U6_WDT"]
    missing_refs = [r for r in required_refs if r not in components]
    if missing_refs:
        print(f"[FAIL] Missing required protection/interlock components: {missing_refs}", file=sys.stderr)
        return 1

    for pin, info in pinmap["pins"].items():
        if info["net"] not in net_counts:
            print(f"[FAIL] Pinmap net {info['net']} (pin {pin}) absent from netlist", file=sys.stderr)
            return 1

    total_cost = 0.0
    for item in bom["components"]:
        total_cost += item["qty"] * item["unit_cost_usd"]
        if item["category"] != "TVS":
            if item["v_rated_mv"] * elec["derating_den"] < item["v_applied_mv"] * elec["derating_num"]:
                print(f"[FAIL] Voltage derating < 1.5x on {item['ref']}", file=sys.stderr)
                return 1
        if item["i_rated_ma"] * elec["derating_den"] < item["i_applied_ma"] * elec["derating_num"]:
            print(f"[FAIL] Current derating < 1.5x on {item['ref']}", file=sys.stderr)
            return 1
        if item["p_rated_mw"] * elec["derating_den"] < item["p_applied_mw"] * elec["derating_num"]:
            print(f"[FAIL] Power derating < 1.5x on {item['ref']}", file=sys.stderr)
            return 1

    v_shunt_mv = (elec["i_trip_ma"] * elec["r_shunt_mohm"]) // 1000
    v_adc_mv = v_shunt_mv * elec["shunt_amp_gain"]
    if v_adc_mv > elec["v_rail_3v3_mv"]:
        print(f"[FAIL] Shunt amp saturates ADC: {v_adc_mv} mV > {elec['v_rail_3v3_mv']} mV", file=sys.stderr)
        return 1

    steady_temp_dc = therm["t_ambient_dc"] + (therm["max_steady_power_mw"] * therm["heatsink_rth_dc_per_w"]) // 1000
    if steady_temp_dc >= therm["t_trip_dc"]:
        print(f"[FAIL] Steady-state temp {steady_temp_dc} dC >= trip {therm['t_trip_dc']} dC", file=sys.stderr)
        return 1

    print(
        f"[PASS] EDA verification succeeded ({len(components)} components, {len(net_counts)} nets, "
        f"0 floating, BOM=USD {total_cost:.2f}, V_adc_trip={v_adc_mv}mV, T_steady={steady_temp_dc/10:.1f}C)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
