function mdot = fs_orifice_flow(R, rho, dP, FS)
%FS_ORIFICE_FLOW Ley de orificio generica dP = R*mdot^2/rho, regularizada cerca de dP = 0.
    dP = max(0, dP);
    mdot = sqrt(max(0, rho) / R) * dP / (dP^2 + FS.Num.dP_reg^2)^0.25;
end
