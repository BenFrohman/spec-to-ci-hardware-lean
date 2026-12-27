# Truth Gate (Semantics Lock)

This repository enforces a strict Truth Gate in `HardwareCert/Semantics.lean`, `truth-gate.lock.json`, `scripts/verify_truth_gate.py`, and `.github/workflows/truth-gate.yml`.

## Core Invariants
1. `formal_claim : Prop` aggregates all 20 machine-checked theorem groups proved across `HardwareCert.Spec`, `HardwareCert.CadClearance`, `HardwareCert.ElectricalBudget`, `HardwareCert.SafetyFSM`, and `HardwareCert.ControlBounds`.
2. `paper_claim : Prop` is an independent literal Lean transcription of Theorems 1--4 in `paper/main.tex` (SHA-256: `df92cd360457c7ea12147ba843ad6bb70c489f9db950b1e4a6a5b864013a7c56`; never referencing or aliasing `formal_claim`), carrying the exact paper path and SHA-256 hash.
3. `theorem intended_correspondence : formal_claim ↔ paper_claim` is proved componentwise with non-trivial reasoning (zero `Iff.rfl` or `rfl`).
4. All 51 audited theorems use only the three standard Lean 4 axioms (`propext`, `Classical.choice`, `Quot.sound`), with zero `sorry`, `admit`, `native_decide`, custom axioms, or `True` placeholders.
5. External kernel replay via `lake exe lean4checker` verifies all 8 declared module roots.

## Verification Command
```bash
bash scripts/verify-lock.sh
lake exe lean4checker HardwareCert HardwareCert.Spec HardwareCert.CadClearance HardwareCert.ElectricalBudget HardwareCert.SafetyFSM HardwareCert.ControlBounds HardwareCert.Semantics HardwareCert.VerifyAxioms
```
