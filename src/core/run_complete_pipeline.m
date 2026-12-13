function out = run_complete_pipeline(CFG, build_slx, opts)
%RUN_COMPLETE_PIPELINE Pipeline completo: estructura FS, simulaciones, barrido, Simulink y figuras.
%   OUT = RUN_COMPLETE_PIPELINE(CFG, BUILD_SLX) ejecuta el analisis completo con la configuracion
%   CFG (ver fs_default_config). Si BUILD_SLX es true, genera build/FS_Simulink.slx, lo simula y
%   lo compara con el simulador MATLAB.
%
%   OUT = RUN_COMPLETE_PIPELINE(CFG, BUILD_SLX, OPTS) admite opciones:
%       OPTS.plot           (true)  dibuja las figuras de resultados
%       OPTS.open_model     (true)  abre el .slx en pantalla tras generarlo
%       OPTS.to_workspace   (true)  copia CFG, FS, Sim50, Burn50 y SlxCmp al workspace base
%
%   OUT contiene: ok, msg, CFG (con la carga ajustada si procede), fill (aviso de llenado),
%   FS, Sim50, Burn50, Sw (barrido de orificios), Cmp (comparacion con Simulink) y
%   summary (magnitudes principales del ensayo, ver seccion 8 del README).
    if nargin < 2 || isempty(build_slx), build_slx = false; end
    if nargin < 3, opts = struct(); end
    opts = fill_defaults(opts, struct('plot', true, 'open_model', true, 'to_workspace', true));

    out = struct('ok', false, 'CFG', CFG, 'fill', [], 'msg', '', 'FS', [], 'Sim50', [], ...
                 'Burn50', [], 'Sw', [], 'Cmp', [], 'summary', []);
    paths = fs_paths();

    clear get_fs;
    FS = build_fs_struct(CFG);
    out.fill = FS.Tank.fill;
    print_fill_report(FS.Tank.fill);
    if strcmp(FS.Tank.fill.status, 'blocked')
        out.msg = FS.Tank.fill.msg;
        fprintf(2, '      >> Simulacion NO ejecutada: corrige m_tot, T0 o V_tank.\n');
        return;
    end

    CFG.Tank.m_tot0_50 = FS.Tank.m_tot0_50;     % por si la carga se ha ajustado
    out.CFG = CFG;
    if ~isfolder(paths.build), mkdir(paths.build); end
    save(paths.data_file, 'FS');
    clear get_fs;
    FS = get_fs();
    out.FS = FS;
    if opts.to_workspace
        assignin('base', 'CFG', CFG);
        assignin('base', 'FS', FS);
    end

    fprintf('      Tanque: V = %.1f L | Carga = %.2f kg (F = %.3f kg/L) | T0 = %.1f °C\n', ...
        FS.Tank.V_tank_L, FS.Tank.m_tot0_50, FS.Tank.fill_factor_50, FS.Tank.T0_C);
    fprintf('      Estado inicial: m_l0 = %.3f kg (%.1f%% vol) | m_v0 = %.3f kg | vapor = %.2f L | P_sat0 = %.2f bar\n', ...
        FS.Tank.ml0_50, FS.Tank.vol_liq_frac0*100, FS.Tank.mv0_50, FS.Tank.V_ullage0_L, FS.Tank.P_sat0/1e5);
    if FS.Model.line_flashing
        fprintf('      Modelo de linea: (b) flashing isoentalpico en equilibrio a lo largo de la linea\n');
    else
        fprintf('      Modelo de linea: (a) liquido sin flashing en linea; flashing solo en el inyector (Dyer clasico)\n');
    end

    if build_slx
        build_fs_simulink_model(FS, opts.open_model);
    else
        fprintf('[2/5] Construccion de Simulink desactivada.\n');
    end

    fprintf('[3/5] Ejecutando simulacion de secuencia completa y transitorio de descarga...\n');
    Sim50  = run_fs_simulation(FS, FS.Tank.m_tot0_50, FS.Seq.t_end, FS.Seq.dt, true);
    Burn50 = run_fs_simulation(FS, FS.Tank.m_tot0_50, 5.0, FS.Seq.dt, false);

    % Simulacion auxiliar para tanque pequeno de ensayo (3 kg):
    % Burn03 = run_fs_simulation(FS, FS.Tank.m_tot0_3, 5.0, FS.Seq.dt, false);

    % Valores medios en ventana estacionaria de combustion
    t_start_burn = FS.Seq.t_XV1_on + FS.Post.t_settle;
    t_end_burn   = FS.Seq.t_XV1_off;
    idx_est_nom  = (Sim50.t >= t_start_burn) & (Sim50.t <= t_end_burn);
    if ~any(idx_est_nom), idx_est_nom = Sim50.mdot_inj > 1e-3; end

    mdot_nom_actual = mean(Sim50.mdot_inj(idx_est_nom));
    Pinj_nom_actual = mean(Sim50.P_inj_in(idx_est_nom)) / 1e5;
    dPinj_nom_pct   = mean(Sim50.dP_inj(idx_est_nom) ./ max(1e5, Sim50.P_c(idx_est_nom))) * 100;
    Tout_cea_actual = mean(Sim50.T_inj_out_C(idx_est_nom), 'omitnan');
    xout_cea_actual = mean(Sim50.x_inj_out(idx_est_nom), 'omitnan') * 100;

    k_on  = find(Sim50.t >= FS.Seq.t_XV1_on, 1, 'first');
    k_off = find(Sim50.t <= t_end_burn, 1, 'last');
    ib    = (Sim50.t >= FS.Seq.t_bleed_on - 0.2) & (Sim50.t <= FS.Seq.t_bleed_off + 0.5);
    m_bleed    = trapz(Sim50.t(ib), Sim50.mdot_vent(ib));
    m_vent_tot = trapz(Sim50.t, Sim50.mdot_vent);
    m_N2_tot   = trapz(Sim50.t, Sim50.mdot_purge);
    m_inj_tot  = trapz(Sim50.t, Sim50.mdot_inj);
    [err_m, err_E_pct] = tank_balance_check(FS, Sim50, FS.Seq.dt);

    fprintf('[4/5] Ejecutando barrido parametrico de orificios (N_orif = %d..%d)...\n', ...
        CFG.Sweep.N_range(1), CFG.Sweep.N_range(end));

    Sw.N_vec       = CFG.Sweep.N_range;
    Sw.mdot_med    = zeros(size(Sw.N_vec));
    Sw.mdot_max    = zeros(size(Sw.N_vec));
    Sw.Pinj_med    = zeros(size(Sw.N_vec));
    Sw.dPinj_ratio = zeros(size(Sw.N_vec));
    t_end_sweep    = min(FS.Seq.t_end, FS.Seq.t_XV1_off + 0.05);   % solo hace falta llegar al fin de combustion

    for i = 1:numel(Sw.N_vec)
        FS_i = FS;
        FS_i.Inj.N_orif = Sw.N_vec(i);
        FS_i.Inj.A = FS_i.Inj.N_orif * pi * (FS_i.Inj.d_orif^2) / 4;

        Sim_i = run_fs_simulation(FS_i, FS_i.Tank.m_tot0_50, t_end_sweep, FS.Seq.dt, true);
        idx_est = (Sim_i.t >= t_start_burn) & (Sim_i.t <= t_end_burn);
        if ~any(idx_est), idx_est = Sim_i.mdot_inj > 1e-3; end
        if ~any(idx_est), idx_est = true(size(Sim_i.t)); end

        Sw.mdot_med(i)    = mean(Sim_i.mdot_inj(idx_est));
        Sw.mdot_max(i)    = max(Sim_i.mdot_inj(idx_est));
        Sw.Pinj_med(i)    = mean(Sim_i.P_inj_in(idx_est)) / 1e5;
        Sw.dPinj_ratio(i) = mean(Sim_i.dP_inj(idx_est) ./ max(1e5, Sim_i.P_c(idx_est))) * 100;
    end

    [mu, iu] = unique(Sw.mdot_med);
    if numel(mu) >= 2
        N_interp = interp1(mu, Sw.N_vec(iu), CFG.Sweep.mdot_obj, 'linear', 'extrap');
    else
        N_interp = NaN;
    end
    [~, Sw.idx_best] = min(abs(Sw.mdot_med - CFG.Sweep.mdot_obj));
    ib_s = Sw.idx_best;

    fprintf('\n--- RESUMEN CONFIGURACION ACTUAL (CFG: N_orif = %d, d = %.2f mm, Cd = %.2f) ---\n', ...
        FS.Inj.N_orif, FS.Inj.d_orif*1e3, FS.Inj.Cd);
    fprintf('  Area total de inyeccion      : %.4f mm^2\n', FS.Inj.A * 1e6);
    fprintf('  Gasto masico medio           : %.4f kg/s (%.1f g/s)\n', mdot_nom_actual, mdot_nom_actual*1000);
    fprintf('  Presion entrada inyector     : %.2f bar (dP_inj/Pc = %.1f%%)\n', Pinj_nom_actual, dPinj_nom_pct);
    fprintf('  Salida inyector (datos CEA)  : T_out = %.2f °C (%.2f K) | Titulo vapor x = %.1f%%\n', ...
        Tout_cea_actual, Tout_cea_actual + 273.15, xout_cea_actual);
    if ~isempty(k_on) && ~isempty(k_off) && k_off > k_on
        fprintf('  Tanque durante combustion    : dT = %+.2f K | P_tank %.2f -> %.2f bar\n', ...
            Sim50.T_C(k_off) - Sim50.T_C(k_on), Sim50.P_tank(k_on)/1e5, Sim50.P_tank(k_off)/1e5);
    end
    fprintf('  N2O inyectado / venteado     : %.3f kg / %.3f kg (bleed SV-2: %.3f kg)\n', m_inj_tot, m_vent_tot, m_bleed);
    fprintf('  N2 de purga consumido        : %.4f kg\n', m_N2_tot);
    fprintf('  Balance del tanque           : error masa = %.1e kg | error energia = %.3f%% (escala m_out*h_lv)\n', ...
        err_m, err_E_pct);
    fprintf('  Longitud total tuberia GSE   : %.2f m (L1 = %.2f m, L2 = %.2f m, L3 = %.2f m)\n', ...
        FS.Line.L1 + FS.Line.L2 + FS.Line.L3, FS.Line.L1, FS.Line.L2, FS.Line.L3);
    if min(Sim50.m_l) <= FS.Num.m_l_min
        fprintf(2, '  AVISO: el tanque se ha quedado sin liquido durante la secuencia (m_l <= %.2f kg).\n', FS.Num.m_l_min);
    end

    fprintf('\n--- RESUMEN BARRIDO DE ORIFICIOS (Objetivo = %.0f g/s) ---\n', CFG.Sweep.mdot_obj*1000);
    fprintf('  N_orif continuo interpolado  : %.2f\n', N_interp);
    fprintf('  N_orif entero recomendado    : %d orificios (A_inj = %.3f mm^2)\n', ...
        Sw.N_vec(ib_s), Sw.N_vec(ib_s) * pi * (FS.Inj.d_orif^2) / 4 * 1e6);
    fprintf('  Gasto medio con N_orif = %d  : %.4f kg/s (%.1f g/s)\n', ...
        Sw.N_vec(ib_s), Sw.mdot_med(ib_s), Sw.mdot_med(ib_s)*1000);
    fprintf('  Presion entrada inyector     : %.2f bar (dP_inj/Pc = %.1f%%)\n\n', ...
        Sw.Pinj_med(ib_s), Sw.dPinj_ratio(ib_s));

    Sw.N_interp = N_interp;

    Cmp = [];
    if build_slx
        Cmp = compare_simulink_vs_matlab(FS, Sim50);
    end

    if opts.to_workspace
        assignin('base', 'Sim50', Sim50);
        assignin('base', 'Burn50', Burn50);
        if build_slx, assignin('base', 'SlxCmp', Cmp); end
    end

    if opts.plot
        plot_all_figures(FS, CFG, Sim50, Burn50, Sw, Cmp);
    end

    out.Sim50 = Sim50; out.Burn50 = Burn50; out.Sw = Sw; out.Cmp = Cmp;
    out.summary = struct( ...
        'mdot_nom',     mdot_nom_actual, ...      % gasto medio en combustion [kg/s]
        'P_inj_in_bar', Pinj_nom_actual, ...      % presion media a la entrada del inyector [bar]
        'dPinj_Pc_pct', dPinj_nom_pct, ...        % dP_iny / Pc [%]
        'T_out_C',      Tout_cea_actual, ...      % temperatura a la salida del inyector [°C]
        'x_out_pct',    xout_cea_actual, ...      % titulo de vapor a la salida del inyector [%]
        'm_inj',        m_inj_tot, ...            % N2O inyectado [kg]
        'm_vent',       m_vent_tot, ...           % N2O venteado [kg]
        'm_bleed',      m_bleed, ...              % N2O venteado en el cebado [kg]
        'm_N2',         m_N2_tot, ...             % N2 de purga [kg]
        'err_mass',     err_m, ...                % error del balance de masa del tanque [kg]
        'err_energy_pct', err_E_pct, ...          % error del balance de energia del tanque [%]
        'N_interp',     N_interp, ...             % numero de orificios interpolado para el objetivo [-]
        'N_best',       Sw.N_vec(ib_s));          % numero entero de orificios mas cercano al objetivo [-]
    out.ok = true;
    fprintf('Ejecucion finalizada correctamente.\n');
end

function s = fill_defaults(s, d)
    f = fieldnames(d);
    for i = 1:numel(f)
        if ~isfield(s, f{i}) || isempty(s.(f{i}))
            s.(f{i}) = d.(f{i});
        end
    end
end
