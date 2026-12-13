function [dP, m_max] = fs_valve(mdot, rho, Cv_eff, P1, FS)
%FS_VALVE Valvula en linea: perdida de carga por Cv y gasto maximo por flujo critico.
    Cv_eff = max(Cv_eff, 1e-9);
    dP = FS.Valves.K_cv_SI * mdot^2 / (rho * Cv_eff^2);
    m_max = Cv_eff * sqrt(rho * fs_choke_dp_liq(P1, FS) / FS.Valves.K_cv_SI);
end
