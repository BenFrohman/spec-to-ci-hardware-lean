#!/usr/bin/env python3
"""Verify parametric OpenSCAD CAD synchronization, syntax, clearances, and optional STL export."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def parse_scad_params(path: Path) -> dict[str, int]:
    params: dict[str, int] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(-?\d+)\s*;", line)
        if m:
            params[m.group(1)] = int(m.group(2))
    return params


def check_braces(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    depth = 0
    for ch in text:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth < 0:
                raise ValueError(f"{path}: unmatched closing brace")
    if depth != 0:
        raise ValueError(f"{path}: unbalanced braces (depth={depth})")


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    spec = json.loads((root / "spec/hardware_spec.json").read_text(encoding="utf-8"))
    mech = spec["mechanical"]

    scad_params = parse_scad_params(root / "cad/params.scad")
    for scad_file in ("cad/params.scad", "cad/enclosure.scad", "cad/actuator_assembly.scad"):
        check_braces(root / scad_file)

    for key, val in scad_params.items():
        if key not in mech or mech[key] != val:
            print(f"[FAIL] cad/params.scad mismatch for {key}: scad={val}, spec={mech.get(key)}", file=sys.stderr)
            return 1

    checks = [
        ("axial_cavity_fit", mech["stroke_mm"] + mech["carriage_len_mm"] + 2 * mech["endstop_margin_mm"] < mech["cavity_len_mm"]),
        ("axial_clearance_positive", mech["cavity_len_mm"] - (mech["stroke_mm"] + mech["carriage_len_mm"] + 2 * mech["endstop_margin_mm"]) >= 4),
        ("wall_thickness_min", mech["wall_thickness_mm"] >= mech["min_wall_mm"]),
        ("housing_len_exact", mech["housing_len_mm"] == mech["cavity_len_mm"] + 2 * mech["wall_thickness_mm"]),
        ("flange_bcd_clearance", mech["motor_bcd_mm"] + 2 * mech["bolt_hole_r_mm"] + 2 * mech["min_edge_mm"] <= mech["flange_width_mm"]),
        ("pilot_inside_bcd", 2 * mech["pilot_bore_r_mm"] + 2 * mech["bolt_hole_r_mm"] < mech["motor_bcd_mm"]),
        ("thread_engagement_min", mech["thread_engagement_mm"] >= mech["min_thread_engagement_mm"]),
        ("heatsink_fin_span", mech["fin_count"] * mech["fin_thickness_mm"] + (mech["fin_count"] - 1) * mech["fin_gap_mm"] <= mech["housing_width_mm"] - 2 * mech["wall_thickness_mm"]),
    ]
    for name, ok in checks:
        if not ok:
            print(f"[FAIL] CAD geometric check failed: {name}", file=sys.stderr)
            return 1

    openscad_bin = shutil.which("openscad")
    if openscad_bin:
        with tempfile.TemporaryDirectory() as td:
            stl_out = Path(td) / "actuator_assembly.stl"
            proc = subprocess.run(
                [openscad_bin, "--export-format", "asciistl", "-o", str(stl_out), str(root / "cad/actuator_assembly.scad")],
                capture_output=True,
                text=True,
                check=False,
            )
            if proc.returncode != 0:
                print(f"[FAIL] openscad export failed:\n{proc.stderr}", file=sys.stderr)
                return 1
            stl_text = stl_out.read_text(encoding="utf-8", errors="ignore")
            facets = stl_text.count("facet normal")
            if facets < 100:
                print(f"[FAIL] exported STL has too few facets: {facets}", file=sys.stderr)
                return 1
            print(f"[PASS] OpenSCAD STL export verified ({facets} facets).")
    else:
        print("[INFO] openscad binary not installed locally; parametric & syntax checks verified.")

    print(f"[PASS] CAD verification succeeded ({len(scad_params)} synced params, {len(checks)} clearance invariants).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
