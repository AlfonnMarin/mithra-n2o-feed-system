function [P_sat, rho_l, v_l, v_v, h_l, h_lv, u_l] = n2o_props(T, FS)
%N2O_PROPS Propiedades de saturacion del N2O en funcion de T (correlaciones ESDU 91022).
%   Entradas: T [K], FS (estructura del sistema).
%   Salidas : P_sat [Pa], rho_l [kg/m3], v_l, v_v [m3/kg], h_l, h_lv, u_l [J/kg].
%   T se satura al rango [FS.Num.T_tab_min, T_crit - 0.5 K].
    Tc = FS.N2O.T_crit; Pc = FS.N2O.P_crit; rc = FS.N2O.rho_crit;
    Tc_lim = min(Tc - 0.5, max(FS.Num.T_tab_min, T));
    x = 1.0 - Tc_lim/Tc; y = Tc/Tc_lim - 1.0;
    a = [-6.71893, 1.35966, -1.3779, -4.051]; p = [1.0, 1.5, 2.5, 5.0];
    P_sat = Pc * exp((Tc/Tc_lim) * sum(a .* (x .^ p)));
    b = [1.72328, -0.83950, 0.51060, -0.10412]; q = [1/3, 2/3, 1.0, 4/3];
    rho_l = rc * exp(sum(b .* (x .^ q)));
    c = [-1.009, -6.28792, 7.50332, -7.90463, 0.629427]; r = [1/3, 2/3, 1.0, 4/3, 5/3];
    rho_v = rc * exp(sum(c .* (y .^ r)));
    s = [1/3, 2/3, 1.0, 4/3];
    h_l = (-200.0 + sum([116.043, -917.225, 794.779, -589.587] .* (x .^ s))) * 1e3;
    h_v = (-200.0 + sum([440.055, -459.701, 434.081, -485.338] .* (x .^ s))) * 1e3;
    v_l = 1.0/rho_l; v_v = 1.0/rho_v; h_lv = h_v - h_l; u_l = h_l - P_sat*v_l;
end
