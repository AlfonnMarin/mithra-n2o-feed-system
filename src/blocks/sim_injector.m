function out = sim_injector(u, FS)
%SIM_INJECTOR Bloque de la placa inyectora: modelo de Dyer (SPI + HEM).
    % u   = [S4(6); Pc; m_vent]
    % out = [mdot_objetivo; mdot_SPI; mdot_HEM; kappa; x_salida; T_salida_K; activo]
    % (a) entrada liquida a T_tanque: rho_l, s = s_l(T_tanque), P_v = P_sat(T_tanque) (Dyer clasico)
    % (b) entrada bifasica en equilibrio: s de la mezcla, P_v = P_entrada -> kappa = 1
    if nargin < 2, FS = get_fs(); end
    S = u(1:6); Pc = u(7); m_vent = max(0, u(8));
    P1 = S(1); h1 = S(2); x1 = S(3); rho1 = S(4);
    out = zeros(7, 1);
    if S(6) > 0 && P1 > Pc + 1.0
        if FS.Model.line_flashing
            [~, ~, ~, ~, ~, sl1, sv1] = n2o_props_P(P1, FS);
            s1 = sl1 + x1 * (sv1 - sl1); Pv = P1;
        else
            [Pv, s1] = n2o_props_hl(h1, FS);
        end
        A_eff = FS.Inj.Cd * FS.Inj.A;
        m_SPI = A_eff * sqrt(2 * rho1 * (P1 - Pc));
        P_scan = linspace(max(Pc, FS.N2O.Tab.P(1)), max(Pc + 100.0, P1 * 0.999), FS.Num.N_hem)';
        [~, rl2, rv2, hl2, hv2, sl2, sv2] = n2o_props_P(P_scan, FS);
        x2 = min(1, max(0, (s1 - sl2) ./ (sv2 - sl2)));
        rho2 = 1 ./ (x2 ./ rv2 + (1 - x2) ./ rl2);
        h2 = hl2 + x2 .* (hv2 - hl2);
        m_HEM = A_eff * max(rho2 .* sqrt(2 * max(0, h1 - h2)));
        kappa = sqrt((P1 - Pc) / max(FS.Num.dP_kappa_min, Pv - Pc));
        m_dyer = (kappa / (1 + kappa)) * m_SPI + (1 / (1 + kappa)) * m_HEM;
        m_t = min([m_dyer, S(6), max(0, S(5) - m_vent)]);
        [T_out, ~, ~, ~, ~, slc, svc] = n2o_props_P(Pc, FS);
        x_out = min(1, max(0, (s1 - slc) / max(1e-6, svc - slc)));
        out = [m_t; m_SPI; m_HEM; kappa; x_out; T_out; 1.0];
    end
end
