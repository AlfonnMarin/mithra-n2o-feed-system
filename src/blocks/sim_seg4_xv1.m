function [S_out, dg] = sim_seg4_xv1(u, FS)
%SIM_SEG4_XV1 Bloque del tramo 4: valvula principal XV-1 + tubo 3/latiguillo + antirretorno CV-2.
    % u = [S3(6); u_XV1; u_PV1; m_iny; Pc]. Sale el estado a la entrada del inyector.
    if nargin < 2, FS = get_fs(); end
    S = u(1:6); u_XV1 = min(1, max(0, u(7))); u_PV1 = u(8); m = max(0, u(9)); Pc = u(10);
    h = S(2); v3 = 0.0;
    if u_PV1 > FS.Num.u_open && u_XV1 > FS.Num.u_open
        P_in = S(1); rho_in = S(4);
        [dP_XV1, mmax_XV1] = fs_valve(m, rho_in, FS.Valves.Cv_XV1 * u_XV1, P_in, FS);
        Pa = max(Pc, P_in - dP_XV1);
        [~, rho_a] = fs_line_state(Pa, h, rho_in, FS);
        v3 = m / (rho_a * FS.Line.A);
        dP_t3 = FS.Line.f3 * (FS.Line.L3 / FS.Line.D) * 0.5 * rho_a * v3^2;
        Pb = max(Pc, Pa - dP_t3);
        [~, rho_b] = fs_line_state(Pb, h, rho_a, FS);
        [dP_CV2, mmax_CV2] = fs_valve(m, rho_b, FS.Valves.Cv_CV2, Pb, FS);
        P4 = max(Pc, Pb - dP_CV2);
        [x4, rho4] = fs_line_state(P4, h, rho_b, FS);
        S_out = [P4; h; x4; rho4; S(5); min(mmax_XV1, mmax_CV2)];
        dg.P = [Pa, Pb, P4];
    else
        S_out = [Pc; h; 0.0; S(4); S(5); 0.0];
        dg.P = [Pc, Pc, Pc];
    end
    dg.v = v3;
end
