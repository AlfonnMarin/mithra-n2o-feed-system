# Technical documentation — Simulink model

> Part of the documentation of the [N2O feed system simulator](../README.md). *[Versión en español](es/simulink.md)*

## 1. Simulink model

`build/FS_Simulink.slx` is regenerated on every run with `BUILD_SIMULINK = true`. Its blocks call the same functions as the MATLAB solver (folder `src/blocks/`), through *Interpreted MATLAB Function* blocks that read `FS` from `build/fs_data.mat` with `get_fs()`.

The model runs `fs_setup` when it loads (`PreLoadFcn`) and when it initialises (`InitFcn`), so it can be opened and simulated in a new MATLAB session without setting up the path by hand, as long as `build/fs_data.mat` exists.

| Block | Function |
|---|---|
| `ECU_Controlador_Secuencia` (sequence controller) | `sim_ecu` |
| `Caudal_Linea` (line flow) | `sim_line_flow` |
| `Tanque_N2O` + `Integrador_Estados_Tanque` (tank) | `sim_tank_node` |
| `1_ValvManual_y_Tubo1` (TV + line 1) | `sim_seg1` |
| `2_Valvula_PV1_y_CV1` (PV-1 + CV-1) | `sim_seg2_pv1` |
| `3_Tubo2_Venteo_SV2_Purga_SV1` + `Integrador_P_Atrapada` (manifold, vent, purge) | `sim_seg3_tube2` |
| `4_MainValve_XV1_Flex_CV2` (XV-1 + flex hose + CV-2) | `sim_seg4_xv1` |
| `5_Placa_Inyectora` (injector plate) | `sim_injector` |
| `Filtro_mdot_Iny`, `Filtro_mdot_Vent` (flow filters) | 1 / (τ·s + 1) |

The model includes scopes for valve openings, pressures in bar, mass flows and vapour quality.

**Verification.** The script simulates the model with `sim()` and compares six signals with the MATLAB solver: tank temperature, ṁ_inj, ṁ_vent, tank pressure, injector inlet pressure and trapped pressure.

- With `CFG.Num.slx_solver = 'ode1'` (default), Simulink integrates with Euler and the same dt, so both must agree to round-off (relative tolerance 10⁻⁶).
- With a variable-step solver (e.g. `'ode23t'`) small differences are expected (tolerance 2·10⁻²).

The result is printed in the console and shown in figure 7, and stored in `SlxCmp`. The full telemetry is in the variable `simout_FS`:

| Col. | Signal | Col. | Signal |
|---|---|---|---|
| 1 | Tank temperature [K] | 8 | P₁, after line 1 [Pa] |
| 2 | m_l [kg] | 9 | P₂, after PV-1 and CV-1 [Pa] |
| 3 | m_v [kg] | 10 | P₃, manifold [Pa] |
| 4 | ṁ_inj [kg/s] | 11 | Injector inlet pressure [Pa] |
| 5 | ṁ_vent [kg/s] | 12 | Pc [Pa] |
| 6 | Trapped pressure [Pa] | 13 | N2 purge ṁ [kg/s] |
| 7 | Tank pressure [Pa] | 14 | ṁ manifold → injector [kg/s] |
