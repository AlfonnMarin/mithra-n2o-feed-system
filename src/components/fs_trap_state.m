function [rho, C, x] = fs_trap_state(P, h, f_N2, FS)
%FS_TRAP_STATE Estado del contenido atrapado en el colector (PV-1 cerrada).
%   Mezcla de N2O en equilibrio y/o N2 de purga (gas ideal isotermo).
    % rho: densidad [kg/m3]; C = V*drho/dP: capacitancia [kg/Pa]; x: titulo equivalente.
    % N2O: mezcla isoentalpica (h del liquido del tanque). N2: gas ideal isotermo. Mezcla con f_N2.
    V = FS.Line.V_trap; Pmin = FS.N2O.Tab.P(1);
    dp = max(1.0e3, 1.0e-3 * P);
    Pp = [P; P + dp; max(Pmin, P - dp)];
    [xx, rr] = fs_mix_state(Pp, h, FS);
    drho = (rr(2) - rr(3)) / (Pp(2) - Pp(3));
    C_n2o = V * max(drho, rr(1) * FS.Num.beta_min);
    RT = FS.Purge.R_N2 * FS.Purge.T_N2;
    rho = (1 - f_N2) * rr(1) + f_N2 * P / RT;
    C   = (1 - f_N2) * C_n2o + f_N2 * V / RT;
    x   = (1 - f_N2) * xx(1) + f_N2;
end
