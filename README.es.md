# Simulador del sistema de alimentación de N2O — PARANOX Mk-1

*[English version](README.md)*

[![CI](https://github.com/AlfonnMarin/mithra-n2o-feed-system/actions/workflows/ci.yml/badge.svg)](https://github.com/AlfonnMarin/mithra-n2o-feed-system/actions/workflows/ci.yml)
[![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-blue.svg)](LICENSE)
![MATLAB R2018b+](https://img.shields.io/badge/MATLAB-R2018b%2B-orange.svg)

Herramienta en MATLAB y Simulink para analizar y dimensionar el sistema de alimentación de óxido nitroso autopresurizado del banco de ensayos PARANOX Mk-1 (LEEM). Simula la descarga del depósito de 50 L, las pérdidas de carga en las válvulas y tuberías del GSE, el gasto en la placa inyectora (modelo de Dyer) y el estado del oxidante a la salida del inyector para el análisis de combustión con NASA CEA.

| | |
|---|---|
| **Autor** | Alfonso Marín-Herlinger Requena — Ingeniero de sistemas, proyecto Mithra |
| **Versión** | 3.2.1 ([registro de cambios](CHANGELOG.md)) |
| **Script principal** | `FS_Master.m` |
| **Requisitos** | MATLAB R2018b o superior · Simulink (opcional) |
| **Alcance** | Dimensionado y análisis preliminar; resultados no validados con ensayos |

## Contenido

1. [Qué hace](#1-qué-hace)
2. [Esquema del sistema](#2-esquema-del-sistema)
3. [Requisitos](#3-requisitos)
4. [Inicio rápido](#4-inicio-rápido)
5. [Ventana de parámetros](#5-ventana-de-parámetros)
6. [Configuración](#6-configuración)
7. [Salidas](#7-salidas)
8. [Resultados de referencia](#8-resultados-de-referencia)
9. [Estructura del repositorio](#9-estructura-del-repositorio)
10. [Pruebas e integración continua](#10-pruebas-e-integración-continua)
11. [Limitaciones conocidas](#11-limitaciones-conocidas)
12. [Autoría y cita](#12-autoría-y-cita)
13. [Referencias](#13-referencias)

Documentación técnica:

- [Modelo físico y arquitectura numérica](docs/es/modelo_fisico.md)
- [Modelo de Simulink](docs/es/simulink.md)

---

## 1. Qué hace

- Simula la secuencia completa de un ensayo: presurización de la línea, cebado (bleed), combustión, corte, venteo y purga con N2.
- Integra la descarga del depósito bifásico saturado (balances de masa, volumen y energía) y obtiene la temperatura, la presión y la vaporización interna.
- Calcula la presión, la densidad y el título de vapor en cada nodo de la línea, con límite de flujo crítico en las válvulas.
- Estima el gasto de oxidante con el modelo de Dyer (SPI + HEM) y el estado a la salida del inyector (temperatura y título) como entrada para CEA.
- Barre el número de orificios del inyector para encontrar el que da el gasto objetivo y comprueba el margen ΔP_iny/Pc.
- Comprueba la carga del depósito antes de simular, y avisa, ajusta o bloquea si quedaría lleno de líquido.
- Genera un modelo de Simulink equivalente, lo simula y verifica que coincide con el simulador MATLAB.
- Incluye una ventana para cambiar parámetros y recalcular todo sin tocar el código.

## 2. Esquema del sistema

```
  Depósito N2O 50 L (saturado, extracción de líquido)
        │
      [TV]    válvula manual de tanque                          ┐
        │     tubo 1 (L1)                                       ┘ Tramo 1
      [PV-1]  válvula de aislamiento neumática (NC)             ┐
      [CV-1]  antirretorno                                      ┘ Tramo 2
        │     tubo 2 / colector (L2) ──[SV-2]──► atmósfera       ┐
        │                            ◄──[SV-1]── N2 de purga     ┘ Tramo 3
      [XV-1]  válvula principal de descarga (NC)                ┐
        │     tubo 3 + latiguillo (L3)                          │ Tramo 4
      [CV-2]  antirretorno                                      ┘
        │
  Placa inyectora (N_orif × d_orif, Cd) ──► Cámara (Pc)
```

SV-2 es normalmente abierta (NO): en reposo, el colector queda venteado a la atmósfera.

## 3. Requisitos

- MATLAB R2018b o superior (usa `uifigure`/`uialert`, `xline`/`yline`/`sgtitle`, `isfile`/`isfolder`).
- Simulink, solo si `BUILD_SIMULINK = true`.
- No necesita ninguna toolbox adicional.
- El núcleo de cálculo (sin GUI, gráficas ni Simulink) también funciona en GNU Octave 8 o superior.

## 4. Inicio rápido

1. Clona el repositorio:

   ```bash
   git clone https://github.com/AlfonnMarin/mithra-n2o-feed-system.git
   ```

2. Abre `FS_Master.m` en MATLAB y ejecútalo (Run o F5). No hace falta cambiar la *Current Folder* ni tocar el path: el script llama a `fs_setup`, que añade las carpetas del proyecto y crea `build/`.
3. La consola muestra el avance en cinco pasos:
   1. Estructura `FS` y tabla termodinámica del N2O.
   2. Construcción de `build/FS_Simulink.slx`.
   3. Secuencia completa y descarga transitoria del depósito.
   4. Barrido de número de orificios.
   5. Simulación del `.slx` con `sim()` y comparación con MATLAB.
4. Usa la ventana *Editor de Parametros* para cambiar valores y pulsa **Aplicar Parametros y Recalcular Simulacion y Graficas**.

Opciones de ejecución, en la sección 1 de `FS_Master.m`:

| Variable | Defecto | Efecto |
|---|---|---|
| `BUILD_SIMULINK` | `true` | Genera, simula y compara `build/FS_Simulink.slx`. Ponlo a `false` si no tienes Simulink o quieres iterar más rápido. |
| `OPEN_PARAM_GUI` | `true` | Abre la ventana de parámetros al terminar. |

### Uso desde código

El pipeline también se puede llamar como función, por ejemplo para estudios paramétricos o en scripts propios:

```matlab
fs_setup();
CFG = fs_default_config();
CFG.Inj.N_orif = 15;
out = run_complete_pipeline(CFG, false, struct('plot', false, 'to_workspace', false));
out.summary.mdot_nom      % gasto medio en combustión [kg/s]
```

`out` contiene `FS`, `Sim50`, `Burn50`, `Sw` (barrido), `Cmp` (comparación con Simulink) y `summary` con las magnitudes de la sección 8.

## 5. Ventana de parámetros

Permite editar, sin tocar el código:

| Grupo | Campos |
|---|---|
| Depósito | Carga `m_tot` (con presets de 35,0 / 37,5 / 38,0 kg), temperatura inicial T0, volumen interno |
| Tuberías | L1, L2, L3 |
| Válvulas | Cv de TV, PV-1, XV-1, CV-1, CV-2, SV-2 y SV-1; FL; casilla *Flashing en linea (b)* |
| Inyector | Número de orificios, diámetro [mm], Cd |
| Secuencia | `t_PV1_on`, `t_XV1_on`; casilla *Actualizar y simular .slx* |

Los cambios se aplican sobre la `CFG` actual del *workspace*. Los parámetros que no aparecen en la ventana se editan en la sección 1 de `FS_Master.m`. Si la carga no es válida, la ventana muestra el aviso en un cuadro de diálogo y, si la ha ajustado, actualiza el campo de masa. Al recalcular solo se redibujan las figuras de resultados; la ventana sigue abierta.

## 6. Configuración

Todos los parámetros están en la estructura `CFG`, que es la única fuente de datos: el resto del código los lee a través de la estructura derivada `FS` (`src/core/build_fs_struct.m`).

- Los valores por defecto están en `config/fs_default_config.m`.
- Para un caso concreto, no edites ese archivo: cambia los campos que necesites en la sección 1 de `FS_Master.m` (después de `CFG = fs_default_config();`).

| Grupo | Contenido |
|---|---|
| `CFG.Tank` | Volumen, temperatura inicial, carga y control de llenado |
| `CFG.Line` | Diámetro y espesor del tubo; longitud y factor de fricción de cada tramo |
| `CFG.Valves` | Cv de las siete válvulas, tiempo de actuación, FL, límite de flujo crítico en gas |
| `CFG.Inj` | Cd, número y diámetro de orificios |
| `CFG.Sweep` | Gasto objetivo y rango de orificios del barrido |
| `CFG.Chamber` | Pc nominal, presión atmosférica, retardos de subida y bajada de Pc |
| `CFG.Purge` | Presión regulada, temperatura y constante del gas de purga (N2) |
| `CFG.Seq` | Tiempos de la secuencia y paso de integración `dt` |
| `CFG.Model` | Hipótesis de línea (`line_flashing`) |
| `CFG.Num` | Parámetros numéricos: filtros, umbrales, tabla, solver de Simulink, tolerancias |
| `CFG.Post` | Ventana de promediado y punto nominal |

### 6.1 Valores por defecto principales

| Parámetro | Valor |
|---|---|
| Depósito | 50 L con 35,0 kg de N2O (0,70 kg/L) a 25 °C → 3,96 L de vapor, P_sat = 56,6 bar |
| Tubería | 1/2" × 0,049" (diámetro interior 10,21 mm); L1 = 1,20 m, L2 = 1,50 m, L3 = 0,80 m |
| Cv | TV 3,0 · PV-1 2,2 · CV-1 1,674 · XV-1 2,2 · CV-2 1,674 · SV-2 0,85 · SV-1 0,55 |
| Válvulas | Tiempo de actuación 80 ms, FL = 0,88 |
| Inyector | 18 orificios de 1,0 mm, Cd = 0,80 (área total 14,14 mm²) |
| Cámara y purga | Pc = 30 bar; N2 regulado a 8 bar |
| Barrido | 4 a 24 orificios, objetivo 400 g/s |
| Integración | Euler explícito, dt = 5 ms |

### 6.2 Secuencia de ensayo por defecto

T = 0 es la apertura de XV-1. Las válvulas abren y cierran con rampas suaves de unos 27 ms (`tau_act / gate_sharpness`).

| t [s] | T [s] | Evento |
|---|---|---|
| 0 | −15 | Estado seguro: SV-2 abierta, resto cerradas |
| 3,0 | −12 | Abre PV-1 (la línea se presuriza hasta XV-1) y cierra SV-2 |
| 7,0 – 8,5 | −8 a −6,5 | Pulso de cebado: abre SV-2 |
| 14,0 | −1 | Ignitor (informativo; no interviene en el modelo) |
| 15,0 | 0 | Abre XV-1; Pc sube a 30 bar con 50 ms de retardo |
| 20,0 | +5 | Cierran XV-1 y PV-1 (fin de la combustión) |
| 20,2 – 24,0 | +5,2 a +9 | Venteo del colector por SV-2 |
| 24,0 – 32,0 | +9 a +17 | Purga con N2: SV-1 y XV-1 abiertas |
| 32,0 | +17 | Vuelta al estado seguro |
| 35,0 | +20 | Fin de la simulación |

### 6.3 Hipótesis de línea: modelos (a) y (b)

| | (a) Sin flashing en línea — **por defecto** | (b) Flashing en equilibrio |
|---|---|---|
| `CFG.Model.line_flashing` | `false` | `true` |
| Fluido en la línea | Líquido metaestable a la temperatura del depósito | Mezcla isoentálpica en equilibrio a la presión local |
| Densidad en cada elemento | ρ_l del depósito | Densidad de la mezcla a la entrada del elemento |
| Dyer en el inyector | Clásico: ρ_l, s_l(T_tanque), P_v = P_sat(T_tanque) | Entropía de la mezcla, P_v = P_entrada → κ = 1 |
| Gasto nominal (18 orificios) | 453 g/s | 405 g/s |

El modelo (a) es el uso habitual de Dyer con líneas cortas; el (b) es el caso límite en el que todo el vapor posible se forma ya en la línea. La diferencia entre ambos (unos 12 %) da una idea de la incertidumbre del modelo. Para decidir cuál se ajusta mejor hace falta un ensayo en frío.

### 6.4 Control de llenado del depósito

Antes de simular, el script comprueba que la carga deja cámara de vapor a la temperatura inicial:

- Si el líquido saturado ocuparía todo el volumen (m · v_l(T0) ≥ V), el depósito estaría lleno de líquido. La presión real sería la de líquido comprimido, mayor que P_sat, y el modelo saturado no es válido. En ese caso:
  - `CFG.Tank.overfill_action = 'adjust'` (defecto): reduce la carga hasta dejar `ullage_min_frac` (3 %) del volumen como vapor y continúa.
  - `CFG.Tank.overfill_action = 'block'`: no simula.
- Si queda vapor pero menos del 3 % del volumen, avisa y simula.
- Si T0 está fuera del rango de las correlaciones (185 K a T_crit − 1 K), bloquea.

El aviso indica también a partir de qué temperatura esa carga llenaría el depósito. Aparece en rojo en la consola y como cuadro de diálogo en la ventana de parámetros.

| Carga | T0 | Resultado |
|---|---|---|
| 35,0 kg | 25 °C | Correcta: 3,96 L de vapor |
| 36,5 kg | 25 °C | Aviso: 1,25 L de vapor (2,5 %); lleno de líquido a partir de 26,4 °C |
| 37,5 kg | 25 °C | Lleno de líquido desde 24,3 °C → carga ajustada a 36,36 kg |
| 35,0 kg | 30 °C | Lleno de líquido desde 29,1 °C → carga ajustada a 33,72 kg |

## 7. Salidas

**Consola.** Estado inicial del depósito, gasto medio, presión de entrada al inyector y ΔP_iny/Pc, temperatura y título a la salida del inyector, caída de temperatura del depósito, masas inyectada, venteada y de N2, balances de masa y energía, resultado del barrido y, si procede, la comparación con Simulink.

**Workspace.**

| Variable | Contenido |
|---|---|
| `CFG` | Configuración usada (con la carga ajustada, si se ajustó) |
| `FS` | Estructura derivada: geometría, tablas termodinámicas, estado inicial |
| `Sim50` | Secuencia completa (series temporales) |
| `Burn50` | Descarga de 5 s con válvulas abiertas y Pc nominal desde t = 0 |
| `SlxCmp` | Resultado de la comparación MATLAB vs Simulink |

Campos principales de `Sim50` y `Burn50`: `t`, `T_C`, `P_tank`, `P_node1`…`P_node3`, `P_inj_in`, `P_c`, `P_trap`, `mdot_inj`, `mdot_vent`, `mdot_purge`, `mdot_evap`, `x_inj_out`, `T_inj_out_C`, `kappa_dyer` y las aperturas `u_PV1`, `u_XV1`, `u_SV2`, `u_SV1`. Presiones en Pa.

**Figuras.**

| Figura | Contenido |
|---|---|
| 1 | Secuencia de válvulas, presiones por nodo, caudales (inyector, evaporación, venteo, purga) y pérdidas y velocidad en línea |
| 2 | Temperaturas del depósito y de entrada y salida del inyector; temperatura y título de salida para CEA |
| 3 | Descarga de 5 s del depósito: temperatura, presiones, caudales, masas y densidad |
| 4 | Perfil de presiones por componente y desglose de ΔP en el punto nominal (T + 2,25 s) |
| 5 | SPI vs Dyer vs HEM, título de vapor, fracción de hueco y κ, dimensionado de orificios |
| 6 | Presión de entrada al inyector y ΔP_iny/Pc frente al número de orificios |
| 7 | MATLAB vs Simulink (solo con `BUILD_SIMULINK = true`) |

**Archivos** (en `build/`, no versionados): `fs_data.mat` (estructura `FS` compartida con Simulink) y `FS_Simulink.slx`.

## 8. Resultados de referencia

Valores obtenidos con la configuración por defecto (modelo de línea a). Sirven para comprobar que la instalación funciona y como referencia de regresión tras modificar el código; las pruebas automáticas (sección 10) los verifican.

| Magnitud | Valor |
|---|---|
| Estado inicial | m_l = 34,25 kg · m_v = 0,753 kg · 3,96 L de vapor · 56,60 bar |
| Gasto medio en combustión (18 orificios) | 452,6 g/s |
| Presión a la entrada del inyector | 47,48 bar (ΔP_iny/Pc = 58,7 %) |
| Pérdida total en línea | ≈ 7,5 bar |
| Salida del inyector (entrada a CEA) | −1,70 °C · título 24,1 % |
| Depósito durante la combustión | ΔT = −1,39 K · 55,90 → 54,20 bar |
| N2O inyectado / venteado | 2,32 kg / 0,93 kg (0,86 kg en el bleed) |
| N2 de purga | 0,155 kg (colector a 5,7 bar durante la purga) |
| Balance del depósito | Masa: ~10⁻¹⁴ kg · Energía: 0,005 % |
| Barrido (objetivo 400 g/s) | 15,4 orificios interpolado → **15 orificios**: 392 g/s, 49,5 bar, ΔP_iny/Pc = 65 % |

### Figuras de referencia

**Figura 1 — Secuencia de ensayo.** Aperturas de válvulas, presiones por nodo, caudales y pérdidas de carga a lo largo de los 35 s de la secuencia.

![Figura 1: secuencia de válvulas, presiones por nodo, caudales y pérdidas en línea](docs/img/fig1_secuencia_y_presiones.png)

**Figura 4 — Perfil de presiones en el punto nominal (T + 2,25 s).** Presión en cada componente, del depósito a la cámara, y caída de presión de cada elemento (ΔP total en línea = 7,52 bar). Los antirretornos CV-1 y CV-2 son las mayores pérdidas, con 1,68 bar cada uno.

![Figura 4: perfil de presiones y pérdidas por componente](docs/img/fig4_perfil_presiones.png)

## 9. Estructura del repositorio

```
mithra-n2o-feed-system/
├── FS_Master.m                 Punto de entrada: configura el caso y ejecuta todo
├── fs_setup.m                  Añade las carpetas al path y crea build/
├── run_tests.m                 Ejecuta las pruebas
├── config/
│   └── fs_default_config.m     Configuración por defecto (estructura CFG)
├── src/
│   ├── thermo/                 Propiedades del N2O y estado del fluido en la línea
│   ├── components/             Válvulas, flujo crítico, orificios y colector
│   ├── blocks/                 Bloques del modelo (compartidos por MATLAB y Simulink)
│   ├── core/                   Estructura FS, integración, pipeline y balances
│   ├── simulink/               Generación del .slx y comparación con MATLAB
│   ├── gui/                    Ventana de edición de parámetros
│   └── plotting/               Figuras de resultados
├── tests/                      Pruebas automáticas (matlab.unittest)
├── docs/                       Documentación técnica
├── build/                      Archivos generados (no versionado)
└── .github/workflows/ci.yml    Integración continua
```

| Carpeta | Archivos |
|---|---|
| `src/thermo` | `n2o_props.m`, `n2o_props_P.m`, `n2o_props_hl.m`, `fs_mix_state.m`, `fs_line_state.m` |
| `src/components` | `fs_valve.m`, `fs_choke_dp_liq.m`, `fs_orifice_flow.m`, `fs_trap_state.m` |
| `src/blocks` | `sim_ecu.m`, `sim_line_flow.m`, `sim_tank_node.m`, `sim_seg1.m`, `sim_seg2_pv1.m`, `sim_seg3_tube2.m`, `sim_seg4_xv1.m`, `sim_injector.m`, `get_fs.m` |
| `src/core` | `run_complete_pipeline.m`, `build_fs_struct.m`, `check_tank_fill.m`, `fs_tank_init.m`, `run_fs_simulation.m`, `fs_eval_chain.m`, `tank_balance_check.m`, `print_fill_report.m`, `fs_paths.m`, `fs_version.m` |
| `src/simulink` | `build_fs_simulink_model.m`, `compare_simulink_vs_matlab.m` |
| `src/gui` | `open_parameter_editor_gui.m` |
| `src/plotting` | `plot_all_figures.m` |

Cada función tiene ayuda en línea: `help sim_injector`, `help run_complete_pipeline`, etc.

> **Desde la v3.1:** las funciones auxiliares ya no se generan en cada ejecución; son archivos normales que se editan directamente. Si actualizas una carpeta de trabajo antigua, borra los `.m` generados que quedaran en ella (`n2o_props.m`, `sim_*.m`, …) para que no tapen a los de `src/`.

## 10. Pruebas e integración continua

```matlab
run_tests
```

| Clase | Qué comprueba |
|---|---|
| `FsRegressionTest` | Resultados de la sección 8 con la configuración por defecto, balances del depósito y gasto del modelo de línea (b) |
| `TankFillTest` | Casos de la tabla de la sección 6.4 y propiedades de saturación del N2O |
| `SimulinkConsistencyTest` | Genera el `.slx`, lo simula y verifica que coincide con MATLAB (se omite sin Simulink) |

GitHub Actions ejecuta todas las pruebas con MATLAB y Simulink en cada *push* y en cada *pull request* (`.github/workflows/ci.yml`).

## 11. Limitaciones conocidas

- **Depósito adiabático y en equilibrio.** No hay transferencia de calor con la pared ni estratificación. Es razonable para combustiones cortas; en descargas largas subestima la recuperación de presión.
- **Sin modelo de líquido comprimido.** Si el depósito quedaría lleno de líquido, la carga se ajusta o se bloquea la simulación.
- **Extracción de líquido.** Se supone tubo pescador o botella invertida.
- **Línea cuasi-estacionaria.** No incluye inercia del fluido, golpe de ariete ni el tiempo de llenado de la línea al abrir PV-1.
- **Pc impuesta.** La presión de cámara la fija la secuencia; no se calcula a partir del gasto ni de la regresión del combustible.
- **Cv de líquido** aplicado también al flujo bifásico (modelo b) y al gas (venteo y purga), con límites de flujo crítico aproximados.
- **Antirretornos** sin presión de apertura.
- **Colector** con contenido homogéneo; el paso de N2O a N2 al empezar la purga no modela la mezcla real de especies.
- **Inyector** con Cd constante e igual para SPI y HEM; el κ de Dyer no está calibrado con ensayos.
- **Correlaciones del N2O** válidas entre unos 185 K y T_crit − 0,5 K.

## 12. Autoría y cita

**Alfonso Marín-Herlinger Requena**  
Ingeniero de sistemas del proyecto Mithra  
Departamento de Propulsión — LEEM, ETSIAE, Universidad Politécnica de Madrid  
2026

Si usas este simulador en un trabajo, cítalo con los metadatos de [`CITATION.cff`](CITATION.cff) (GitHub muestra el botón *Cite this repository*). Distribuido bajo [licencia MIT](LICENSE).

## 13. Referencias

1. ESDU 91022, *Thermophysical properties of nitrous oxide*. ESDU International.
2. Dyer, J., Zilliac, G., Sadhwani, A., Karabeyoglu, A. y Cantwell, B., "Modeling Feed System Flow Physics for Self-Pressurizing Propellants", AIAA 2007-5702, 43rd AIAA/ASME/SAE/ASEE Joint Propulsion Conference & Exhibit, julio de 2007.
3. IEC 60534-2-1, *Industrial-process control valves — Part 2-1: Flow capacity — Sizing equations for fluid flow under installed conditions*.
