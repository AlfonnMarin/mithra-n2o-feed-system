# N2O Feed System Simulator — PARANOX Mk-1

[![CI](https://github.com/AlfonnMarin/mithra-n2o-feed-system/actions/workflows/ci.yml/badge.svg)](https://github.com/AlfonnMarin/mithra-n2o-feed-system/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![MATLAB R2018b+](https://img.shields.io/badge/MATLAB-R2018b%2B-orange.svg)

*[Versión en español](README.es.md)*

MATLAB and Simulink tool to analyse and size the self-pressurised nitrous oxide feed system of the PARANOX Mk-1 hybrid rocket test bench (LEEM, ETSIAE-UPM). It simulates the discharge of the 50 L run tank, the pressure losses across the ground support equipment (GSE) valves and lines, the mass flow through the injector plate (Dyer model) and the oxidiser state at the injector exit, which feeds the combustion analysis in NASA CEA.

| | |
|---|---|
| **Author** | Alfonso Marín-Herlinger Requena — Systems engineer, Mithra project |
| **Version** | 3.2.1 ([changelog](CHANGELOG.md)) |
| **Entry point** | `FS_Master.m` |
| **Requirements** | MATLAB R2018b or later · Simulink (optional) |
| **Scope** | Preliminary sizing and analysis; results not yet validated against tests |

**At a glance**

- Coupled 0D/1D model: two-phase saturated tank (mass, volume and energy balances), quasi-steady line with choked-flow limits (IEC 60534), Dyer SPI/HEM injector model.
- Full test sequence: line pressurisation, bleed, burn, shutdown, venting and N2 purge.
- Equivalent Simulink model generated from the same block functions and verified against the MATLAB solver to round-off level.
- Injector orifice-count sweep, tank fill check and an interactive parameter editor.
- Automated regression tests (16) running with MATLAB and Simulink on GitHub Actions.

## Contents

1. [What it does](#1-what-it-does)
2. [System schematic](#2-system-schematic)
3. [Requirements](#3-requirements)
4. [Quick start](#4-quick-start)
5. [Parameter editor](#5-parameter-editor)
6. [Configuration](#6-configuration)
7. [Outputs](#7-outputs)
8. [Reference results](#8-reference-results)
9. [Repository structure](#9-repository-structure)
10. [Tests and continuous integration](#10-tests-and-continuous-integration)
11. [Known limitations](#11-known-limitations)
12. [Authorship and citation](#12-authorship-and-citation)
13. [References](#13-references)

Technical documentation:

- [Physical model and numerical architecture](docs/physical_model.md)
- [Simulink model](docs/simulink_model.md)

---

## 1. What it does

- Simulates a complete test sequence: line pressurisation, bleed, burn, shutdown, venting and N2 purge.
- Integrates the discharge of the saturated two-phase tank (mass, volume and energy balances) to obtain temperature, pressure and internal boiling.
- Computes pressure, density and vapour quality at every line node, with choked-flow limits at the valves.
- Estimates the oxidiser mass flow with the Dyer model (SPI + HEM) and the injector exit state (temperature and quality) as input for CEA.
- Sweeps the number of injector orifices to find the one that meets the target mass flow and checks the ΔP_inj/Pc margin.
- Checks the tank load before simulating, and warns, adjusts or blocks if the tank would be liquid-full.
- Generates an equivalent Simulink model, simulates it and verifies that it matches the MATLAB solver.
- Includes a window to change parameters and recompute everything without editing code.

## 2. System schematic

```
  N2O run tank, 50 L (saturated, liquid draw)
        │
      [TV]    manual tank valve                                 ┐
        │     line 1 (L1)                                       ┘ Segment 1
      [PV-1]  pneumatic isolation valve (NC)                    ┐
      [CV-1]  check valve                                       ┘ Segment 2
        │     line 2 / manifold (L2) ──[SV-2]──► atmosphere      ┐
        │                            ◄──[SV-1]── N2 purge        ┘ Segment 3
      [XV-1]  main run valve (NC)                               ┐
        │     line 3 + flex hose (L3)                           │ Segment 4
      [CV-2]  check valve                                       ┘
        │
  Injector plate (N_orif × d_orif, Cd) ──► Chamber (Pc)
```

SV-2 is normally open (NO): at rest, the manifold is vented to atmosphere.

## 3. Requirements

- MATLAB R2018b or later (uses `uifigure`/`uialert`, `xline`/`yline`/`sgtitle`, `isfile`/`isfolder`).
- Simulink, only if `BUILD_SIMULINK = true`.
- No additional toolboxes.
- The computational core (without GUI, plots or Simulink) also runs in GNU Octave 8 or later.

## 4. Quick start

1. Clone the repository:

   ```bash
   git clone https://github.com/AlfonnMarin/mithra-n2o-feed-system.git
   ```

2. Open `FS_Master.m` in MATLAB and run it (Run or F5). There is no need to change the *Current Folder* or the path: the script calls `fs_setup`, which adds the project folders and creates `build/`.
3. The console reports progress in five steps:
   1. `FS` structure and N2O thermodynamic table.
   2. Build of `build/FS_Simulink.slx`.
   3. Full sequence and tank blowdown transient.
   4. Orifice-count sweep.
   5. Simulation of the `.slx` with `sim()` and comparison with MATLAB.
4. Use the *Editor de Parametros* window to change values and press **Aplicar Parametros y Recalcular Simulacion y Graficas** (apply and recompute).

Run options, in section 1 of `FS_Master.m`:

| Variable | Default | Effect |
|---|---|---|
| `BUILD_SIMULINK` | `true` | Builds, simulates and compares `build/FS_Simulink.slx`. Set it to `false` without Simulink or to iterate faster. |
| `OPEN_PARAM_GUI` | `true` | Opens the parameter editor at the end. |

### Using it from code

The pipeline can also be called as a function, for example for parametric studies:

```matlab
fs_setup();
CFG = fs_default_config();
CFG.Inj.N_orif = 15;
out = run_complete_pipeline(CFG, false, struct('plot', false, 'to_workspace', false));
out.summary.mdot_nom      % mean mass flow during the burn [kg/s]
```

`out` contains `FS`, `Sim50`, `Burn50`, `Sw` (sweep), `Cmp` (Simulink comparison) and `summary` with the quantities of section 8.

## 5. Parameter editor

Editable without touching the code:

| Group | Fields |
|---|---|
| Tank | Load `m_tot` (presets 35.0 / 37.5 / 38.0 kg), initial temperature T0, internal volume |
| Lines | L1, L2, L3 |
| Valves | Cv of TV, PV-1, XV-1, CV-1, CV-2, SV-2 and SV-1; FL; *line flashing (b)* checkbox |
| Injector | Number of orifices, diameter [mm], Cd |
| Sequence | `t_PV1_on`, `t_XV1_on`; *update and simulate .slx* checkbox |

Changes are applied to the current `CFG` in the workspace. Parameters not shown in the window are edited in section 1 of `FS_Master.m`. If the load is invalid, the window shows the warning in a dialog and, if the load was adjusted, updates the mass field. Recomputing only redraws the result figures; the window stays open.

## 6. Configuration

All parameters live in the `CFG` structure, the single source of truth: the rest of the code reads them through the derived `FS` structure (`src/core/build_fs_struct.m`).

- Defaults are in `config/fs_default_config.m`.
- For a specific case, do not edit that file: override the fields you need in section 1 of `FS_Master.m` (after `CFG = fs_default_config();`).

| Group | Contents |
|---|---|
| `CFG.Tank` | Volume, initial temperature, load and fill control |
| `CFG.Line` | Tube diameter and wall thickness; length and friction factor of each segment |
| `CFG.Valves` | Cv of the seven valves, actuation time, FL, gas choked-flow limit |
| `CFG.Inj` | Cd, number and diameter of orifices |
| `CFG.Sweep` | Target mass flow and orifice range of the sweep |
| `CFG.Chamber` | Nominal Pc, ambient pressure, Pc rise and decay delays |
| `CFG.Purge` | Regulated pressure, temperature and gas constant of the purge gas (N2) |
| `CFG.Seq` | Sequence timings and integration step `dt` |
| `CFG.Model` | Line hypothesis (`line_flashing`) |
| `CFG.Num` | Numerical parameters: filters, thresholds, table, Simulink solver, tolerances |
| `CFG.Post` | Averaging window and nominal point |

### 6.1 Main default values

| Parameter | Value |
|---|---|
| Tank | 50 L with 35.0 kg of N2O (0.70 kg/L) at 25 °C → 3.96 L of ullage, P_sat = 56.6 bar |
| Tubing | 1/2" × 0.049" (10.21 mm ID); L1 = 1.20 m, L2 = 1.50 m, L3 = 0.80 m |
| Cv | TV 3.0 · PV-1 2.2 · CV-1 1.674 · XV-1 2.2 · CV-2 1.674 · SV-2 0.85 · SV-1 0.55 |
| Valves | Actuation time 80 ms, FL = 0.88 |
| Injector | 18 orifices of 1.0 mm, Cd = 0.80 (total area 14.14 mm²) |
| Chamber and purge | Pc = 30 bar; N2 regulated at 8 bar |
| Sweep | 4 to 24 orifices, target 400 g/s |
| Integration | Explicit Euler, dt = 5 ms |

### 6.2 Default test sequence

T = 0 is the opening of XV-1. Valves open and close with smooth ramps of about 27 ms (`tau_act / gate_sharpness`).

| t [s] | T [s] | Event |
|---|---|---|
| 0 | −15 | Safe state: SV-2 open, all others closed |
| 3.0 | −12 | PV-1 opens (line pressurised up to XV-1) and SV-2 closes |
| 7.0 – 8.5 | −8 to −6.5 | Bleed pulse: SV-2 opens |
| 14.0 | −1 | Igniter (informative; not part of the model) |
| 15.0 | 0 | XV-1 opens; Pc rises to 30 bar with a 50 ms delay |
| 20.0 | +5 | XV-1 and PV-1 close (end of burn) |
| 20.2 – 24.0 | +5.2 to +9 | Manifold vented through SV-2 |
| 24.0 – 32.0 | +9 to +17 | N2 purge: SV-1 and XV-1 open |
| 32.0 | +17 | Back to safe state |
| 35.0 | +20 | End of simulation |

### 6.3 Line hypothesis: models (a) and (b)

| | (a) No line flashing — **default** | (b) Equilibrium flashing |
|---|---|---|
| `CFG.Model.line_flashing` | `false` | `true` |
| Fluid in the line | Metastable liquid at tank temperature | Isenthalpic equilibrium mixture at local pressure |
| Density at each element | Tank ρ_l | Mixture density at the element inlet |
| Dyer at the injector | Classic: ρ_l, s_l(T_tank), P_v = P_sat(T_tank) | Mixture entropy, P_v = P_inlet → κ = 1 |
| Nominal mass flow (18 orifices) | 453 g/s | 405 g/s |

Model (a) is the usual use of Dyer with short lines; (b) is the limiting case in which all possible vapour already forms in the line. The difference between them (about 12 %) gives an idea of the model uncertainty. A cold-flow test is needed to decide which one fits better.

### 6.4 Tank fill control

Before simulating, the tool checks that the load leaves vapour space at the initial temperature:

- If saturated liquid would fill the whole volume (m · v_l(T0) ≥ V), the tank would be liquid-full. The real pressure would be that of compressed liquid, above P_sat, and the saturated model is not valid. In that case:
  - `CFG.Tank.overfill_action = 'adjust'` (default): reduces the load to leave `ullage_min_frac` (3 %) of the volume as vapour and continues.
  - `CFG.Tank.overfill_action = 'block'`: does not simulate.
- If there is vapour space but less than 3 % of the volume, it warns and simulates.
- If T0 is outside the range of the correlations (185 K to T_crit − 1 K), it blocks.

The warning also states the temperature above which that load would fill the tank. It is shown in red in the console and as a dialog in the parameter editor.

| Load | T0 | Result |
|---|---|---|
| 35.0 kg | 25 °C | OK: 3.96 L of ullage |
| 36.5 kg | 25 °C | Warning: 1.25 L of ullage (2.5 %); liquid-full above 26.4 °C |
| 37.5 kg | 25 °C | Liquid-full above 24.3 °C → load adjusted to 36.36 kg |
| 35.0 kg | 30 °C | Liquid-full above 29.1 °C → load adjusted to 33.72 kg |

## 7. Outputs

**Console.** Initial tank state, mean mass flow, injector inlet pressure and ΔP_inj/Pc, injector exit temperature and quality, tank temperature drop, injected, vented and N2 masses, mass and energy balances, sweep result and, if enabled, the Simulink comparison.

**Workspace.**

| Variable | Contents |
|---|---|
| `CFG` | Configuration used (with the adjusted load, if it was adjusted) |
| `FS` | Derived structure: geometry, thermodynamic tables, initial state |
| `Sim50` | Full sequence (time series) |
| `Burn50` | 5 s blowdown with valves open and nominal Pc from t = 0 |
| `SlxCmp` | Result of the MATLAB vs Simulink comparison |

Main fields of `Sim50` and `Burn50`: `t`, `T_C`, `P_tank`, `P_node1`…`P_node3`, `P_inj_in`, `P_c`, `P_trap`, `mdot_inj`, `mdot_vent`, `mdot_purge`, `mdot_evap`, `x_inj_out`, `T_inj_out_C`, `kappa_dyer` and the valve openings `u_PV1`, `u_XV1`, `u_SV2`, `u_SV1`. Pressures in Pa.

**Figures.**

| Figure | Contents |
|---|---|
| 1 | Valve sequence, node pressures, mass flows (injector, boiling, vent, purge) and line losses and velocity |
| 2 | Tank, injector inlet and exit temperatures; exit temperature and quality for CEA |
| 3 | 5 s tank blowdown: temperature, pressures, flows, masses and density |
| 4 | Pressure profile per component and ΔP breakdown at the nominal point (T + 2.25 s) |
| 5 | SPI vs Dyer vs HEM, vapour quality, void fraction and κ, orifice sizing |
| 6 | Injector inlet pressure and ΔP_inj/Pc versus number of orifices |
| 7 | MATLAB vs Simulink (only with `BUILD_SIMULINK = true`) |

**Files** (in `build/`, not tracked): `fs_data.mat` (the `FS` structure shared with Simulink) and `FS_Simulink.slx`.

## 8. Reference results

Values obtained with the default configuration (line model a). They confirm that the installation works and serve as a regression reference after changing the code; the automated tests (section 10) check them.

| Quantity | Value |
|---|---|
| Initial state | m_l = 34.25 kg · m_v = 0.753 kg · 3.96 L ullage · 56.60 bar |
| Mean mass flow during burn (18 orifices) | 452.6 g/s |
| Injector inlet pressure | 47.48 bar (ΔP_inj/Pc = 58.7 %) |
| Total line loss | ≈ 7.5 bar |
| Injector exit (CEA input) | −1.70 °C · quality 24.1 % |
| Tank during the burn | ΔT = −1.39 K · 55.90 → 54.20 bar |
| N2O injected / vented | 2.32 kg / 0.93 kg (0.86 kg during the bleed) |
| N2 purge | 0.155 kg (manifold at 5.7 bar during the purge) |
| Tank balance | Mass: ~10⁻¹⁴ kg · Energy: 0.005 % |
| Sweep (target 400 g/s) | 15.4 orifices interpolated → **15 orifices**: 392 g/s, 49.5 bar, ΔP_inj/Pc = 65 % |

### Reference figures

**Figure 1 — Test sequence.** Valve openings, node pressures, mass flows and pressure losses over the 35 s sequence.

![Figure 1: valve sequence, node pressures, mass flows and line losses](docs/img/fig1_secuencia_y_presiones.png)

**Figure 4 — Pressure profile at the nominal point (T + 2.25 s).** Pressure at each component from tank to chamber, and pressure drop across each element (total line ΔP = 7.52 bar). The check valves CV-1 and CV-2 are the largest losses, at 1.68 bar each.

![Figure 4: pressure profile and losses per component](docs/img/fig4_perfil_presiones.png)

## 9. Repository structure

```
mithra-n2o-feed-system/
├── FS_Master.m                 Entry point: sets up the case and runs everything
├── fs_setup.m                  Adds the folders to the path and creates build/
├── run_tests.m                 Runs the test suite
├── config/
│   └── fs_default_config.m     Default configuration (CFG structure)
├── src/
│   ├── thermo/                 N2O properties and fluid state in the line
│   ├── components/             Valves, choked flow, orifices and manifold
│   ├── blocks/                 Model blocks (shared by MATLAB and Simulink)
│   ├── core/                   FS structure, integration, pipeline and balances
│   ├── simulink/               .slx generation and comparison with MATLAB
│   ├── gui/                    Parameter editor
│   └── plotting/               Result figures
├── tests/                      Automated tests (matlab.unittest)
├── docs/                       Technical documentation (English, and Spanish in docs/es/)
├── build/                      Generated files (not tracked)
└── .github/workflows/ci.yml    Continuous integration
```

| Folder | Files |
|---|---|
| `src/thermo` | `n2o_props.m`, `n2o_props_P.m`, `n2o_props_hl.m`, `fs_mix_state.m`, `fs_line_state.m` |
| `src/components` | `fs_valve.m`, `fs_choke_dp_liq.m`, `fs_orifice_flow.m`, `fs_trap_state.m` |
| `src/blocks` | `sim_ecu.m`, `sim_line_flow.m`, `sim_tank_node.m`, `sim_seg1.m`, `sim_seg2_pv1.m`, `sim_seg3_tube2.m`, `sim_seg4_xv1.m`, `sim_injector.m`, `get_fs.m` |
| `src/core` | `run_complete_pipeline.m`, `build_fs_struct.m`, `check_tank_fill.m`, `fs_tank_init.m`, `run_fs_simulation.m`, `fs_eval_chain.m`, `tank_balance_check.m`, `print_fill_report.m`, `fs_paths.m`, `fs_version.m` |
| `src/simulink` | `build_fs_simulink_model.m`, `compare_simulink_vs_matlab.m` |
| `src/gui` | `open_parameter_editor_gui.m` |
| `src/plotting` | `plot_all_figures.m` |

Every function has inline help (`help sim_injector`, `help run_complete_pipeline`, …). Code comments and console messages are in Spanish.

## 10. Tests and continuous integration

```matlab
run_tests
```

| Class | What it checks |
|---|---|
| `FsRegressionTest` | Section 8 results with the default configuration, tank balances and the mass flow of line model (b) |
| `TankFillTest` | The cases of the table in section 6.4 and N2O saturation properties |
| `SimulinkConsistencyTest` | Builds the `.slx`, simulates it and checks that it matches MATLAB (skipped without Simulink) |

GitHub Actions runs every test with MATLAB and Simulink on each push and pull request (`.github/workflows/ci.yml`).

## 11. Known limitations

- **Adiabatic, equilibrium tank.** No wall heat transfer or stratification. Reasonable for short burns; for long blowdowns it underestimates pressure recovery.
- **No compressed-liquid model.** If the tank would be liquid-full, the load is adjusted or the simulation is blocked.
- **Liquid draw.** A dip tube or inverted bottle is assumed.
- **Quasi-steady line.** No fluid inertia, water hammer or line fill time when PV-1 opens.
- **Imposed Pc.** Chamber pressure is set by the sequence; it is not computed from the mass flow or fuel regression.
- **Liquid Cv** also applied to two-phase flow (model b) and to gas (vent and purge), with approximate choked-flow limits.
- **Check valves** without cracking pressure.
- **Manifold** contents are homogeneous; the switch from N2O to N2 at the start of the purge does not model real species mixing.
- **Injector** with constant Cd, equal for SPI and HEM; Dyer's κ is not calibrated against tests.
- **N2O correlations** valid between about 185 K and T_crit − 0.5 K.

## 12. Authorship and citation

**Alfonso Marín-Herlinger Requena**  
Systems engineer, Mithra project  
Propulsion Department — LEEM, ETSIAE, Universidad Politécnica de Madrid  
2026

If you use this simulator in your work, please cite it with the metadata in [`CITATION.cff`](CITATION.cff) (GitHub shows a *Cite this repository* button). Released under the [MIT License](LICENSE).

## 13. References

1. ESDU 91022, *Thermophysical properties of nitrous oxide*. ESDU International.
2. Dyer, J., Zilliac, G., Sadhwani, A., Karabeyoglu, A. and Cantwell, B., "Modeling Feed System Flow Physics for Self-Pressurizing Propellants", AIAA 2007-5702, 43rd AIAA/ASME/SAE/ASEE Joint Propulsion Conference & Exhibit, July 2007.
3. IEC 60534-2-1, *Industrial-process control valves — Part 2-1: Flow capacity — Sizing equations for fluid flow under installed conditions*.
