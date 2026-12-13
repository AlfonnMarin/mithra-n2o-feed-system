function u_out = sim_ecu(t, FS)
%SIM_ECU Bloque ECU: secuencia de valvulas, presion de camara y fraccion de N2.
    % u_out = [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2]  (aperturas 0..1; SV-2 es NO: abierta = 1)
    if nargin < 2, FS = get_fs(); end
    sq = FS.Seq; w = FS.Valves.tau_act / FS.Valves.gate_sharpness;
    s = @(ton, toff) max(0, min(1, 1/(1 + exp(-(t - ton)/w)) - 1/(1 + exp(-(t - toff)/w))));
    u_PV1 = s(sq.t_PV1_on, sq.t_PV1_off);
    u_XV1 = max(s(sq.t_XV1_on, sq.t_XV1_off), s(sq.t_purge_on, sq.t_purge_off));
    bleed_pulse = s(sq.t_bleed_on, sq.t_bleed_off);
    vent_post   = s(sq.t_SV2_vent, sq.t_purge_on);
    fail_safe   = 1.0 - s(sq.t_PV1_on, sq.t_purge_off);
    u_SV2 = max(0, min(1, max([fail_safe, vent_post, bleed_pulse])));
    u_SV1 = s(sq.t_purge_on, sq.t_purge_off);
    Pc = FS.Chamber.P_atm + (FS.Chamber.Pc_nom - FS.Chamber.P_atm) * s(sq.t_XV1_on + FS.Chamber.t_Pc_delay_on, sq.t_XV1_off + FS.Chamber.t_Pc_delay_off);
    f_N2 = s(sq.t_purge_on, Inf);
    u_out = [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2];
end
