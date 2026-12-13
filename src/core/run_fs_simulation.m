function Res = run_fs_simulation(FS, m_tot0, t_end, dt, use_sequence)
%RUN_FS_SIMULATION Integra el sistema completo con Euler explicito (equivalente a Simulink ode1).
    % Integracion Euler explicita (identica a Simulink con solver 'ode1' y paso dt).
    % Estados: x = [T; m_l; m_v; mdot_iny; mdot_vent; P_atrapada]
    t_vec = (0:dt:t_end)';
    N = numel(t_vec);

    [ml, mv] = fs_tank_init(FS, m_tot0);
    x = [FS.Tank.T0; ml; mv; 0.0; 0.0; FS.Chamber.P_atm];

    Res.t = t_vec;
    fields = {'T_K','T_C','T_inj_in_C','T_inj_out_C','x_inj_out', ...
              'm_l','m_v','P_tank','rho_l','P_node1','P_node2','P_node3','P_trap', ...
              'P_inj_in','P_c','dP_line','dP_inj','mdot_inj','mdot_target','mdot_SPI','mdot_HEM', ...
              'kappa_dyer','x_node1','x_node2','x_node3','x_inj_in','alpha_inj', ...
              'mdot_evap','mdot_tank','mdot_line','mdot_vent','mdot_purge','mdot_out_trap', ...
              'v_line','v_inj','u_PV1','u_XV1','u_SV2','u_SV1','f_N2'};
    for f = 1:numel(fields)
        Res.(fields{f}) = zeros(N, 1);
    end
    Res.dP_breakdown_nom = zeros(1, 8);
    Res.P_profile_nom    = zeros(1, 10);

    t_nom = FS.Seq.t_XV1_on + FS.Post.t_nom_after;
    nom_captured = false;

    for k = 1:N
        tk = t_vec(k);
        [dx, Y] = fs_eval_chain(tk, x, FS, use_sequence);
        e = Y.e;

        Res.T_K(k) = x(1); Res.T_C(k) = x(1) - 273.15;
        Res.m_l(k) = x(2); Res.m_v(k) = x(3);
        Res.mdot_inj(k) = x(4); Res.mdot_vent(k) = x(5); Res.P_trap(k) = x(6);
        Res.mdot_line(k) = Y.m_line; Res.mdot_tank(k) = Y.mdot_tank; Res.mdot_evap(k) = Y.mdot_evap;
        Res.mdot_target(k) = Y.inj(1);
        Res.P_tank(k) = Y.S0(1); Res.rho_l(k) = Y.S0(4);
        Res.P_node1(k) = Y.S1(1); Res.P_node2(k) = Y.S2(1); Res.P_node3(k) = Y.S3(1);
        Res.x_node1(k) = Y.S1(3); Res.x_node2(k) = Y.S2(3); Res.x_node3(k) = Y.S3(3);
        Res.P_inj_in(k) = Y.S4(1);
        Res.P_c(k) = e(5);
        Res.u_PV1(k) = e(1); Res.u_XV1(k) = e(2); Res.u_SV2(k) = e(3); Res.u_SV1(k) = e(4); Res.f_N2(k) = e(6);
        Res.mdot_purge(k) = Y.m_purge; Res.mdot_out_trap(k) = Y.m_out_trap;
        Res.v_line(k) = max(Y.v_tubes);

        if Y.inj_active
            Res.dP_inj(k)      = Y.S4(1) - e(5);
            Res.dP_line(k)     = Y.S0(1) - Y.S4(1);
            Res.x_inj_in(k)    = Y.S4(3);
            Res.alpha_inj(k)   = Y.alpha_inj;
            Res.mdot_SPI(k)    = Y.inj(2);
            Res.mdot_HEM(k)    = Y.inj(3);
            Res.kappa_dyer(k)  = Y.inj(4);
            Res.x_inj_out(k)   = Y.inj(5);
            Res.T_inj_out_C(k) = Y.inj(6) - 273.15;
            Res.T_inj_in_C(k)  = Y.T_inj_in - 273.15;
            Res.v_inj(k)       = x(4) / (Y.S4(4) * FS.Inj.A);
        else
            Res.T_inj_in_C(k)  = x(1) - 273.15;
            Res.T_inj_out_C(k) = NaN;
            Res.x_inj_out(k)   = NaN;
        end

        if use_sequence && ~nom_captured && (tk >= t_nom) && Y.inj_active
            Res.P_profile_nom    = Y.P_profile;
            Res.dP_breakdown_nom = -diff(Y.P_profile(1:9));
            nom_captured = true;
        end

        if k < N
            x = x + dt * dx;
            x(6) = max(FS.Chamber.P_atm, x(6));       % = integrador limitado de Simulink
        end
    end
end
