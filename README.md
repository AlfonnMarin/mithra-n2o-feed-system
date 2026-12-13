# Simulador del sistema de alimentación de N2O — PARANOX Mk-1

Herramienta en MATLAB y Simulink para analizar y dimensionar el sistema de alimentación de óxido nitroso autopresurizado del banco de ensayos PARANOX Mk-1 (LEEM). Simula la descarga del depósito de 50 L, las pérdidas de carga en las válvulas y tuberías del GSE, el gasto en la placa inyectora (modelo de Dyer) y el estado del oxidante a la salida del inyector para el análisis de combustión con NASA CEA.

| | |
|---|---|
| **Autor** | Alfonso Marín-Herlinger Requena — Ingeniero de sistemas, proyecto Mithra |
| **Versión** | 3.1 |
| **Script principal** | `FS_Master_Simulink_v3.m` |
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
9. [Modelo físico](#9-modelo-físico)
10. [Arquitectura numérica](#10-arquitectura-numérica)
11. [Modelo de Simulink](#11-modelo-de-simulink)
12. [Estructura de archivos](#12-estructura-de-archivos)
13. [Limitaciones conocidas](#13-limitaciones-conocidas)
14. [Autoría](#14-autoría)
15. [Referencias](#15-referencias)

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

- MATLAB R2018b o superior. Usa cadenas `"..."`, `uifigure`/`uialert` y `xline`/`yline`/`sgtitle`.
- Simulink, solo si `BUILD_SIMULINK = true`.
- No necesita ninguna toolbox adicional.

## 4. Inicio rápido

1. Copia `FS_Master_Simulink_v3.m` en una carpeta de trabajo y selecciónala como *Current Folder* en MATLAB. El script escribe ahí sus archivos auxiliares.
2. Revisa la sección 1 del script (estructura `CFG`) o deja los valores por defecto.
3. Ejecuta el script (Run o F5). La consola muestra el avance en cinco pasos:
   1. Funciones auxiliares y tabla termodinámica del N2O.
   2. Construcción de `FS_Simulink.slx`.
   3. Secuencia completa y descarga transitoria del depósito.
   4. Barrido de número de orificios.
   5. Simulación del `.slx` con `sim()` y comparación con MATLAB.
4. Usa la ventana *Editor de Parametros* para cambiar valores y pulsa **Aplicar Parametros y Recalcular Simulacion y Graficas**.

Opciones de ejecución, al final de la sección 1:

| Variable | Defecto | Efecto |
|---|---|---|
| `BUILD_SIMULINK` | `true` | Genera, simula y compara `FS_Simulink.slx`. Ponlo a `false` si no tienes Simulink o quieres iterar más rápido. |
| `OPEN_PARAM_GUI` | `true` | Abre la ventana de parámetros al terminar. |

## 5. Ventana de parámetros

Permite editar, sin tocar el código:

| Grupo | Campos |
|---|---|
| Depósito | Carga `m_tot` (con presets de 35,0 / 37,5 / 38,0 kg), temperatura inicial T0, volumen interno |
| Tuberías | L1, L2, L3 |
| Válvulas | Cv de TV, PV-1, XV-1, CV-1, CV-2, SV-2 y SV-1; FL; casilla *Flashing en linea (b)* |
| Inyector | Número de orificios, diámetro [mm], Cd |
| Secuencia | `t_PV1_on`, `t_XV1_on`; casilla *Actualizar y simular .slx* |

Los cambios se aplican sobre la `CFG` actual del *workspace*. Los parámetros que no aparecen en la ventana se editan en el script. Si la carga no es válida, la ventana muestra el aviso en un cuadro de diálogo y, si la ha ajustado, actualiza el campo de masa. Al recalcular solo se redibujan las figuras de resultados; la ventana sigue abierta.

## 6. Configuración

Todos los parámetros están en la estructura `CFG` (sección 1 del script), que es la única fuente de datos: el resto del código los lee a través de la estructura derivada `FS`.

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

## 8. Resultados de referencia

Valores obtenidos con la configuración por defecto (modelo de línea a). Sirven para comprobar que la instalación funciona y como referencia de regresión tras modificar el código.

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

## 9. Modelo físico

### 9.1 Depósito

Depósito bifásico saturado 0D, de volumen fijo y adiabático, del que sale líquido saturado (entalpía h_l). Ecuaciones de partida:

```
dm_l/dt + dm_v/dt = −ṁ
m_l·v_l + m_v·v_v = V
d(m_l·u_l + m_v·u_v)/dt = −ṁ·h_l
```

De ellas se obtienen la evolución de la temperatura y la evaporación interna:

```
dT/dt  = −ṁ · v_l · h_lv / [ (v_v − v_l) · D ]
D      = m_l·du_l/dT + m_v·du_v/dT − (u_v − u_l)/(v_v − v_l) · (m_l·dv_l/dT + m_v·dv_v/dT)
ṁ_evap = [ v_l·ṁ − (m_l·dv_l/dT + m_v·dv_v/dT) · dT/dt ] / (v_v − v_l)
```

Las propiedades de saturación salen de las correlaciones ESDU del N2O; las derivadas se calculan por diferencias finitas. El resultado solo depende de diferencias de entalpía, no de la referencia elegida. El script comprueba a posteriori los balances de masa y energía.

### 9.2 Línea y válvulas

Cada componente calcula su presión de salida a partir del gasto y de la densidad a su entrada:

```
Válvula:  ΔP = K · ṁ² / (ρ · Cv_ef²),   Cv_ef = Cv · u,   K = 6894,757 · 15850,32² / 1000 ≈ 1,732·10⁹
Tubo:     ΔP = f · (L/D) · ρ · v² / 2
```

Una válvula con apertura u ≤ 1 % se considera cerrada. El límite de flujo crítico sigue IEC 60534-2-1, tomando P_v efectiva = P₁ (entrada saturada o metaestable):

```
ΔP_crit = FL² · P₁ · (1 − FF),   FF = 0,96 − 0,28 · √(P₁ / P_crit)
ṁ_max   = Cv_ef · √(ρ · ΔP_crit / K)
```

El ṁ_max de TV, PV-1 y CV-1 limita el gasto total de la línea; el de XV-1 y CV-2, el de la rama del inyector.

### 9.3 Colector, venteo y purga

Con PV-1 abierta, el colector forma parte de la línea y SV-2 puede ventear desde él (pulso de cebado): el gasto que sale del depósito es ṁ_iny + ṁ_vent.

Con PV-1 cerrada, el volumen entre PV-1 y XV-1 (A·L2 ≈ 0,12 L) queda aislado y su presión pasa a ser un estado:

```
C(P) · dP/dt = ṁ_purga − ṁ_vent − ṁ_salida
```

- **C = V·dρ/dP**: mezcla de N2O en equilibrio (isoentálpica desde el líquido del depósito) o N2 como gas ideal isotermo. El paso de N2O a N2 se produce al empezar la purga.
- **ṁ_vent**: SV-2 a la atmósfera, con Cv_SV2 y límite de flujo crítico (de líquido con FL, o de gas con `x_choke_gas`).
- **ṁ_purga**: SV-1 desde la presión regulada de N2, con Cv_SV1.
- **ṁ_salida**: XV-1, CV-2, tubo 3 y orificios del inyector en serie hasta la cámara.

Las leyes de orificio se regularizan cerca de ΔP = 0 (`CFG.Num.dP_reg`) para evitar rigidez numérica.

### 9.4 Placa inyectora (modelo de Dyer)

```
ṁ     = Cd · A · [ κ/(1+κ) · G_SPI + 1/(1+κ) · G_HEM ]
G_SPI = √( 2 · ρ₁ · (P₁ − Pc) )
G_HEM = máx sobre Pc ≤ P₂ ≤ P₁ de  ρ₂ · √( 2 · (h₁ − h₂) )     (expansión isoentrópica, s₂ = s₁)
κ     = √( (P₁ − Pc) / (P_v − Pc) )
```

Tomar el máximo de G_HEM recoge el bloqueo sónico cuando se produce. A la salida se calcula la expansión isoentrópica hasta Pc, que da T_sal = T_sat(Pc) y el título x_sal, los datos de entrada para CEA. El gasto queda limitado por el ṁ_max de las válvulas aguas arriba.

### 9.5 Controlador de secuencia (ECU)

Genera, en función del tiempo, las aperturas [0–1] de PV-1, XV-1, SV-2 y SV-1, la presión de cámara Pc(t) y la fracción de N2 en el colector f_N2(t). Las transiciones son sigmoides suaves.

## 10. Arquitectura numérica

Vector de estado:

```
x = [ T, m_l, m_v, ṁ_iny, ṁ_vent, P_atrapada ]
```

Corriente que se pasa entre bloques:

```
S = [ P, h, x, ρ, ṁ_max_línea, ṁ_max_iny ]
```

- En cada paso se evalúa la cadena ECU → caudal de línea → depósito → tramo 1 → tramo 2 → tramo 3 → tramo 4 → inyector (`fs_eval_chain`), en el mismo orden que el modelo de Simulink.
- ṁ_iny y ṁ_vent siguen a sus valores objetivo con un filtro de primer orden (`tau_mdot` = 15 ms). El filtro rompe el bucle algebraico entre el gasto y las pérdidas de carga. Es un recurso numérico, no la inercia del fluido, y no afecta al régimen estacionario.
- La integración es Euler explícito con dt = 5 ms. P_atrapada está limitada inferiormente a la presión atmosférica.
- La tabla de saturación tiene 250 puntos entre 185 K y T_crit − 0,6 K. La entropía se integra a lo largo de la línea de saturación, con ds = (dh − v·dP)/T. Todas las propiedades en función de P se obtienen con una sola interpolación.

## 11. Modelo de Simulink

`FS_Simulink.slx` se regenera en cada ejecución con `BUILD_SIMULINK = true`. Sus bloques llaman a las mismas funciones que el simulador MATLAB, mediante bloques *Interpreted MATLAB Function* que leen `FS` desde `fs_data.mat`.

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

## 12. Estructura de archivos

```
carpeta_de_trabajo/
├── FS_Master_Simulink_v3.m   Script maestro (el único archivo que se edita)
├── fs_data.mat               Estructura FS compartida entre MATLAB y Simulink (generado)
├── FS_Simulink.slx           Modelo de Simulink (generado si BUILD_SIMULINK = true)
└── *.m                       18 funciones auxiliares (generadas en cada ejecución)
```

| Tipo | Archivos |
|---|---|
| Propiedades del N2O | `n2o_props.m`, `n2o_props_P.m`, `n2o_props_hl.m`, `fs_mix_state.m`, `fs_line_state.m` |
| Componentes | `fs_valve.m`, `fs_choke_dp_liq.m`, `fs_orifice_flow.m`, `fs_trap_state.m` |
| Bloques del modelo | `sim_ecu.m`, `sim_line_flow.m`, `sim_tank_node.m`, `sim_seg1.m`, `sim_seg2_pv1.m`, `sim_seg3_tube2.m`, `sim_seg4_xv1.m`, `sim_injector.m` |
| Utilidades | `get_fs.m` (lee y guarda en caché `fs_data.mat`) |

> **Importante:** las funciones auxiliares se sobrescriben en cada ejecución. Para cambiarlas, edita su texto dentro de `write_all_helper_files` en el script maestro.

## 13. Limitaciones conocidas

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

## 14. Autoría

**Alfonso Marín-Herlinger Requena**  
Ingeniero de sistemas del proyecto Mithra  
Departamento de Propulsión — LEEM, ETSIAE, Universidad Politécnica de Madrid  
2026

## 15. Referencias

1. ESDU 91022, *Thermophysical properties of nitrous oxide*. ESDU International.
2. Dyer, J., Zilliac, G., Sadhwani, A., Karabeyoglu, A. y Cantwell, B., "Modeling Feed System Flow Physics for Self-Pressurizing Propellants", AIAA 2007-5702, 43rd AIAA/ASME/SAE/ASEE Joint Propulsion Conference & Exhibit, julio de 2007.
3. IEC 60534-2-1, *Industrial-process control valves — Part 2-1: Flow capacity — Sizing equations for fluid flow under installed conditions*.
