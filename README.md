# RISC-V Edge-AI Processor ASIC Project

A custom RISC-V processor integrating a SIMD MAC accelerator,
L1 data cache, and main-memory subsystem.

## Architecture
See docs/architecture/system_architecture.mmd.

## Functional Verification

| Test suite | Passed | Failed |
|---|---:|---:|
| Full SoC integration | 16 | 0 |
| L1 Data Cache | 19 | 0 |
| SIMD MAC Accelerator | 31 | 0 |

Original simulation result logs are in verification/simulation_results/.

## Synthesis Comparison

| Metric | Run 01 | Run 02 |
|---|---:|---:|
| Total cells | 439009 | 388116 |
| Sequential cells | 134878 | 135042 |
| Combinational cells | 304002 | 253066 |
| Cell area | 1634929.73 | 1539301.95 |
| Critical path slack | -28.38 | +0.71 |
| Setup TNS | -907.64 | 0.00 |
| Setup timing | Violated | Met |
| Hold timing | Violated | Met |

Run 02 is the improved synthesis result. Its reported hold slack
is +0.03.

## Run 02 Power Estimate

Synthesis-estimated total power: approximately 92.3 mW.

Main memory accounts for approximately 96.4% of the reported total.
This is a low-effort synthesis estimate using wire-load models,
not post-layout activity-based power signoff.

## Floorplan V3

- Standard cells: 388108
- Hard macros: 0
- Utilization: 60.06%
- Cell area: approximately 1539301.92

## Placement Status

- Setup slack: +5.67
- Setup TNS: 0
- Setup-violating paths: 0
- Worst hold violation: -0.12
- Hold-violating paths: 134882
- Maximum-capacitance violations: 11983

Setup is met in the reported placement QoR. Hold and maximum
capacitance violations remain unresolved.

## Power Grid Checks

The PG-specific DRC report states that no errors were found.
The final connectivity report contains conflicting unconnected-port
counts. Overall PG connectivity is therefore not claimed as clean.

## Implementation Status

| Stage | Status |
|---|---|
| RTL development | Implemented |
| Functional regression | Recorded suites passed |
| Logic synthesis | Completed |
| Floorplanning | Reports available |
| Power planning | Evidence available; connectivity closure pending |
| Placement | Completed; hold and max-cap violations remain |
| CTS | Not claimed complete |
| Signal routing | Not claimed complete |
| Post-layout STA | Not claimed complete |

## Physical Design Scripts

ICC2 Tcl automation scripts (Synopsys IC Compiler II `U-2022.12-SP3`) are located under `physical_design/scripts/`:

- `00_setup.tcl` — Creates the ICC2 NDM library, reads synthesized Verilog and SDC constraints (`riscv_core_dcache_top`), and saves the initial setup checkpoint.
- `01_floorplan_v3.tcl` — Initializes a 1:1 rectangular core floorplan at 60% target utilization with 50 um core-to-IO offsets.
- `02_powerplan.tcl` — Builds M8/M9 power rings and mesh straps plus M1 standard-cell rails, followed by `check_pg_connectivity` and `check_pg_drc`.
- `07_run_remaining_flow.tcl` — Checkpoint-safe resume driver (`riscv_core_dcache_top_pgnet_fixed`) with unplaced-cell and return-code guards before CTS/routing.
- `08_diagnose_place_setup.tcl` — Extracts `report_scenarios`, `report_clocks`, `report_qor`, and `report_timing` snapshots for placement debug.
- `09_master_remaining_flow.tcl` — Diagnostic master driver enforcing parasitic layer-mapping validation prior to `place_opt`.

*Note: Proprietary foundry PDK decks (`.ndm`, `.tluplus`, `.db`, `.lib`, `.gds`) are excluded from this repository. Update library paths to match your local lab SAED32 environment before running.*

## Tools

- SystemVerilog
- Synopsys VCS
- Synopsys Design Compiler
- Synopsys IC Compiler II
- SAED32 standard-cell libraries

This repository documents the implementation evidence available
at the current project stage. Synthesis and physical-design
results are reported separately.
