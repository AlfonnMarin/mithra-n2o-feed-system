function [dx, Y] = fs_eval_chain(t, x, FS, use_sequence)
%FS_EVAL_CHAIN Evalua la cadena de bloques en el mismo orden que el modelo de Simulink.
    % Evalua la cadena de bloques EXACTAMENTE en el mismo orden y con las mismas entradas que el .slx.
    if use_sequence
        e = sim_ecu(t, FS);                              % [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2]
    else
        e = [1.0; 1.0; 0.0; 0.0; FS.Chamber.Pc_nom; 0.0];
    end
    m_inj = x(4); m_vent = x(5); P_trap = x(6);

    m_line   = sim_line_flow([m_inj; m_vent; e(1)], FS);
    tk       = sim_tank_node([m_line; x(1); x(2); x(3)], FS);
    S0       = tk(4:9);
    [S1, d1] = sim_seg1([S0; m_line], FS);
    [S2, d2] = sim_seg2_pv1([S1; e(1); m_line; P_trap; e(6)], FS);
    [o3, d3] = sim_seg3_tube2([S2; e(1); e(2); e(3); e(4); e(6); e(5); m_line; m_inj; m_vent; P_trap], FS);
    S3       = o3(1:6);
    [S4, d4] = sim_seg4_xv1([S3; e(2); e(1); m_inj; e(5)], FS);
    oi       = sim_injector([S4; e(5); m_vent], FS);

    tau = FS.Num.tau_mdot;
    dx  = [tk(1:3); (oi(1) - m_inj) / tau; (o3(7) - m_vent) / tau; o3(8)];

    Y.e = e; Y.m_line = m_line;
    Y.mdot_tank = -(tk(2) + tk(3)); Y.mdot_evap = tk(3);
    Y.S0 = S0; Y.S1 = S1; Y.S2 = S2; Y.S3 = S3; Y.S4 = S4;
    Y.inj = oi; Y.inj_active = oi(7) > 0.5;
    Y.m_purge = o3(9); Y.m_out_trap = o3(10);
    Y.v_tubes = [d1.v, d3.v, d4.v];
    Y.P_profile = [S0(1), d1.P(1), d1.P(2), d2.P(1), d2.P(2), S3(1), d4.P(1), d4.P(2), d4.P(3), e(5)];
    Y.T_inj_in = NaN; Y.alpha_inj = 0.0;
    if Y.inj_active
        [Tsat4, ~, rv4] = n2o_props_P(S4(1), FS);
        if FS.Model.line_flashing
            Y.T_inj_in = Tsat4;
        else
            Y.T_inj_in = x(1);                            % liquido congelado: temperatura del tanque
        end
        Y.alpha_inj = min(1, S4(3) * S4(4) / rv4);
    end
end
