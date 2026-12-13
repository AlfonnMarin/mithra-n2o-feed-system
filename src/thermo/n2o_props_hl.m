function [P_sat, s_l, T, rho_l] = n2o_props_hl(h, FS)
%N2O_PROPS_HL Estado de liquido saturado del N2O a partir de su entalpia h_l.
%   Devuelve P_sat, s_l, T y rho_l del liquido del tanque.
    Tab = FS.N2O.Tab;
    hq = min(max(h, Tab.h_l(1)), Tab.h_l(end));
    M = interp1(Tab.h_l, Tab.M_hl, hq, 'linear');
    P_sat = M(1); s_l = M(2); T = M(3); rho_l = M(4);
end
