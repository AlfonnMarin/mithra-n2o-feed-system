function [S_out, dg] = sim_seg1(u, FS)
%SIM_SEG1 Bloque del tramo 1: valvula manual de tanque (TV) + tubo 1.
    % u = [S0(6); m_linea]
    if nargin < 2, FS = get_fs(); end
    S = u(1:6); m = max(0, u(7)); Patm = FS.Chamber.P_atm;
    P0 = S(1); h = S(2); rho0 = S(4);
    [dP_TV, mmax_TV] = fs_valve(m, rho0, FS.Valves.Cv_Manual, P0, FS);
    Pa = max(Patm, P0 - dP_TV);
    [~, rho_a] = fs_line_state(Pa, h, rho0, FS);
    v1 = m / (rho_a * FS.Line.A);
    dP_t1 = FS.Line.f1 * (FS.Line.L1 / FS.Line.D) * 0.5 * rho_a * v1^2;
    P1 = max(Patm, Pa - dP_t1);
    [x1, rho1] = fs_line_state(P1, h, rho_a, FS);
    S_out = [P1; h; x1; rho1; min(S(5), mmax_TV); S(6)];
    dg.P = [Pa, P1]; dg.v = v1;
end
