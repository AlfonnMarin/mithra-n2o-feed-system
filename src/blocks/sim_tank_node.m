function out = sim_tank_node(u, FS)
%SIM_TANK_NODE Bloque del tanque bifasico saturado 0D (balance de masa, volumen y energia).
    % u = [mdot_linea; T; m_l; m_v]
    % out = [dT/dt; dm_l/dt; dm_v/dt; S0(6)],  S = [P; h; x; rho; mdot_cap_linea; mdot_cap_iny]
    % Energia: d(m_l u_l + m_v u_v)/dt = -mdot h_l  ->  dT/dt = -mdot v_l h_lv / ((v_v - v_l) D)
    % D = m_l du_l/dT + m_v du_v/dT - (u_v - u_l)/(v_v - v_l) * (m_l dv_l/dT + m_v dv_v/dT)
    if nargin < 2, FS = get_fs(); end
    mdot = max(0, u(1)); T = u(2); ml = u(3); mv = u(4);
    m_cap = FS.Num.m_cap_inf;
    if ml <= FS.Num.m_l_min, mdot = 0.0; m_cap = 0.0; end
    e = FS.Num.dT_fd;
    [P, rl, vl, vv, hl, hlv, ul] = n2o_props(T, FS);
    [P2, ~, vl2, vv2, hl2, hlv2, ul2] = n2o_props(T + e, FS);
    uv  = hl + hlv - P * vv;
    uv2 = hl2 + hlv2 - P2 * vv2;
    dvl = (vl2 - vl) / e; dvv = (vv2 - vv) / e; dul = (ul2 - ul) / e; duv = (uv2 - uv) / e;
    A_vol = ml * dvl + mv * dvv;
    du_lv = uv - ul;
    den = ml * dul + mv * duv - (du_lv / (vv - vl)) * A_vol;
    dT = -mdot * vl * hlv / ((vv - vl) * den);
    m_evap = (vl * mdot - A_vol * dT) / (vv - vl);
    out = [dT; -m_evap - mdot; m_evap; P; hl; 0.0; rl; m_cap; FS.Num.m_cap_inf];
end
