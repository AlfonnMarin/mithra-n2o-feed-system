function FS = build_fs_struct(CFG)
%BUILD_FS_STRUCT Construye la estructura derivada FS (geometria, tablas, estado inicial) desde CFG.
    FS.Model = CFG.Model;
    FS.Num   = CFG.Num;
    FS.Post  = CFG.Post;

    FS.N2O.T_crit   = 309.57;
    FS.N2O.P_crit   = 7.251e6;
    FS.N2O.rho_crit = 452.0;

    FS.Tank.V_tank_L        = CFG.Tank.V_tank_L;
    FS.Tank.V_tank_m3       = CFG.Tank.V_tank_L * 1e-3;
    FS.Tank.T0_C            = CFG.Tank.T0_C;
    FS.Tank.T0              = CFG.Tank.T0_C + 273.15;
    FS.Tank.m_tot0_3        = CFG.Tank.m_tot0_3;
    FS.Tank.ullage_min_frac = CFG.Tank.ullage_min_frac;
    FS.Tank.overfill_action = CFG.Tank.overfill_action;

    % Comprobacion de llenado ANTES de calcular el estado inicial (no se inventa volumen)
    [fst, m_used] = check_tank_fill(FS, CFG.Tank.m_tot0_50);
    FS.Tank.fill           = fst;
    FS.Tank.m_tot0_50      = m_used;
    FS.Tank.fill_factor_50 = m_used / FS.Tank.V_tank_L;
    if strcmp(fst.status, 'blocked')
        return;
    end

    [ml0, mv0] = fs_tank_init(FS, m_used);
    [P_sat0, ~, vl0, vv0] = n2o_props(FS.Tank.T0, FS);
    FS.Tank.P_sat0        = P_sat0;
    FS.Tank.ml0_50        = ml0;
    FS.Tank.mv0_50        = mv0;
    FS.Tank.x_vap0        = mv0 / (ml0 + mv0);
    FS.Tank.vol_liq_frac0 = (ml0 * vl0) / FS.Tank.V_tank_m3;
    FS.Tank.V_ullage0_L   = mv0 * vv0 * 1e3;

    FS.Line.OD_in  = CFG.Line.OD_in;
    FS.Line.tw_in  = CFG.Line.tw_in;
    FS.Line.ID_in  = CFG.Line.OD_in - 2.0 * CFG.Line.tw_in;
    FS.Line.D      = FS.Line.ID_in * 0.0254;
    FS.Line.A      = pi * (FS.Line.D^2) / 4;
    FS.Line.L1     = CFG.Line.L1; FS.Line.f1 = CFG.Line.f1;
    FS.Line.L2     = CFG.Line.L2; FS.Line.f2 = CFG.Line.f2;
    FS.Line.L3     = CFG.Line.L3; FS.Line.f3 = CFG.Line.f3;
    FS.Line.V_trap = FS.Line.A * FS.Line.L2;        % volumen atrapado entre PV-1 y XV-1 [m^3]

    FS.Valves         = CFG.Valves;
    FS.Valves.K_cv_SI = 6894.75729 * (15850.32314^2) / 1000.0;   % dP[Pa] = K*mdot^2/(rho*Cv^2)

    FS.Inj.Cd     = CFG.Inj.Cd;
    FS.Inj.N_orif = CFG.Inj.N_orif;
    FS.Inj.d_orif = CFG.Inj.d_orif;
    FS.Inj.A      = FS.Inj.N_orif * pi * (FS.Inj.d_orif^2) / 4;

    FS.Chamber = CFG.Chamber;
    FS.Purge   = CFG.Purge;
    FS.Seq     = CFG.Seq;

    % Tabla precalculada de propiedades de saturacion del N2O
    T_grid = linspace(FS.Num.T_tab_min, FS.N2O.T_crit - FS.Num.dT_tab_crit, FS.Num.N_tab);
    nT = numel(T_grid);
    P_g = zeros(1, nT); rl_g = zeros(1, nT); vv_g = zeros(1, nT);
    hl_g = zeros(1, nT); hlv_g = zeros(1, nT);
    for idx = 1:nT
        [P_g(idx), rl_g(idx), ~, vv_g(idx), hl_g(idx), hlv_g(idx), ~] = n2o_props(T_grid(idx), FS);
    end
    ds_l = (gradient(hl_g, T_grid) - (1 ./ rl_g) .* gradient(P_g, T_grid)) ./ T_grid;
    s_l  = cumtrapz(T_grid, ds_l);
    s_v  = s_l + hlv_g ./ T_grid;

    FS.N2O.Tab.T     = T_grid(:);
    FS.N2O.Tab.P     = P_g(:);
    FS.N2O.Tab.rho_l = rl_g(:);
    FS.N2O.Tab.rho_v = 1 ./ vv_g(:);
    FS.N2O.Tab.h_l   = hl_g(:);
    FS.N2O.Tab.h_v   = hl_g(:) + hlv_g(:);
    FS.N2O.Tab.s_l   = s_l(:);
    FS.N2O.Tab.s_v   = s_v(:);
    % Matrices para interpolar todas las propiedades con una sola llamada a interp1
    FS.N2O.Tab.M_P  = [FS.N2O.Tab.T, FS.N2O.Tab.rho_l, FS.N2O.Tab.rho_v, FS.N2O.Tab.h_l, ...
                       FS.N2O.Tab.h_v, FS.N2O.Tab.s_l, FS.N2O.Tab.s_v];
    FS.N2O.Tab.M_hl = [FS.N2O.Tab.P, FS.N2O.Tab.s_l, FS.N2O.Tab.T, FS.N2O.Tab.rho_l];
end
