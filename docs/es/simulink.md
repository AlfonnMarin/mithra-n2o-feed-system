# Documentación técnica — modelo de Simulink

> Parte de la documentación del [simulador del sistema de alimentación de N2O](../../README.es.md). *[English version](../simulink_model.md)*

## 1. Modelo de Simulink

`build/FS_Simulink.slx` se regenera en cada ejecución con `BUILD_SIMULINK = true`. Sus bloques llaman a las mismas funciones que el simulador MATLAB (carpeta `src/blocks/`), mediante bloques *Interpreted MATLAB Function* que leen `FS` desde `build/fs_data.mat` con `get_fs()`.

El modelo ejecuta `fs_setup` al cargarse (`PreLoadFcn`) y al inicializarse (`InitFcn`), así que se puede abrir y simular en otra sesión de MATLAB sin preparar el path a mano, siempre que `build/fs_data.mat` exista.

| Bloque | Función |
|---|---|
| `ECU_Controlador_Secuencia` | `sim_ecu` |
| `Caudal_Linea` | `sim_line_flow` |
| `Tanque_N2O` + `Integrador_Estados_Tanque` | `sim_tank_node` |
| `1_ValvManual_y_Tubo1` | `sim_seg1` |
| `2_Valvula_PV1_y_CV1` | `sim_seg2_pv1` |
| `3_Tubo2_Venteo_SV2_Purga_SV1` + `Integrador_P_Atrapada` | `sim_seg3_tube2` |
| `4_MainValve_XV1_Flex_CV2` | `sim_seg4_xv1` |
| `5_Placa_Inyectora` | `sim_injector` |
| `Filtro_mdot_Iny`, `Filtro_mdot_Vent` | 1 / (τ·s + 1) |

El modelo incluye *scopes* de aperturas de válvulas, presiones en bar, gastos y título de vapor.

**Verificación.** El script simula el modelo con `sim()` y compara seis señales con el simulador MATLAB: temperatura del depósito, ṁ_iny, ṁ_vent, presión del depósito, presión de entrada al inyector y presión atrapada.

- Con `CFG.Num.slx_solver = 'ode1'` (defecto), Simulink integra con Euler y el mismo dt, así que ambos deben coincidir a nivel de redondeo (tolerancia relativa 10⁻⁶).
- Con un solver de paso variable (p. ej. `'ode23t'`) son normales pequeñas diferencias (tolerancia 2·10⁻²).

El resultado se muestra en la consola y en la figura 7, y queda en `SlxCmp`. La telemetría completa está en la variable `simout_FS`:

| Col. | Señal | Col. | Señal |
|---|---|---|---|
| 1 | Temperatura del depósito [K] | 8 | P₁, tras tubo 1 [Pa] |
| 2 | m_l [kg] | 9 | P₂, tras PV-1 y CV-1 [Pa] |
| 3 | m_v [kg] | 10 | P₃, colector [Pa] |
| 4 | ṁ_iny [kg/s] | 11 | Presión de entrada al inyector [Pa] |
| 5 | ṁ_vent [kg/s] | 12 | Pc [Pa] |
| 6 | Presión atrapada [Pa] | 13 | ṁ de purga de N2 [kg/s] |
| 7 | Presión del depósito [Pa] | 14 | ṁ colector → inyector [kg/s] |
