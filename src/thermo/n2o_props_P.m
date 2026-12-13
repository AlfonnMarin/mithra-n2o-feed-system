function [T_sat, rho_l, rho_v, h_l, h_v, s_l, s_v] = n2o_props_P(P, FS)
%N2O_PROPS_P Propiedades de saturacion del N2O en funcion de P (interpolacion en tabla).
%   Admite P como vector columna. Una sola llamada a interp1 para todas las propiedades.
    Tab = FS.N2O.Tab;
    Pq = min(max(P(:), Tab.P(1)), Tab.P(end));
    M = interp1(Tab.P, Tab.M_P, Pq, 'linear');
    T_sat = M(:,1); rho_l = M(:,2); rho_v = M(:,3); h_l = M(:,4); h_v = M(:,5); s_l = M(:,6); s_v = M(:,7);
end
