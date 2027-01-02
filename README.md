# Spec-to-CI Verified Electro-Mechanical Actuator (`LACT-24V-50`)

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25696094.svg)](https://doi.org/10.5281/zenodo.25696094)

[![Lean 4 CI](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/lean-ci.yml/badge.svg)](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/lean-ci.yml)
[![Truth Gate](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/truth-gate.yml/badge.svg)](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/truth-gate.yml)
[![Hardware & Firmware CI](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/hardware-ci.yml/badge.svg)](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/hardware-ci.yml)
[![Citation check](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/citation-check.yml/badge.svg)](https://github.com/BenFrohman/spec-to-ci-hardware-lean/actions/workflows/citation-check.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

**Author:** Benjamin Stanley Frohman ([ORCID: 0009-0006-7068-3718](https://orcid.org/0009-0006-7068-3718))  
**Toolchain:** `leanprover/lean4:v4.26.0` (zero Mathlib dependency)  
**Zenodo Archive:** [10.5281/zenodo.25696094](https://doi.org/10.5281/zenodo.25696094) (version 1.0.0) · Concept DOI: [10.5281/zenodo.25696093](https://doi.org/10.5281/zenodo.25696093) · Record: [https://zenodo.org/records/25696094](https://zenodo.org/records/25696094)  
**Locked Paper SHA-256 (`paper/main.tex`):** `41f56dfc7f22b9085180090dc4fa5db729284b3494fe63bfe1c90795aa01dea2`

---

## Overview

`spec-to-ci-hardware-lean` is an end-to-end **spec-to-CI verified electro-mechanical hardware repository** for the `LACT-24V-50` 24 V closed-loop precision linear actuator and thermal-protected H-bridge controller. Every artifact is synchronized from a single machine-readable specification (`spec/hardware_spec.json`) and continuously verified across four GitHub Actions workflows:

| Layer | Directory | Verification |
| :--- | :--- | :--- |
| **Single-Source Spec** | `spec/hardware_spec.json` | Canonical mechanical, electrical, thermal, and control parameters |
| **Parametric CAD** | `cad/` (`params.scad`, `enclosure.scad`, `actuator_assembly.scad`) | 21 synced params, 8 geometric clearance invariants, OpenSCAD ASCII STL export |
| **Schematic Netlist & BOM** | `eda/` (`controller.net`, `bom.json`, `pinmap.json`) | 34 components, 29 nets, 0 floating nets (ERC), $\ge 1.5\times$ derating, thermal budget |
| **Embedded C11 Firmware** | `firmware/` (`controller.h`, `safety_fsm.c`, `controller.c`) | Fixed-point PID + 1-tick safety FSM, compiled with `gcc -std=c11 -Wall -Wextra -Werror -O2` |
| **Simulation & Differential Suite** | `sim/`, `tests/` | Step-response tracking (17 µm err < 50 µm deadband), 8 fault-injection scenarios, 1,000 randomized traces verified bit-for-bit against Lean 4 |
| **Pure Lean 4 Formal Core** | `HardwareCert/` (8 modules) | 53 audited theorems (23-conjunct Semantics Lock), 0 `sorry`, standard axioms only, `lean4checker` replay |

---

## Machine-Checked Theorem Summary

All 53 audited theorems in `HardwareCert` depend solely on `{propext, Classical.choice, Quot.sound}` and are replayed externally by `lean4checker`:

1. **Mechanical Clearances (`HardwareCert.CadClearance`, 10 theorems):** Axial cavity fit ($90 < 94\,\mathrm{mm}$, $\ge 4\,\mathrm{mm}$ margin), wall thickness, housing length, NEMA-17-class bolt-circle & pilot-bore clearances, thread engagement, heatsink fin span, and universal carriage containment across $0\text{--}50\,\mathrm{mm}$ travel.
2. **Electrical & Thermal Budget (`HardwareCert.ElectricalBudget`, 10 theorems):** $\ge 1.5\times$ MOSFET voltage/current derating, 1,280 mW shunt dissipation & $\ge 1.5\times$ power derating, ADC non-saturation ($3200 \le 3300\,\mathrm{mV}$) and int32 non-overflow ($13{,}104{,}000 < 2^{31}$), 250 ns dead-time, ordered supply/thermal windows, and steady-state temperature margin ($36.4^{\circ}\mathrm{C} < 85.0^{\circ}\mathrm{C}$).
3. **Safety State Machine (`HardwareCert.SafetyFSM`, 15 theorems):** 1-tick E-stop dominance, 8-channel fault latching, fail-safe outputs in `FAULT_LATCHED`, cooldown-gated latch persistence, clean recovery to `READY`, unconditional H-bridge shoot-through exclusion, disabled/zero-PWM gate shutoff, and de-energized `INIT` tick.
4. **Control & Thermal Envelope (`HardwareCert.ControlBounds`, 11 theorems):** Global PWM clamp `[-1000, 1000]`, anti-windup clamp `[-50000, 50000]`, directional soft-limit blocking, ambient temperature floor, strict cooling when `pwm = 0`, inductive thermal envelope ($T \le 105.0^{\circ}\mathrm{C} < 125.0^{\circ}\mathrm{C}$), multi-step E-stop safety, and end-to-end system soundness.
5. **Semantics Lock (`HardwareCert.Semantics`, 3 theorems):** Non-vacuous 23-conjunct equivalence `intended_correspondence : formal_claim ↔ paper_claim` locked to `paper/main.tex`.

---

## Reproducing All Checks Locally

```bash
# 1. Lean 4 build, Truth Gate, axiom audit, and lean4checker replay
bash scripts/verify-lock.sh
lake exe lean4checker HardwareCert HardwareCert.Spec HardwareCert.CadClearance HardwareCert.ElectricalBudget HardwareCert.SafetyFSM HardwareCert.ControlBounds HardwareCert.Semantics HardwareCert.VerifyAxioms

# 2. CAD, EDA, C11 firmware, fault injection, and 1,000-trace differential suite
python3 scripts/verify_cad.py
python3 scripts/verify_eda.py
gcc -std=c11 -Wall -Wextra -Werror -O2 firmware/safety_fsm.c firmware/controller.c sim/test_harness.c -o sim/test_harness
./sim/test_harness
pytest -v tests/test_hardware_ci.py

# 3. Citation metadata & bibliography checks
cffconvert --validate
python3 scripts/citation_check.py --check
```

---

## Citation

If you use this work, please cite it using `CITATION.cff` or the BibTeX entry below (Zenodo DOI: [`10.5281/zenodo.25696094`](https://doi.org/10.5281/zenodo.25696094); Concept DOI: `10.5281/zenodo.25696093`):

```bibtex
@software{frohman2026_spec_to_ci_hardware_lean,
  author       = {Frohman, Benjamin Stanley},
  title        = {{Spec-to-CI Verified Electro-Mechanical Actuator: Parametric CAD, Schematic Netlist, Embedded C Firmware, and Machine-Checked Safety Proofs in Lean 4}},
  year         = {2026},
  month        = dec,
  version      = {1.0.0},
  publisher    = {Zenodo},
  doi          = {10.5281/zenodo.25696094},
  url          = {https://github.com/BenFrohman/spec-to-ci-hardware-lean}
}
```

## License

Licensed under the [Apache License, Version 2.0](LICENSE). See [NOTICE](NOTICE) and [SECURITY.md](SECURITY.md).
