# Technical documentation — physical model and numerical architecture

> Part of the documentation of the [N2O feed system simulator](../README.md). *[Versión en español](es/modelo_fisico.md)*

## 1. Physical model

### 1.1 Tank

0D saturated two-phase tank, fixed volume and adiabatic, draining saturated liquid (enthalpy h_l). Governing equations:

```
dm_l/dt + dm_v/dt = −ṁ
m_l·v_l + m_v·v_v = V
d(m_l·u_l + m_v·u_v)/dt = −ṁ·h_l
```

From them, the temperature evolution and the internal boiling rate follow:

```
dT/dt  = −ṁ · v_l · h_lv / [ (v_v − v_l) · D ]
D      = m_l·du_l/dT + m_v·du_v/dT − (u_v − u_l)/(v_v − v_l) · (m_l·dv_l/dT + m_v·dv_v/dT)
ṁ_evap = [ v_l·ṁ − (m_l·dv_l/dT + m_v·dv_v/dT) · dT/dt ] / (v_v − v_l)
```

Saturation properties come from the ESDU correlations for N2O; derivatives are computed by finite differences. The result depends only on enthalpy differences, not on the chosen reference. Mass and energy balances are checked a posteriori.

### 1.2 Lines and valves

Each component computes its outlet pressure from the mass flow and the density at its inlet:

```
Valve:  ΔP = K · ṁ² / (ρ · Cv_eff²),   Cv_eff = Cv · u,   K = 6894.757 · 15850.32² / 1000 ≈ 1.732·10⁹
Tube:   ΔP = f · (L/D) · ρ · v² / 2
```

A valve with opening u ≤ 1 % is treated as closed. The choked-flow limit follows IEC 60534-2-1, taking the effective P_v = P₁ (saturated or metastable inlet):

```
ΔP_choked = FL² · P₁ · (1 − FF),   FF = 0.96 − 0.28 · √(P₁ / P_crit)
ṁ_max     = Cv_eff · √(ρ · ΔP_choked / K)
```

The ṁ_max of TV, PV-1 and CV-1 limits the total line flow; that of XV-1 and CV-2 limits the injector branch.

### 1.3 Manifold, vent and purge

With PV-1 open, the manifold is part of the line and SV-2 can vent from it (bleed pulse): the flow leaving the tank is ṁ_inj + ṁ_vent.

With PV-1 closed, the volume between PV-1 and XV-1 (A·L2 ≈ 0.12 L) is isolated and its pressure becomes a state:

```
C(P) · dP/dt = ṁ_purge − ṁ_vent − ṁ_out
```

- **C = V·dρ/dP**: N2O equilibrium mixture (isenthalpic from the tank liquid) or N2 as an isothermal ideal gas. The switch from N2O to N2 happens when the purge starts.
- **ṁ_vent**: SV-2 to atmosphere, with Cv_SV2 and a choked-flow limit (liquid with FL, or gas with `x_choke_gas`).
- **ṁ_purge**: SV-1 from the regulated N2 pressure, with Cv_SV1.
- **ṁ_out**: XV-1, CV-2, line 3 and injector orifices in series down to the chamber.

Orifice laws are regularised near ΔP = 0 (`CFG.Num.dP_reg`) to avoid numerical stiffness.

### 1.4 Injector plate (Dyer model)

```
ṁ     = Cd · A · [ κ/(1+κ) · G_SPI + 1/(1+κ) · G_HEM ]
G_SPI = √( 2 · ρ₁ · (P₁ − Pc) )
G_HEM = max over Pc ≤ P₂ ≤ P₁ of  ρ₂ · √( 2 · (h₁ − h₂) )     (isentropic expansion, s₂ = s₁)
κ     = √( (P₁ − Pc) / (P_v − Pc) )
```

Taking the maximum of G_HEM captures sonic choking when it occurs. At the exit, the isentropic expansion down to Pc gives T_exit = T_sat(Pc) and the quality x_exit, the input data for CEA. The flow is capped by the ṁ_max of the upstream valves.

### 1.5 Sequence controller (ECU)

Generates, as a function of time, the openings [0–1] of PV-1, XV-1, SV-2 and SV-1, the chamber pressure Pc(t) and the N2 fraction in the manifold f_N2(t). Transitions are smooth sigmoids.

## 2. Numerical architecture

State vector:

```
x = [ T, m_l, m_v, ṁ_inj, ṁ_vent, P_trapped ]
```

Stream passed between blocks:

```
S = [ P, h, x, ρ, ṁ_max_line, ṁ_max_inj ]
```

- At each step the chain ECU → line flow → tank → segment 1 → segment 2 → segment 3 → segment 4 → injector is evaluated (`fs_eval_chain`), in the same order as the Simulink model.
- ṁ_inj and ṁ_vent follow their target values through a first-order filter (`tau_mdot` = 15 ms). The filter breaks the algebraic loop between mass flow and pressure losses. It is a numerical device, not fluid inertia, and does not affect the steady state.
- Integration is explicit Euler with dt = 5 ms. P_trapped is bounded below by ambient pressure.
- The saturation table has 250 points between 185 K and T_crit − 0.6 K. Entropy is integrated along the saturation line with ds = (dh − v·dP)/T. All properties as a function of P come from a single interpolation.

## 3. Mapping to the code

| Element | File |
|---|---|
| N2O saturation properties | `src/thermo/n2o_props.m`, `n2o_props_P.m`, `n2o_props_hl.m` |
| Mixture and line state | `src/thermo/fs_mix_state.m`, `fs_line_state.m` |
| Valves, choked flow and orifices | `src/components/fs_valve.m`, `fs_choke_dp_liq.m`, `fs_orifice_flow.m` |
| Isolated manifold | `src/components/fs_trap_state.m`, `src/blocks/sim_seg3_tube2.m` |
| Tank | `src/blocks/sim_tank_node.m`, `src/core/fs_tank_init.m`, `src/core/check_tank_fill.m` |
| Injector (Dyer) | `src/blocks/sim_injector.m` |
| ECU | `src/blocks/sim_ecu.m` |
| Block chain and integration | `src/core/fs_eval_chain.m`, `src/core/run_fs_simulation.m` |
| Saturation table and `FS` structure | `src/core/build_fs_struct.m` |
| A posteriori balances | `src/core/tank_balance_check.m` |
