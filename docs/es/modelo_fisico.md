# Documentación técnica — modelo físico y arquitectura numérica

> Parte de la documentación del [simulador del sistema de alimentación de N2O](../../README.es.md). *[English version](../physical_model.md)*

## 1. Modelo físico

### 1.1 Depósito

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

### 1.2 Línea y válvulas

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

### 1.3 Colector, venteo y purga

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

### 1.4 Placa inyectora (modelo de Dyer)

```
ṁ     = Cd · A · [ κ/(1+κ) · G_SPI + 1/(1+κ) · G_HEM ]
G_SPI = √( 2 · ρ₁ · (P₁ − Pc) )
G_HEM = máx sobre Pc ≤ P₂ ≤ P₁ de  ρ₂ · √( 2 · (h₁ − h₂) )     (expansión isoentrópica, s₂ = s₁)
κ     = √( (P₁ − Pc) / (P_v − Pc) )
```

Tomar el máximo de G_HEM recoge el bloqueo sónico cuando se produce. A la salida se calcula la expansión isoentrópica hasta Pc, que da T_sal = T_sat(Pc) y el título x_sal, los datos de entrada para CEA. El gasto queda limitado por el ṁ_max de las válvulas aguas arriba.

### 1.5 Controlador de secuencia (ECU)

Genera, en función del tiempo, las aperturas [0–1] de PV-1, XV-1, SV-2 y SV-1, la presión de cámara Pc(t) y la fracción de N2 en el colector f_N2(t). Las transiciones son sigmoides suaves.

## 2. Arquitectura numérica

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

## 3. Correspondencia con el código

| Elemento | Archivo |
|---|---|
| Propiedades de saturación del N2O | `src/thermo/n2o_props.m`, `n2o_props_P.m`, `n2o_props_hl.m` |
| Estado de mezcla y de línea | `src/thermo/fs_mix_state.m`, `fs_line_state.m` |
| Válvulas, flujo crítico y orificios | `src/components/fs_valve.m`, `fs_choke_dp_liq.m`, `fs_orifice_flow.m` |
| Colector aislado | `src/components/fs_trap_state.m`, `src/blocks/sim_seg3_tube2.m` |
| Depósito | `src/blocks/sim_tank_node.m`, `src/core/fs_tank_init.m`, `src/core/check_tank_fill.m` |
| Inyector (Dyer) | `src/blocks/sim_injector.m` |
| ECU | `src/blocks/sim_ecu.m` |
| Cadena de bloques e integración | `src/core/fs_eval_chain.m`, `src/core/run_fs_simulation.m` |
| Tabla de saturación y estructura `FS` | `src/core/build_fs_struct.m` |
| Balances a posteriori | `src/core/tank_balance_check.m` |
