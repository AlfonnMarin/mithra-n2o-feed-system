function dP_ch = fs_choke_dp_liq(P1, FS)
%FS_CHOKE_DP_LIQ Salto de presion maximo en liquido antes de flujo critico (IEC 60534-2-1).
    % dP_ch = FL^2*(P1 - FF*Pv), FF = 0.96 - 0.28*sqrt(Pv/Pc). Entrada saturada o metaestable: Pv_eff = P1.
    FF = 0.96 - 0.28 * sqrt(max(0, P1) / FS.N2O.P_crit);
    dP_ch = FS.Valves.FL^2 * max(0, P1 - FF * P1);
end
