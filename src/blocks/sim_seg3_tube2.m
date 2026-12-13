function [out, dg] = sim_seg3_tube2(u, FS)
%SIM_SEG3_TUBE2 Bloque del tramo 3: tubo 2 / colector, venteo SV-2, purga SV-1 y presion atrapada.
    % u   = [S2(6); u_PV1; u_XV1; u_SV2; u_SV1; f_N2; Pc; m_linea; m_iny; m_vent; P_atrapada]
    % out = [S3(6); mdot_vent_objetivo; dP_atrapada/dt; mdot_purga_in; mdot_salida_atrapada]
    if nargin < 2, FS = get_fs(); end
    nm = FS.Num; K = FS.Valves.K_cv_SI; Patm = FS.Chamber.P_atm; x_ch = FS.Valves.x_choke_gas;
    S = u(1:6); u_PV1 = u(7); u_XV1 = min(1, max(0, u(8))); u_SV2 = min(1, max(0, u(9))); u_SV1 = min(1, max(0, u(10)));
    f_N2 = u(11); Pc = u(12); m_line = max(0, u(13)); m_inj = max(0, u(14)); m_vent = max(0, u(15)); P_trap = u(16);
    h = S(2); m_purge = 0.0; m_out_trap = 0.0; v2 = 0.0;
    if u_PV1 > nm.u_open
        % Linea abierta desde el tanque: tubo 2 con el gasto total; P_atrapada sigue al colector
        P_in = S(1); rho_in = S(4);
        v2 = m_line / (rho_in * FS.Line.A);
        dP_t2 = FS.Line.f2 * (FS.Line.L2 / FS.Line.D) * 0.5 * rho_in * v2^2;
        P3 = max(Patm, P_in - dP_t2);
        [x3, rho3] = fs_line_state(P3, h, rho_in, FS);
        S3 = [P3; h; x3; rho3; S(5); S(6)];
        dPtrap = (P3 - P_trap) / nm.tau_trap_track;
        f_gas = 0.0;
        m_cap_vent = max(0, S(5) - m_inj);
    else
        % Colector aislado: C dP/dt = mdot_purga - mdot_vent - mdot_salida(XV-1 -> inyector)
        S3 = S;
        [rho_t, C_t] = fs_trap_state(P_trap, h, f_N2, FS);
        if u_SV1 > nm.u_open
            rho_N2 = FS.Purge.P_N2 / (FS.Purge.R_N2 * FS.Purge.T_N2);
            dP_in = min(FS.Purge.P_N2 - P_trap, x_ch * FS.Purge.P_N2);
            m_purge = fs_orifice_flow(K / (FS.Valves.Cv_SV1 * u_SV1)^2, rho_N2, dP_in, FS);
        end
        if u_XV1 > nm.u_open
            R_out = K/(FS.Valves.Cv_XV1*u_XV1)^2 + K/FS.Valves.Cv_CV2^2 + FS.Line.f3*(FS.Line.L3/FS.Line.D)/(2*FS.Line.A^2) + 1/(2*(FS.Inj.Cd*FS.Inj.A)^2);
            dP_ch_out = (1 - f_N2) * fs_choke_dp_liq(P_trap, FS) + f_N2 * x_ch * P_trap;
            m_out_trap = fs_orifice_flow(R_out, rho_t, min(P_trap - Pc, dP_ch_out), FS);
        end
        dPtrap = (m_purge - m_vent - m_out_trap) / C_t;
        f_gas = f_N2;
        m_cap_vent = nm.m_cap_inf;
    end
    % Venteo SV-2 a atmosfera desde el colector (Cv_SV2 + flujo critico liquido/gas)
    if u_SV2 > nm.u_open && S3(1) > Patm
        dP_ch_v = (1 - f_gas) * fs_choke_dp_liq(S3(1), FS) + f_gas * x_ch * S3(1);
        m_vent_t = fs_orifice_flow(K / (FS.Valves.Cv_SV2 * u_SV2)^2, S3(4), min(S3(1) - Patm, dP_ch_v), FS);
        m_vent_t = min(m_vent_t, m_cap_vent);
    else
        m_vent_t = 0.0;
    end
    out = [S3; m_vent_t; dPtrap; m_purge; m_out_trap];
    dg.v = v2;
end
