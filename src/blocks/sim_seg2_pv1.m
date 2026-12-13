function [S_out, dg] = sim_seg2_pv1(u, FS)
%SIM_SEG2_PV1 Bloque del tramo 2: valvula de aislamiento PV-1 + antirretorno CV-1.
    % u = [S1(6); u_PV1; m_linea; P_atrapada; f_N2]. Con PV-1 cerrada sale el estado atrapado.
    if nargin < 2, FS = get_fs(); end
    S = u(1:6); u_PV1 = min(1, max(0, u(7))); m = max(0, u(8)); P_trap = u(9); f_N2 = u(10);
    Patm = FS.Chamber.P_atm; h = S(2);
    if u_PV1 > FS.Num.u_open
        P_in = S(1); rho_in = S(4);
        [dP_PV1, mmax_PV1] = fs_valve(m, rho_in, FS.Valves.Cv_PV1 * u_PV1, P_in, FS);
        Pa = max(Patm, P_in - dP_PV1);
        [~, rho_a] = fs_line_state(Pa, h, rho_in, FS);
        [dP_CV1, mmax_CV1] = fs_valve(m, rho_a, FS.Valves.Cv_CV1, Pa, FS);
        P2 = max(Patm, Pa - dP_CV1);
        [x2, rho2] = fs_line_state(P2, h, rho_a, FS);
        S_out = [P2; h; x2; rho2; min([S(5), mmax_PV1, mmax_CV1]); S(6)];
        dg.P = [Pa, P2];
    else
        [rho_t, ~, x_t] = fs_trap_state(P_trap, h, f_N2, FS);
        S_out = [P_trap; h; x_t; rho_t; S(5); S(6)];
        dg.P = [P_trap, P_trap];
    end
end
