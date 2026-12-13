%% FS_Master_Simulink_v3.m  (v3.1)
% Simulador del Sistema de Alimentacion de N2O (Banco de Ensayos PARANOX Mk-1)
% Modelo acoplado 0D/1D:
%   - Tanque bifasico saturado 0D [T, m_l, m_v] en recipiente de volumen fijo (50 L).
%     Balance de masa + volumen + energia (corregido: independiente de la referencia de entalpia).
%   - Linea 1D cuasi-estacionaria con estado de corriente S = [P, h, x, rho, mdot_cap_linea, mdot_cap_iny]:
%       (a) por defecto: liquido "congelado" sin flashing en la linea (rho = rho_l del tanque en todos
%           los elementos); el flashing ocurre solo en el inyector (modelo clasico de Dyer).
%       (b) opcional (CFG.Model.line_flashing = true): flashing isoentalpico en equilibrio a lo largo
%           de la linea (densidad de mezcla en cada elemento; en Dyer P_v = P_entrada -> kappa = 1).
%   - Valvulas por Cv con limite de flujo critico IEC 60534 (FL).
%   - Colector PV-1 -> XV-1 con presion atrapada, venteo SV-2 (Cv_SV2) y purga de N2 SV-1 (Cv_SV1).
%   - Placa inyectora: modelo de Dyer (ponderacion SPI + HEM).
%   - Modelo Simulink (.slx) construido con LAS MISMAS funciones de bloque que el simulador MATLAB
%     y verificado al final con sim() (con 'ode1' y el mismo dt las curvas coinciden a nivel de redondeo).
%   - Ventana interactiva de edicion de parametros (GUI).
%
% Requiere MATLAB R2018b o superior (cadenas "...", uialert, xline/yline/sgtitle) y Simulink para el .slx.

clear; clc; close all;
clear functions;

fprintf('========================================================================\n');
fprintf('  SISTEMA DE ALIMENTACION N2O - SIMULADOR INTEGRADO (v3.1)\n');
fprintf('========================================================================\n');
fprintf('[1/5] Generando funciones auxiliares y tabla termodinamica de N2O...\n');

%% ========================================================================
%  1. PARAMETROS DE DISENO EDITABLES (FUENTE UNICA DE VERDAD: CFG)
%  ========================================================================
% --- Condiciones iniciales del tanque de N2O (botella comercial de 50 L) ---
CFG.Tank.V_tank_L        = 50.0;       % Capacidad interna / volumen de agua [L]
CFG.Tank.T0_C            = 25.0;       % Temperatura inicial del fluido [°C]
CFG.Tank.m_tot0_50       = 35.0;       % Carga nominal botella 50 L [kg] (F = 0.70 kg/L -> camara de vapor real a 25 °C)
CFG.Tank.m_tot0_3        = 3.0;        % Carga tanque pequeno de ensayo [kg] (opcional)
CFG.Tank.ullage_min_frac = 0.03;       % Fraccion minima de volumen de vapor admitida / usada al ajustar [-]
CFG.Tank.overfill_action = 'adjust';   % Si la carga llena el tanque de liquido: 'adjust' (reduce la carga) | 'block' (no simula)

% --- Linea de alimentacion (tuberia 1/2" OD x 0.049" espesor; trazado GSE) ---
CFG.Line.OD_in = 0.500;            % Diametro exterior [in]
CFG.Line.tw_in = 0.049;            % Espesor de pared [in]
CFG.Line.L1    = 1.20;             % Tramo 1: Tanque/TV -> PV-1 [m]
CFG.Line.f1    = 0.022;            % Factor de friccion Darcy tramo 1 [-]
CFG.Line.L2    = 1.50;             % Tramo 2: PV-1 -> Colector / XV-1 [m] (volumen atrapado = A*L2)
CFG.Line.f2    = 0.022;            % Factor de friccion Darcy tramo 2 [-]
CFG.Line.L3    = 0.80;             % Tramo 3: XV-1 + Latiguillo -> Inyector [m]
CFG.Line.f3    = 0.032;            % Factor de friccion Darcy tramo 3 [-]

% --- Valvulas (coeficientes Cv en gpm/psi^0.5) ---
CFG.Valves.Cv_Manual      = 3.000;  % Valvula manual de tanque (TV)
CFG.Valves.Cv_PV1         = 2.200;  % Valvula neumatica aislamiento principal (PV-1, NC)
CFG.Valves.Cv_CV1         = 1.674;  % Antirretorno 1 tras PV-1 (CV-1)
CFG.Valves.Cv_XV1         = 2.200;  % Valvula principal de descarga (XV-1, NC)
CFG.Valves.Cv_CV2         = 1.674;  % Antirretorno 2 pre-inyector (CV-2)
CFG.Valves.Cv_SV2         = 0.850;  % Solenoide venteo a atmosfera (SV-2, NO)
CFG.Valves.Cv_SV1         = 0.550;  % Solenoide purga de N2 (SV-1, NC)
CFG.Valves.tau_act        = 0.080;  % Tiempo caracteristico de apertura/cierre [s]
CFG.Valves.gate_sharpness = 3.0;    % Ancho de la rampa sigmoide = tau_act / gate_sharpness [-]
CFG.Valves.FL             = 0.88;   % Factor de recuperacion de presion de liquido (IEC 60534) -> flujo critico
CFG.Valves.x_choke_gas    = 0.50;   % dP/P1 maximo en gas (N2 / vapor) antes de flujo critico [-]

% --- Placa inyectora (A_inj calculada automaticamente desde N_orif y d_orif) ---
CFG.Inj.Cd     = 0.80;             % Coeficiente de descarga de orificios [-]
CFG.Inj.N_orif = 18;               % Numero de orificios nominal [-]
CFG.Inj.d_orif = 1.0e-3;           % Diametro de cada orificio [m] (1.0 mm)

% --- Barrido de dimensionado de orificios ---
CFG.Sweep.mdot_obj = 0.400;        % Gasto masico objetivo de oxidante [kg/s] (400 g/s)
CFG.Sweep.N_range  = 4:24;         % Rango de numero de orificios a evaluar

% --- Camara de combustion, purga con N2 y secuencia temporal ---
% Con encendido principal (apertura XV-1) en t = 15.0 s y combustion de 5.0 s:
%   - Apertura anticipada PV-1 a t = 3.0 s (T - 12 s)
%   - Pulso de cebado/bleed SV-2 (abre) entre t = 7.0 s y 8.5 s (T - 8 s a T - 6.5 s)
%   - Ignitor a t = 14.0 s (T - 1.0 s)
%   - Combustion estacionaria de t = 15.0 s a 20.0 s (T = 0 a T + 5.0 s)
%   - Corte PV-1/XV-1 a t = 20.0 s, venteo SV-2 a t = 20.2 s y purga N2 de 24.0 a 32.0 s
CFG.Chamber.Pc_nom         = 30.0e5;     % Presion nominal de camara [Pa] (30 bar)
CFG.Chamber.P_atm          = 1.01325e5;  % Presion atmosferica [Pa]
CFG.Chamber.t_Pc_delay_on  = 0.05;       % Retardo de subida de Pc tras abrir XV-1 [s]
CFG.Chamber.t_Pc_delay_off = 0.02;       % Retardo de caida de Pc tras cerrar XV-1 [s]
CFG.Purge.P_N2      = 8.0e5;       % Presion regulada de linea de purga N2 [Pa] (8 bar)
CFG.Purge.T_N2      = 293.15;      % Temperatura del N2 de purga [K]
CFG.Purge.R_N2      = 296.8;       % Constante del gas N2 [J/(kg K)]
CFG.Seq.t_PV1_on    = 3.0;         % Apertura anticipada PV-1 [s]
CFG.Seq.t_bleed_on  = 7.0;         % Inicio pulso cebado/bleed SV-2 [s]
CFG.Seq.t_bleed_off = 8.5;         % Fin pulso cebado/bleed SV-2 [s]
CFG.Seq.t_ign_on    = 14.0;        % Activacion ignitor [s]
CFG.Seq.t_XV1_on    = 15.0;        % Apertura XV-1 / inicio combustion [s]
CFG.Seq.t_XV1_off   = 20.0;        % Cierre XV-1 / fin combustion [s]
CFG.Seq.t_PV1_off   = 20.0;        % Cierre PV-1 [s]
CFG.Seq.t_SV2_vent  = 20.2;        % Apertura venteo SV-2 post-corte [s]
CFG.Seq.t_purge_on  = 24.0;        % Inicio purga con N2 (SV-1 y XV-1 abiertas) [s]
CFG.Seq.t_purge_off = 32.0;        % Fin purga con N2 y retorno a Fail-Safe [s]
CFG.Seq.t_end       = 35.0;        % Duracion total de secuencia [s]
CFG.Seq.dt          = 0.005;       % Paso temporal de integracion [s] (MATLAB y Simulink)

% --- Hipotesis del modelo de linea ---
CFG.Model.line_flashing = false;   % false: (a) liquido sin flashing en linea | true: (b) flashing en equilibrio

% --- Parametros numericos (antes constantes ocultas en el codigo) ---
CFG.Num.tau_mdot       = 0.015;    % Filtro de 1er orden que rompe el bucle algebraico mdot <-> perdidas [s]
CFG.Num.tau_trap_track = 0.020;    % Seguimiento de P_colector por el estado P_atrapada con PV-1 abierta [s]
CFG.Num.u_open         = 0.01;     % Umbral de apertura para considerar una valvula abierta [-]
CFG.Num.N_hem          = 40;       % Puntos del barrido de presion para el gasto critico HEM [-]
CFG.Num.dT_fd          = 1.0e-4;   % Paso de diferencias finitas en derivadas termodinamicas [K]
CFG.Num.m_l_min        = 0.05;     % Masa liquida minima: por debajo se corta el flujo (tanque vacio) [kg]
CFG.Num.dP_reg         = 5.0e3;    % Regularizacion de la ley de orificio cerca de dP = 0 [Pa]
CFG.Num.dP_kappa_min   = 1.0e3;    % Denominador minimo en el kappa de Dyer [Pa]
CFG.Num.beta_min       = 1.0e-8;   % Compresibilidad minima del contenido atrapado [1/Pa]
CFG.Num.T_tab_min      = 185.0;    % Extremo inferior de la tabla de saturacion [K] (P_sat ~ 1.03 bar)
CFG.Num.dT_tab_crit    = 0.6;      % Margen bajo T_crit para el extremo superior de la tabla [K]
CFG.Num.N_tab          = 250;      % Puntos de la tabla de saturacion [-]
CFG.Num.m_cap_inf      = 1.0e3;    % Valor "sin limite" del gasto maximo por flujo critico [kg/s]
CFG.Num.slx_solver     = 'ode1';   % 'ode1' (paso fijo = dt -> coincidencia exacta) | 'ode23t' (paso variable)
CFG.Num.slx_tol_rel    = 1.0e-6;   % Tolerancia relativa MATLAB vs Simulink con ode1 [-]
CFG.Num.slx_tol_rel_var = 2.0e-2;  % Tolerancia relativa MATLAB vs Simulink con paso variable [-]

% --- Post-proceso ---
CFG.Post.t_settle    = 0.2;        % Margen tras abrir XV-1 antes de promediar [s]
CFG.Post.t_nom_after = 2.25;       % Instante del punto nominal (perfil de presiones) tras abrir XV-1 [s]

% --- Opciones de ejecucion ---
BUILD_SIMULINK = true;             % true: genera FS_Simulink.slx, lo simula con sim() y lo compara
OPEN_PARAM_GUI = true;             % true: abre ventana interactiva de parametros

%% ========================================================================
%  2. GENERACION DE ARCHIVOS AUXILIARES Y EJECUCION DEL PIPELINE
%  ========================================================================
write_all_helper_files();
rehash;

pipe_info = run_complete_pipeline(CFG, BUILD_SIMULINK);

if OPEN_PARAM_GUI
    open_parameter_editor_gui(pipe_info.CFG, BUILD_SIMULINK, pipe_info.fill);
end

%% ========================================================================
%  PIPELINE MAESTRO DE CALCULO, SIMULINK Y VISUALIZACION
%  ========================================================================
function out = run_complete_pipeline(CFG, build_slx)
    out = struct('ok', false, 'CFG', CFG, 'fill', [], 'msg', '');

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
    save('fs_data.mat', 'FS');
    clear get_fs;
    FS = get_fs();
    assignin('base', 'CFG', CFG);
    assignin('base', 'FS', FS);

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
        build_fs_simulink_model(FS);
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

    assignin('base', 'Sim50', Sim50);
    assignin('base', 'Burn50', Burn50);

    Cmp = [];
    if build_slx
        Cmp = compare_simulink_vs_matlab(FS, Sim50);
        assignin('base', 'SlxCmp', Cmp);
    end

    plot_all_figures(FS, CFG, Sim50, Burn50, Sw, Cmp);
    out.ok = true;
    fprintf('Ejecucion finalizada correctamente.\n');
end

function print_fill_report(fst)
    switch fst.status
        case 'ok'
            return;
        case 'low_ullage'
            hdr = '  AVISO DE LLENADO';
        case 'adjusted'
            hdr = '  AVISO: TANQUE LLENO DE LIQUIDO -> CARGA AJUSTADA';
        otherwise
            hdr = '  ERROR: CARGA NO VALIDA -> SIMULACION BLOQUEADA';
    end
    bar_line = repmat('!', 1, 72);
    fprintf(2, '\n  %s\n%s\n', bar_line, hdr);
    fprintf(2, '  %s\n', strrep(fst.msg, char(10), [char(10) '  ']));
    fprintf(2, '  %s\n\n', bar_line);
end

function [err_m, err_E_pct] = tank_balance_check(FS, Res, dt)
    % Comprueba a posteriori la conservacion de masa y energia del tanque (deberian ser ~0).
    N  = numel(Res.t);
    U  = zeros(N, 1); hl = zeros(N, 1); hlv = zeros(N, 1);
    for k = 1:N
        [P, ~, ~, vv, hl(k), hlv(k), ul] = n2o_props(Res.T_K(k), FS);
        uv   = hl(k) + hlv(k) - P*vv;
        U(k) = Res.m_l(k)*ul + Res.m_v(k)*uv;
    end
    m      = Res.m_l + Res.m_v;
    m_out  = dt * sum(Res.mdot_tank(1:N-1));
    H_out  = dt * sum(Res.mdot_tank(1:N-1) .* hl(1:N-1));
    err_m  = (m(1) - m(N)) - m_out;
    escala = max(m_out * hlv(1), eps);
    err_E_pct = ((U(1) - U(N)) - H_out) / escala * 100;
end

%% ========================================================================
%  CONSTRUCCION DE ESTRUCTURA MAESTRA FS DESDE CFG
%  ========================================================================
function FS = build_fs_struct(CFG)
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

function [fst, m_used] = check_tank_fill(FS, m_req)
    % Verifica que la carga (m_tot, T0, V_tank) deja camara de vapor. Si el liquido saturado
    % ocuparia todo el volumen, avisa y AJUSTA o BLOQUEA segun CFG.Tank.overfill_action.
    V  = FS.Tank.V_tank_m3;
    T0 = FS.Tank.T0;
    u  = FS.Tank.ullage_min_frac;
    m_used = m_req;
    fst = struct('status', 'ok', 'msg', '', 'm_req', m_req, 'm_used', m_req, ...
                 'm_max', NaN, 'V_liq_L', NaN, 'ullage_L', NaN, 'T_full_C', NaN);

    T_hi = FS.N2O.T_crit - 1.0;
    if T0 >= T_hi || T0 < FS.Num.T_tab_min
        fst.status = 'blocked';
        fst.msg = sprintf('T0 = %.2f °C fuera del rango valido del modelo de saturacion (%.1f °C a %.1f °C).', ...
            T0 - 273.15, FS.Num.T_tab_min - 273.15, T_hi - 273.15);
        return;
    end

    [P0, ~, vl, vv] = n2o_props(T0, FS);
    V_liq = m_req * vl;
    m_max = V * (1 - u) / vl + V * u / vv;          % carga que deja una fraccion u de vapor
    fst.V_liq_L = V_liq * 1e3;
    fst.m_max   = m_max;

    f_full = @(T) m_req * vl_of_T(T, FS) - V;      % > 0 -> lleno de liquido a esa temperatura
    Ta = FS.Num.T_tab_min; Tb = FS.N2O.T_crit - FS.Num.dT_tab_crit;
    if f_full(Ta) < 0 && f_full(Tb) > 0
        fst.T_full_C = fzero(f_full, [Ta, Tb]) - 273.15;
    end
    if ~isnan(fst.T_full_C)
        txt_T = sprintf('Con %.2f kg el tanque queda lleno de liquido a partir de T = %.1f °C.', m_req, fst.T_full_C);
    else
        txt_T = '';
    end

    if V_liq >= V
        base = sprintf(['Con m_tot = %.2f kg, T0 = %.1f °C y V_tank = %.1f L el liquido saturado ocuparia %.2f L (> %.1f L).\n' ...
                        'El tanque estaria LLENO DE LIQUIDO, sin camara de vapor: la presion real seria la de liquido\n' ...
                        'comprimido (por encima de P_sat = %.1f bar, riesgo de sobrepresion hidraulica si se calienta)\n' ...
                        'y el modelo de tanque saturado no es valido. %s\n'], ...
                        m_req, T0 - 273.15, V*1e3, V_liq*1e3, V*1e3, P0/1e5, txt_T);
        if strcmpi(FS.Tank.overfill_action, 'block')
            fst.status = 'blocked';
            fst.msg = [base sprintf('SIMULACION BLOQUEADA. Carga maxima recomendada a %.1f °C: %.2f kg (%.0f%% de vapor).', ...
                T0 - 273.15, m_max, u*100)];
        else
            fst.status = 'adjusted';
            m_used = m_max;
            fst.m_used = m_max;
            fst.msg = [base sprintf('CARGA AJUSTADA automaticamente de %.2f kg a %.2f kg (%.0f%% del volumen como vapor).', ...
                m_req, m_max, u*100)];
        end
    else
        mv = (V - m_req * vl) / (vv - vl);
        fst.ullage_L = mv * vv * 1e3;
        if fst.ullage_L / (V*1e3) < u
            fst.status = 'low_ullage';
            fst.msg = sprintf(['Camara de vapor inicial de solo %.2f L (%.1f%% < %.0f%%): el tanque esta casi lleno de liquido.\n' ...
                               'Se simula, pero un pequeno aumento de temperatura lo llenaria. %s'], ...
                               fst.ullage_L, fst.ullage_L/(V*1e3)*100, u*100, txt_T);
        end
    end
end

function vl = vl_of_T(T, FS)
    [~, ~, vl] = n2o_props(T, FS);
end

function [ml, mv] = fs_tank_init(FS, m_tot)
    % Reparto inicial liquido/vapor en volumen fijo (exige camara de vapor: nunca inventa volumen).
    [~, ~, vl, vv] = n2o_props(FS.Tank.T0, FS);
    V = FS.Tank.V_tank_m3;
    if m_tot * vl >= V
        error('FS:overfill', ['La carga de %.2f kg llena de liquido el tanque de %.1f L a %.1f °C: ' ...
              'el modelo saturado no es valido. Reduce la carga o la temperatura.'], m_tot, V*1e3, FS.Tank.T0_C);
    end
    mv = (V - m_tot * vl) / (vv - vl);
    ml = m_tot - mv;
end

%% ========================================================================
%  SIMULADOR NUMERICO INTEGRADO EN MATLAB (MISMAS FUNCIONES QUE EL .SLX)
%  ========================================================================
function Res = run_fs_simulation(FS, m_tot0, t_end, dt, use_sequence)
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

function [dx, Y] = fs_eval_chain(t, x, FS, use_sequence)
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

%% ========================================================================
%  CONSTRUCCION DEL MODELO DE SIMULINK (.SLX) SINCRONIZADO
%  ========================================================================
function build_fs_simulink_model(FS)
    mdl = 'FS_Simulink';
    fprintf('[2/5] Construyendo %s.slx (solver %s, dt = %.4g s)...\n', mdl, FS.Num.slx_solver, FS.Seq.dt);

    if bdIsLoaded(mdl)
        close_system(mdl, 0);
    end
    if isfile([mdl '.slx'])
        delete([mdl '.slx']);
    end

    new_system(mdl);
    set_param(mdl, 'StopTime', sprintf('%.17g', FS.Seq.t_end), ...
        'InitFcn', 'clear get_fs; FS = get_fs();', ...
        'SaveTime', 'on', 'TimeSaveName', 'tout', 'ReturnWorkspaceOutputs', 'on');
    if strcmpi(FS.Num.slx_solver, 'ode1')
        set_param(mdl, 'SolverType', 'Fixed-step');
        set_param(mdl, 'Solver', 'ode1', 'FixedStep', sprintf('%.17g', FS.Seq.dt));
    else
        set_param(mdl, 'SolverType', 'Variable-step');
        set_param(mdl, 'Solver', FS.Num.slx_solver, 'MaxStep', sprintf('%.17g', FS.Seq.dt), ...
            'RelTol', '1e-5', 'AbsTol', '1e-6');
    end

    col_ctrl  = '[0.98, 0.92, 0.75]';
    col_tank  = '[0.80, 0.90, 0.98]';
    col_tube  = '[0.88, 0.88, 0.88]';
    col_valve = '[0.82, 0.95, 0.82]';
    col_inj   = '[0.98, 0.82, 0.82]';
    col_scope = '[0.92, 0.85, 0.98]';

    % --- ECU y secuencia de actuacion: [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2] ---
    add_block('simulink/Sources/Clock', [mdl '/Clock'], 'Position', [30, 120, 60, 150], 'BackgroundColor', col_ctrl);
    add_interp_fcn(mdl, 'ECU_Controlador_Secuencia', 'sim_ecu(u)', 6, [100, 105, 230, 165], col_ctrl);
    add_block('simulink/Signal Routing/Demux', [mdl '/Demux_ECU'], 'Position', [265, 60, 270, 210], 'Outputs', '6');
    conn(mdl, 'Clock/1', 'ECU_Controlador_Secuencia/1');
    conn(mdl, 'ECU_Controlador_Secuencia/1', 'Demux_ECU/1');

    % --- Filtros de 1er orden (rompen el bucle algebraico; mismos que en MATLAB) ---
    tf_den = sprintf('[%.17g 1]', FS.Num.tau_mdot);
    add_block('simulink/Continuous/Transfer Fcn', [mdl '/Filtro_mdot_Iny'], 'Position', [640, 520, 720, 560], ...
        'BackgroundColor', col_inj, 'Numerator', '[1]', 'Denominator', tf_den);
    add_block('simulink/Continuous/Transfer Fcn', [mdl '/Filtro_mdot_Vent'], 'Position', [640, 600, 720, 640], ...
        'BackgroundColor', col_valve, 'Numerator', '[1]', 'Denominator', tf_den);

    % --- Caudal de la linea principal (inyector + venteo, con PV-1 abierta) ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Linea'], 'Position', [40, 290, 45, 350], 'Inputs', '3');
    add_interp_fcn(mdl, 'Caudal_Linea', 'sim_line_flow(u)', 1, [70, 300, 150, 340], col_tube);
    conn(mdl, 'Filtro_mdot_Iny/1', 'Mux_Linea/1');
    conn(mdl, 'Filtro_mdot_Vent/1', 'Mux_Linea/2');
    conn(mdl, 'Demux_ECU/1', 'Mux_Linea/3');
    conn(mdl, 'Mux_Linea/1', 'Caudal_Linea/1');

    % --- Tanque bifasico saturado N2O ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Tank_In'], 'Position', [175, 285, 180, 355], 'Inputs', '2');
    add_interp_fcn(mdl, 'Tanque_N2O', 'sim_tank_node(u)', 9, [205, 290, 325, 350], col_tank);
    add_block('simulink/Signal Routing/Demux', [mdl '/Demux_Tank'], 'Position', [350, 280, 355, 360], 'Outputs', '[3, 6]');
    add_block('simulink/Continuous/Integrator', [mdl '/Integrador_Estados_Tanque'], ...
        'Position', [240, 400, 280, 440], 'BackgroundColor', col_tank, ...
        'InitialCondition', sprintf('[%.17g; %.17g; %.17g]', FS.Tank.T0, FS.Tank.ml0_50, FS.Tank.mv0_50));
    conn(mdl, 'Caudal_Linea/1', 'Mux_Tank_In/1');
    conn(mdl, 'Integrador_Estados_Tanque/1', 'Mux_Tank_In/2');
    conn(mdl, 'Mux_Tank_In/1', 'Tanque_N2O/1');
    conn(mdl, 'Tanque_N2O/1', 'Demux_Tank/1');
    conn(mdl, 'Demux_Tank/1', 'Integrador_Estados_Tanque/1');

    % --- Presion atrapada en el colector (integrador limitado inferiormente a P_atm) ---
    add_block('simulink/Continuous/Integrator', [mdl '/Integrador_P_Atrapada'], ...
        'Position', [960, 440, 1000, 480], 'BackgroundColor', col_tube, ...
        'InitialCondition', sprintf('%.17g', FS.Chamber.P_atm), 'LimitOutput', 'on', ...
        'LowerSaturationLimit', sprintf('%.17g', FS.Chamber.P_atm), 'UpperSaturationLimit', 'inf');

    % --- Tramo 1: TV + tubo 1 ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Seg1'], 'Position', [385, 295, 390, 355], 'Inputs', '2');
    add_interp_fcn(mdl, '1_ValvManual_y_Tubo1', 'sim_seg1(u)', 6, [415, 295, 535, 355], col_tube);
    conn(mdl, 'Demux_Tank/2', 'Mux_Seg1/1');
    conn(mdl, 'Caudal_Linea/1', 'Mux_Seg1/2');
    conn(mdl, 'Mux_Seg1/1', '1_ValvManual_y_Tubo1/1');

    % --- Tramo 2: PV-1 + CV-1 ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_PV1'], 'Position', [565, 280, 570, 370], 'Inputs', '5');
    add_interp_fcn(mdl, '2_Valvula_PV1_y_CV1', 'sim_seg2_pv1(u)', 6, [595, 295, 715, 355], col_valve);
    conn(mdl, '1_ValvManual_y_Tubo1/1', 'Mux_PV1/1');
    conn(mdl, 'Demux_ECU/1', 'Mux_PV1/2');
    conn(mdl, 'Caudal_Linea/1', 'Mux_PV1/3');
    conn(mdl, 'Integrador_P_Atrapada/1', 'Mux_PV1/4');
    conn(mdl, 'Demux_ECU/6', 'Mux_PV1/5');
    conn(mdl, 'Mux_PV1/1', '2_Valvula_PV1_y_CV1/1');

    % --- Tramo 3: tubo 2 / colector + SV-2 + SV-1 ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Tubo2'], 'Position', [745, 250, 750, 400], 'Inputs', '11');
    add_interp_fcn(mdl, '3_Tubo2_Venteo_SV2_Purga_SV1', 'sim_seg3_tube2(u)', 10, [775, 295, 915, 355], col_tube);
    add_block('simulink/Signal Routing/Demux', [mdl '/Demux_Seg3'], 'Position', [940, 275, 945, 375], ...
        'Outputs', '[6, 1, 1, 1, 1]');
    conn(mdl, '2_Valvula_PV1_y_CV1/1', 'Mux_Tubo2/1');
    conn(mdl, 'Demux_ECU/1', 'Mux_Tubo2/2');
    conn(mdl, 'Demux_ECU/2', 'Mux_Tubo2/3');
    conn(mdl, 'Demux_ECU/3', 'Mux_Tubo2/4');
    conn(mdl, 'Demux_ECU/4', 'Mux_Tubo2/5');
    conn(mdl, 'Demux_ECU/6', 'Mux_Tubo2/6');
    conn(mdl, 'Demux_ECU/5', 'Mux_Tubo2/7');
    conn(mdl, 'Caudal_Linea/1', 'Mux_Tubo2/8');
    conn(mdl, 'Filtro_mdot_Iny/1', 'Mux_Tubo2/9');
    conn(mdl, 'Filtro_mdot_Vent/1', 'Mux_Tubo2/10');
    conn(mdl, 'Integrador_P_Atrapada/1', 'Mux_Tubo2/11');
    conn(mdl, 'Mux_Tubo2/1', '3_Tubo2_Venteo_SV2_Purga_SV1/1');
    conn(mdl, '3_Tubo2_Venteo_SV2_Purga_SV1/1', 'Demux_Seg3/1');
    conn(mdl, 'Demux_Seg3/2', 'Filtro_mdot_Vent/1');
    conn(mdl, 'Demux_Seg3/3', 'Integrador_P_Atrapada/1');

    % --- Tramo 4: XV-1 + tubo 3/latiguillo + CV-2 ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_XV1'], 'Position', [985, 280, 990, 370], 'Inputs', '5');
    add_interp_fcn(mdl, '4_MainValve_XV1_Flex_CV2', 'sim_seg4_xv1(u)', 6, [1015, 295, 1135, 355], col_valve);
    conn(mdl, 'Demux_Seg3/1', 'Mux_XV1/1');
    conn(mdl, 'Demux_ECU/2', 'Mux_XV1/2');
    conn(mdl, 'Demux_ECU/1', 'Mux_XV1/3');
    conn(mdl, 'Filtro_mdot_Iny/1', 'Mux_XV1/4');
    conn(mdl, 'Demux_ECU/5', 'Mux_XV1/5');
    conn(mdl, 'Mux_XV1/1', '4_MainValve_XV1_Flex_CV2/1');

    % --- Placa inyectora (Dyer SPI + HEM) ---
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Inj'], 'Position', [1165, 295, 1170, 355], 'Inputs', '3');
    add_interp_fcn(mdl, '5_Placa_Inyectora', 'sim_injector(u)', 7, [1195, 295, 1315, 355], col_inj);
    add_block('simulink/Signal Routing/Demux', [mdl '/Demux_Inj'], 'Position', [1340, 290, 1345, 360], 'Outputs', '[1, 6]');
    add_block('simulink/Sinks/Terminator', [mdl '/Term_Diag_Iny'], 'Position', [1375, 340, 1395, 360]);
    conn(mdl, '4_MainValve_XV1_Flex_CV2/1', 'Mux_Inj/1');
    conn(mdl, 'Demux_ECU/5', 'Mux_Inj/2');
    conn(mdl, 'Filtro_mdot_Vent/1', 'Mux_Inj/3');
    conn(mdl, 'Mux_Inj/1', '5_Placa_Inyectora/1');
    conn(mdl, '5_Placa_Inyectora/1', 'Demux_Inj/1');
    conn(mdl, 'Demux_Inj/1', 'Filtro_mdot_Iny/1');
    conn(mdl, 'Demux_Inj/2', 'Term_Diag_Iny/1');

    % --- Selectores de presion (indice 1) y titulo (indice 3) de cada corriente S (6 elementos) ---
    srcS = {'Demux_Tank/2', '1_ValvManual_y_Tubo1/1', '2_Valvula_PV1_y_CV1/1', 'Demux_Seg3/1', '4_MainValve_XV1_Flex_CV2/1'};
    for k = 1:5
        nm = sprintf('Sel_P%d', k - 1);
        add_block('simulink/Signal Routing/Selector', [mdl '/' nm], ...
            'Position', [1430, 80 + 25*k, 1460, 98 + 25*k], 'InputPortWidth', '6', 'Indices', '1');
        conn(mdl, srcS{k}, [nm '/1']);
    end
    for k = 1:4
        nm = sprintf('Sel_x%d', k);
        add_block('simulink/Signal Routing/Selector', [mdl '/' nm], ...
            'Position', [1430, 760 + 25*k, 1460, 778 + 25*k], 'InputPortWidth', '6', 'Indices', '3');
        conn(mdl, srcS{k+1}, [nm '/1']);
    end

    % --- Telemetria para la comparacion con MATLAB ---
    % Columnas: 1 T | 2 m_l | 3 m_v | 4 mdot_iny | 5 mdot_vent | 6 P_atrapada | 7 P_tank | 8 P1 | 9 P2 |
    %           10 P3 | 11 P_iny,in | 12 Pc | 13 mdot_purga | 14 mdot_salida_atrapada
    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Telemetria'], 'Position', [1540, 420, 1545, 720], 'Inputs', '12');
    conn(mdl, 'Integrador_Estados_Tanque/1', 'Mux_Telemetria/1');
    conn(mdl, 'Filtro_mdot_Iny/1', 'Mux_Telemetria/2');
    conn(mdl, 'Filtro_mdot_Vent/1', 'Mux_Telemetria/3');
    conn(mdl, 'Integrador_P_Atrapada/1', 'Mux_Telemetria/4');
    for k = 1:5
        conn(mdl, sprintf('Sel_P%d/1', k - 1), sprintf('Mux_Telemetria/%d', 4 + k));
    end
    conn(mdl, 'Demux_ECU/5', 'Mux_Telemetria/10');
    conn(mdl, 'Demux_Seg3/4', 'Mux_Telemetria/11');
    conn(mdl, 'Demux_Seg3/5', 'Mux_Telemetria/12');
    add_block('simulink/Sinks/To Workspace', [mdl '/ToWorkspace_Telemetria'], ...
        'Position', [1590, 555, 1680, 585], 'BackgroundColor', col_scope, ...
        'VariableName', 'simout_FS', 'SaveFormat', 'Array', 'MaxDataPoints', 'inf');
    conn(mdl, 'Mux_Telemetria/1', 'ToWorkspace_Telemetria/1');

    % --- Scopes ---
    add_block('simulink/Sinks/Scope', [mdl '/1_Scope_Valvulas_0_a_1'], ...
        'Position', [330, 60, 380, 130], 'BackgroundColor', col_scope, 'NumInputPorts', '4');
    for k = 1:4
        conn(mdl, sprintf('Demux_ECU/%d', k), sprintf('1_Scope_Valvulas_0_a_1/%d', k));
    end
    configure_scope_safe([mdl '/1_Scope_Valvulas_0_a_1']);

    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Presiones_Pa'], 'Position', [1500, 100, 1505, 240], 'Inputs', '6');
    for k = 1:5
        conn(mdl, sprintf('Sel_P%d/1', k - 1), sprintf('Mux_Presiones_Pa/%d', k));
    end
    conn(mdl, 'Demux_ECU/5', 'Mux_Presiones_Pa/6');
    add_block('simulink/Math Operations/Gain', [mdl '/Pa_a_Bar'], 'Position', [1530, 155, 1570, 185], 'Gain', '1e-5');
    conn(mdl, 'Mux_Presiones_Pa/1', 'Pa_a_Bar/1');
    add_block('simulink/Sinks/Scope', [mdl '/2_Scope_Presiones_bar'], ...
        'Position', [1600, 145, 1650, 195], 'BackgroundColor', col_scope);
    conn(mdl, 'Pa_a_Bar/1', '2_Scope_Presiones_bar/1');
    configure_scope_safe([mdl '/2_Scope_Presiones_bar']);

    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Gastos'], 'Position', [780, 540, 785, 620], 'Inputs', '2');
    conn(mdl, 'Filtro_mdot_Iny/1', 'Mux_Gastos/1');
    conn(mdl, 'Filtro_mdot_Vent/1', 'Mux_Gastos/2');
    add_block('simulink/Sinks/Scope', [mdl '/3_Scope_Gasto_Masico_kgs'], ...
        'Position', [820, 555, 870, 605], 'BackgroundColor', col_scope);
    conn(mdl, 'Mux_Gastos/1', '3_Scope_Gasto_Masico_kgs/1');
    configure_scope_safe([mdl '/3_Scope_Gasto_Masico_kgs']);

    add_block('simulink/Signal Routing/Mux', [mdl '/Mux_Titulos'], 'Position', [1500, 780, 1505, 890], 'Inputs', '4');
    for k = 1:4
        conn(mdl, sprintf('Sel_x%d/1', k), sprintf('Mux_Titulos/%d', k));
    end
    add_block('simulink/Sinks/Scope', [mdl '/4_Scope_Titulo_Vapor_x'], ...
        'Position', [1540, 810, 1590, 860], 'BackgroundColor', col_scope);
    conn(mdl, 'Mux_Titulos/1', '4_Scope_Titulo_Vapor_x/1');
    configure_scope_safe([mdl '/4_Scope_Titulo_Vapor_x']);

    save_system(mdl);
    open_system(mdl);
    fprintf('      Modelo %s.slx guardado y abierto.\n', mdl);
end

function add_interp_fcn(mdl, name, fcn, outdim, pos, col)
    % Bloque MATLAB interpretado (nombre actual y nombre antiguo de la libreria).
    blk  = [mdl '/' name];
    libs = {'simulink/User-Defined Functions/Interpreted MATLAB Function', ...
            'simulink/User-Defined Functions/MATLAB Fcn'};
    for i = 1:numel(libs)
        try
            add_block(libs{i}, blk, 'Position', pos, 'BackgroundColor', col, ...
                'MATLABFcn', fcn, 'OutputDimensions', num2str(outdim));
            return;
        catch
            if getSimulinkBlockHandle(blk) ~= -1
                delete_block(blk);
            end
        end
    end
    error('FS:slx', 'No se pudo anadir el bloque MATLAB interpretado "%s".', name);
end

function conn(mdl, src, dst)
    add_line(mdl, src, dst, 'autorouting', 'on');
end

function configure_scope_safe(scopePath)
    try
        cfg = get_param(scopePath, 'ScopeConfiguration');
        cfg.ShowLegend = true;
        cfg.AxesScaling = 'Auto';
    catch
    end
end

function Cmp = compare_simulink_vs_matlab(FS, Sim)
    % Simula el .slx con sim() y lo compara con run_fs_simulation (mismo FS, mismas funciones).
    Cmp = [];
    mdl = 'FS_Simulink';
    fprintf('[5/5] Simulando %s.slx con sim() y comparando con el simulador MATLAB...\n', mdl);
    try
        clear get_fs;
        t0 = tic;
        so = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
        t_cpu = toc(t0);
        Ys = so.get('simout_FS');
        ts = so.get('tout');
    catch ME
        fprintf(2, '      No se pudo simular %s.slx: %s\n', mdl, ME.message);
        return;
    end
    if isempty(Ys) || size(Ys, 2) < 14
        fprintf(2, '      La telemetria de Simulink no tiene el formato esperado (14 columnas).\n');
        return;
    end

    names = {'T tanque [K]', 'mdot iny [kg/s]', 'mdot vent [kg/s]', 'P tanque [Pa]', 'P iny,in [Pa]', 'P atrapada [Pa]'};
    cols  = [1, 4, 5, 7, 11, 6];
    vm    = {Sim.T_K, Sim.mdot_inj, Sim.mdot_vent, Sim.P_tank, Sim.P_inj_in, Sim.P_trap};
    if strcmpi(FS.Num.slx_solver, 'ode1')
        tol = FS.Num.slx_tol_rel;
    else
        tol = FS.Num.slx_tol_rel_var;
    end

    nS = numel(cols);
    err_abs = zeros(1, nS); err_rel = zeros(1, nS); Ym = zeros(numel(ts), nS);
    for i = 1:nS
        Ym(:, i)   = interp1(Sim.t, vm{i}, ts, 'linear', 'extrap');
        err_abs(i) = max(abs(Ys(:, cols(i)) - Ym(:, i)));
        err_rel(i) = err_abs(i) / max(max(abs(Ym(:, i))), eps);
    end
    ok = all(err_rel <= tol);

    fprintf('      Simulink: %d pasos en %.1f s de CPU | solver %s\n', numel(ts), t_cpu, FS.Num.slx_solver);
    fprintf('      %-18s %14s %12s\n', 'Senal', 'max|dif|', 'rel.');
    for i = 1:nS
        fprintf('      %-18s %14.4g %12.3g\n', names{i}, err_abs(i), err_rel(i));
    end
    if ok
        fprintf('      => MATLAB y Simulink COINCIDEN (error relativo maximo %.2g <= %.1g).\n', max(err_rel), tol);
    else
        fprintf(2, '      => DISCREPANCIA MATLAB vs Simulink (error relativo maximo %.2g > %.1g).\n', max(err_rel), tol);
    end

    Cmp = struct('t', ts, 'Ys', Ys, 'Ym', Ym, 'cols', cols, 'names', {names}, ...
                 'err_rel', err_rel, 'ok', ok, 'tol', tol, 't_cpu', t_cpu);
end

%% ========================================================================
%  VENTANA INTERACTIVA DE EDICION DE PARAMETROS (GUI)
%  ========================================================================
function open_parameter_editor_gui(CFG_init, build_slx, fill0)
    delete(findall(groot, 'Type', 'figure', 'Tag', 'FS_GUI'));
    fig = uifigure('Name', 'Editor de Parametros - Sistema de Alimentacion (v3.1)', ...
        'Position', [90, 60, 570, 720], 'Tag', 'FS_GUI');

    uilabel(fig, 'Text', 'Configuracion Interactiva del Sistema de Alimentacion', ...
        'FontSize', 15, 'FontWeight', 'bold', 'Position', [20, 680, 530, 28]);

    % --- Tanque de N2O ---
    uilabel(fig, 'Text', '1. Deposito de N2O (Botella 50 L)', 'FontWeight', 'bold', 'Position', [20, 645, 260, 22]);
    uilabel(fig, 'Text', 'Carga total m_tot [kg]:', 'Position', [20, 615, 160, 22]);
    ef_mtot = uieditfield(fig, 'numeric', 'Value', CFG_init.Tank.m_tot0_50, 'Position', [185, 615, 85, 22]);

    uilabel(fig, 'Text', 'Preset:', 'Position', [285, 615, 60, 22]);
    dd_preset = uidropdown(fig, 'Items', {'35.0 kg (F=0.70)', '37.5 kg (F=0.75)', '38.0 kg (F=0.76)', 'Personalizado'}, ...
        'Value', preset_for_mass(CFG_init.Tank.m_tot0_50), ...
        'Position', [345, 615, 200, 22], ...
        'ValueChangedFcn', @(src,~) apply_load_preset(src.Value, ef_mtot));
    ef_mtot.ValueChangedFcn = @(src,~) set(dd_preset, 'Value', preset_for_mass(src.Value));

    uilabel(fig, 'Text', 'Temp. inicial T0 [°C]:', 'Position', [20, 585, 160, 22]);
    ef_T0 = uieditfield(fig, 'numeric', 'Value', CFG_init.Tank.T0_C, 'Position', [185, 585, 85, 22]);

    uilabel(fig, 'Text', 'Volumen interno [L]:', 'Position', [285, 585, 130, 22]);
    ef_Vtank = uieditfield(fig, 'numeric', 'Value', CFG_init.Tank.V_tank_L, 'Position', [420, 585, 85, 22]);

    % --- Longitudes de tuberias (GSE) ---
    uilabel(fig, 'Text', '2. Trazado y Longitudes de Tuberia (GSE)', 'FontWeight', 'bold', 'Position', [20, 545, 340, 22]);
    uilabel(fig, 'Text', 'L1 (Tanque->PV-1) [m]:', 'Position', [20, 515, 160, 22]);
    ef_L1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Line.L1, 'Position', [185, 515, 85, 22]);

    uilabel(fig, 'Text', 'L2 (PV-1->XV-1) [m]:', 'Position', [285, 515, 130, 22]);
    ef_L2 = uieditfield(fig, 'numeric', 'Value', CFG_init.Line.L2, 'Position', [420, 515, 85, 22]);

    uilabel(fig, 'Text', 'L3 (XV-1->Inyector) [m]:', 'Position', [20, 485, 160, 22]);
    ef_L3 = uieditfield(fig, 'numeric', 'Value', CFG_init.Line.L3, 'Position', [185, 485, 85, 22]);

    % --- Coeficientes Cv de valvulas ---
    uilabel(fig, 'Text', '3. Valvulas: Cv [gpm/psi^0.5], FL e hipotesis de linea', 'FontWeight', 'bold', 'Position', [20, 445, 400, 22]);
    uilabel(fig, 'Text', 'Cv Manual (TV):', 'Position', [20, 415, 120, 22]);
    ef_CvMan = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_Manual, 'Position', [145, 415, 75, 22]);

    uilabel(fig, 'Text', 'Cv PV-1:', 'Position', [235, 415, 75, 22]);
    ef_CvPV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_PV1, 'Position', [315, 415, 75, 22]);

    uilabel(fig, 'Text', 'Cv XV-1:', 'Position', [405, 415, 65, 22]);
    ef_CvXV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_XV1, 'Position', [475, 415, 70, 22]);

    uilabel(fig, 'Text', 'Cv CV-1:', 'Position', [20, 385, 120, 22]);
    ef_CvCV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_CV1, 'Position', [145, 385, 75, 22]);

    uilabel(fig, 'Text', 'Cv CV-2:', 'Position', [235, 385, 75, 22]);
    ef_CvCV2 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_CV2, 'Position', [315, 385, 75, 22]);

    uilabel(fig, 'Text', 'Cv SV-2:', 'Position', [405, 385, 65, 22]);
    ef_CvSV2 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_SV2, 'Position', [475, 385, 70, 22]);

    uilabel(fig, 'Text', 'Cv SV-1 (Purga):', 'Position', [20, 355, 120, 22]);
    ef_CvSV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.Cv_SV1, 'Position', [145, 355, 75, 22]);

    uilabel(fig, 'Text', 'FL (IEC):', 'Position', [235, 355, 75, 22]);
    ef_FL = uieditfield(fig, 'numeric', 'Value', CFG_init.Valves.FL, 'Position', [315, 355, 75, 22]);

    cb_flash = uicheckbox(fig, 'Text', 'Flashing en linea (b)', ...
        'Value', logical(CFG_init.Model.line_flashing), 'Position', [405, 355, 150, 22]);

    % --- Geometria del inyector ---
    uilabel(fig, 'Text', '4. Geometria de la Placa Inyectora', 'FontWeight', 'bold', 'Position', [20, 315, 320, 22]);
    uilabel(fig, 'Text', 'N orificios [-]:', 'Position', [20, 285, 120, 22]);
    ef_Norif = uieditfield(fig, 'numeric', 'Value', CFG_init.Inj.N_orif, 'Position', [145, 285, 75, 22]);

    uilabel(fig, 'Text', 'Diametro d [mm]:', 'Position', [235, 285, 105, 22]);
    ef_dorif_mm = uieditfield(fig, 'numeric', 'Value', CFG_init.Inj.d_orif * 1e3, 'Position', [345, 285, 75, 22]);

    uilabel(fig, 'Text', 'Cd [-]:', 'Position', [435, 285, 40, 22]);
    ef_Cd = uieditfield(fig, 'numeric', 'Value', CFG_init.Inj.Cd, 'Position', [480, 285, 65, 22]);

    % --- Secuencia temporal ---
    uilabel(fig, 'Text', '5. Secuencia de Actuacion (Apertura PV-1 vs XV-1)', 'FontWeight', 'bold', 'Position', [20, 245, 360, 22]);
    uilabel(fig, 'Text', 't_PV1_on [s]:', 'Position', [20, 215, 100, 22]);
    ef_tPV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Seq.t_PV1_on, 'Position', [125, 215, 75, 22]);

    uilabel(fig, 'Text', 't_XV1_on [s]:', 'Position', [215, 215, 100, 22]);
    ef_tXV1 = uieditfield(fig, 'numeric', 'Value', CFG_init.Seq.t_XV1_on, 'Position', [320, 215, 75, 22]);

    cb_slx = uicheckbox(fig, 'Text', 'Actualizar y simular .slx', 'Value', build_slx, 'Position', [405, 215, 160, 22]);

    lbl_status = uilabel(fig, 'Text', 'Listo. Modifica cualquier parametro y pulsa el boton para recalcular.', ...
        'Position', [20, 135, 530, 50], 'WordWrap', 'on');

    uibutton(fig, 'Text', 'Aplicar Parametros y Recalcular Simulacion y Graficas', ...
        'FontWeight', 'bold', 'Position', [20, 70, 530, 48], ...
        'ButtonPushedFcn', @(~,~) on_apply_changes());

    % Aviso de llenado de la ejecucion inicial (si lo hubo)
    if nargin >= 3 && ~isempty(fill0) && ~strcmp(fill0.status, 'ok')
        show_fill_alert(fill0);
    end

    function show_fill_alert(fst)
        switch fst.status
            case 'adjusted'
                uialert(fig, fst.msg, 'Aviso: tanque lleno de liquido (carga ajustada)', 'Icon', 'warning');
            case 'low_ullage'
                uialert(fig, fst.msg, 'Aviso: poca camara de vapor', 'Icon', 'warning');
            case 'blocked'
                uialert(fig, fst.msg, 'Carga de N2O no valida: simulacion bloqueada', 'Icon', 'error');
        end
    end

    function on_apply_changes()
        lbl_status.Text = 'Recalculando estructura FS, simulaciones y paneles graficos...';
        drawnow;
        try
            CFG_new = evalin('base', 'CFG');
        catch
            CFG_new = CFG_init;
        end
        CFG_new.Tank.m_tot0_50   = ef_mtot.Value;
        CFG_new.Tank.T0_C        = ef_T0.Value;
        CFG_new.Tank.V_tank_L    = ef_Vtank.Value;
        CFG_new.Line.L1          = ef_L1.Value;
        CFG_new.Line.L2          = ef_L2.Value;
        CFG_new.Line.L3          = ef_L3.Value;
        CFG_new.Valves.Cv_Manual = ef_CvMan.Value;
        CFG_new.Valves.Cv_PV1    = ef_CvPV1.Value;
        CFG_new.Valves.Cv_XV1    = ef_CvXV1.Value;
        CFG_new.Valves.Cv_CV1    = ef_CvCV1.Value;
        CFG_new.Valves.Cv_CV2    = ef_CvCV2.Value;
        CFG_new.Valves.Cv_SV2    = ef_CvSV2.Value;
        CFG_new.Valves.Cv_SV1    = ef_CvSV1.Value;
        CFG_new.Valves.FL        = ef_FL.Value;
        CFG_new.Model.line_flashing = logical(cb_flash.Value);
        CFG_new.Inj.N_orif       = max(1, round(ef_Norif.Value));
        CFG_new.Inj.d_orif       = ef_dorif_mm.Value * 1e-3;
        CFG_new.Inj.Cd           = ef_Cd.Value;
        CFG_new.Seq.t_PV1_on     = ef_tPV1.Value;
        CFG_new.Seq.t_XV1_on     = ef_tXV1.Value;

        try
            res = run_complete_pipeline(CFG_new, cb_slx.Value);
        catch ME
            lbl_status.Text = ['ERROR: ' ME.message];
            uialert(fig, ME.message, 'Error en la simulacion', 'Icon', 'error');
            return;
        end

        if ~res.ok
            lbl_status.Text = 'Simulacion BLOQUEADA: la carga de N2O no es valida (ver aviso y consola).';
            show_fill_alert(res.fill);
            return;
        end
        if strcmp(res.fill.status, 'adjusted')
            ef_mtot.Value = res.fill.m_used;
            dd_preset.Value = preset_for_mass(res.fill.m_used);
        end
        show_fill_alert(res.fill);

        lbl_status.Text = sprintf('Actualizado: Carga=%.2f kg | L_tot=%.2f m | N_orif=%d (d=%.2f mm) | t_PV1=%.1f s | linea %s.', ...
            res.CFG.Tank.m_tot0_50, CFG_new.Line.L1 + CFG_new.Line.L2 + CFG_new.Line.L3, ...
            CFG_new.Inj.N_orif, CFG_new.Inj.d_orif*1e3, CFG_new.Seq.t_PV1_on, ...
            ternary_str(CFG_new.Model.line_flashing, '(b)', '(a)'));
    end
end

function apply_load_preset(val_str, ef_mtot)
    if startsWith(val_str, '35.0')
        ef_mtot.Value = 35.0;
    elseif startsWith(val_str, '37.5')
        ef_mtot.Value = 37.5;
    elseif startsWith(val_str, '38.0')
        ef_mtot.Value = 38.0;
    end
end

function v = preset_for_mass(m)
    if abs(m - 35.0) < 1e-9
        v = '35.0 kg (F=0.70)';
    elseif abs(m - 37.5) < 1e-9
        v = '37.5 kg (F=0.75)';
    elseif abs(m - 38.0) < 1e-9
        v = '38.0 kg (F=0.76)';
    else
        v = 'Personalizado';
    end
end

function s = ternary_str(cond, a, b)
    if cond, s = a; else, s = b; end
end

%% ========================================================================
%  GENERACION DE ARCHIVOS AUXILIARES (.M) PARA MATLAB Y SIMULINK
%  Se escriben linea a linea con '%s', asi que pueden contener '%' (comentarios) sin romperse.
%  Todas las funciones de bloque aceptan FS como 2o argumento (MATLAB); Simulink las llama solo
%  con u y entonces leen FS con get_fs() desde fs_data.mat.
%  ========================================================================
function write_all_helper_files()
    hdr = "% ARCHIVO GENERADO AUTOMATICAMENTE POR FS_Master_Simulink_v3.m (no editar: se sobrescribe)";

    % 1. Correlaciones de saturacion del N2O (ESDU 91022) en funcion de T
    L = [
    "function [P_sat, rho_l, v_l, v_v, h_l, h_lv, u_l] = n2o_props(T, FS)"
    hdr
    "Tc = FS.N2O.T_crit; Pc = FS.N2O.P_crit; rc = FS.N2O.rho_crit;"
    "Tc_lim = min(Tc - 0.5, max(FS.Num.T_tab_min, T));"
    "x = 1.0 - Tc_lim/Tc; y = Tc/Tc_lim - 1.0;"
    "a = [-6.71893, 1.35966, -1.3779, -4.051]; p = [1.0, 1.5, 2.5, 5.0];"
    "P_sat = Pc * exp((Tc/Tc_lim) * sum(a .* (x .^ p)));"
    "b = [1.72328, -0.83950, 0.51060, -0.10412]; q = [1/3, 2/3, 1.0, 4/3];"
    "rho_l = rc * exp(sum(b .* (x .^ q)));"
    "c = [-1.009, -6.28792, 7.50332, -7.90463, 0.629427]; r = [1/3, 2/3, 1.0, 4/3, 5/3];"
    "rho_v = rc * exp(sum(c .* (y .^ r)));"
    "s = [1/3, 2/3, 1.0, 4/3];"
    "h_l = (-200.0 + sum([116.043, -917.225, 794.779, -589.587] .* (x .^ s))) * 1e3;"
    "h_v = (-200.0 + sum([440.055, -459.701, 434.081, -485.338] .* (x .^ s))) * 1e3;"
    "v_l = 1.0/rho_l; v_v = 1.0/rho_v; h_lv = h_v - h_l; u_l = h_l - P_sat*v_l;"
    "end"
    ];
    write_helper('n2o_props.m', L);

    % 2. Lector cacheado de estructura FS desde fs_data.mat
    L = [
    "function FS = get_fs()"
    hdr
    "persistent FS_cache"
    "if ~isempty(FS_cache), FS = FS_cache; return; end"
    "assert(isfile('fs_data.mat'), 'Falta fs_data.mat. Ejecuta primero el script maestro.');"
    "data = load('fs_data.mat', 'FS');"
    "FS = data.FS;"
    "FS_cache = FS;"
    "end"
    ];
    write_helper('get_fs.m', L);

    % 3. Propiedades de saturacion en funcion de P (una sola interpolacion; admite vectores columna)
    L = [
    "function [T_sat, rho_l, rho_v, h_l, h_v, s_l, s_v] = n2o_props_P(P, FS)"
    hdr
    "Tab = FS.N2O.Tab;"
    "Pq = min(max(P(:), Tab.P(1)), Tab.P(end));"
    "M = interp1(Tab.P, Tab.M_P, Pq, 'linear');"
    "T_sat = M(:,1); rho_l = M(:,2); rho_v = M(:,3); h_l = M(:,4); h_v = M(:,5); s_l = M(:,6); s_v = M(:,7);"
    "end"
    ];
    write_helper('n2o_props_P.m', L);

    % 4. Liquido saturado a partir de su entalpia (= estado del liquido del tanque)
    L = [
    "function [P_sat, s_l, T, rho_l] = n2o_props_hl(h, FS)"
    hdr
    "Tab = FS.N2O.Tab;"
    "hq = min(max(h, Tab.h_l(1)), Tab.h_l(end));"
    "M = interp1(Tab.h_l, Tab.M_hl, hq, 'linear');"
    "P_sat = M(1); s_l = M(2); T = M(3); rho_l = M(4);"
    "end"
    ];
    write_helper('n2o_props_hl.m', L);

    % 5. Mezcla isoentalpica en equilibrio a presion P (admite P vector columna)
    L = [
    "function [x, rho] = fs_mix_state(P, h, FS)"
    hdr
    "[~, rl, rv, hl, hv] = n2o_props_P(P, FS);"
    "x = min(1, max(0, (h - hl) ./ (hv - hl)));"
    "rho = 1 ./ (x ./ rv + (1 - x) ./ rl);"
    "end"
    ];
    write_helper('fs_mix_state.m', L);

    % 6. Estado del fluido en linea tras una caida de presion: (a) congelado | (b) flashing
    L = [
    "function [x, rho] = fs_line_state(P, h, rho_in, FS)"
    hdr
    "% (a) line_flashing = false: liquido sin flashing (metaestable): x = 0 y rho = rho de entrada."
    "% (b) line_flashing = true : flashing isoentalpico en equilibrio a la presion local P."
    "if FS.Model.line_flashing"
    "  [x, rho] = fs_mix_state(P, h, FS);"
    "else"
    "  x = 0.0; rho = rho_in;"
    "end"
    "end"
    ];
    write_helper('fs_line_state.m', L);

    % 7. Salto maximo de presion en liquido antes de flujo critico (IEC 60534)
    L = [
    "function dP_ch = fs_choke_dp_liq(P1, FS)"
    hdr
    "% dP_ch = FL^2*(P1 - FF*Pv), FF = 0.96 - 0.28*sqrt(Pv/Pc). Entrada saturada o metaestable: Pv_eff = P1."
    "FF = 0.96 - 0.28 * sqrt(max(0, P1) / FS.N2O.P_crit);"
    "dP_ch = FS.Valves.FL^2 * max(0, P1 - FF * P1);"
    "end"
    ];
    write_helper('fs_choke_dp_liq.m', L);

    % 8. Valvula en linea: perdida por Cv + gasto maximo por flujo critico
    L = [
    "function [dP, m_max] = fs_valve(mdot, rho, Cv_eff, P1, FS)"
    hdr
    "Cv_eff = max(Cv_eff, 1e-9);"
    "dP = FS.Valves.K_cv_SI * mdot^2 / (rho * Cv_eff^2);"
    "m_max = Cv_eff * sqrt(rho * fs_choke_dp_liq(P1, FS) / FS.Valves.K_cv_SI);"
    "end"
    ];
    write_helper('fs_valve.m', L);

    % 9. Ley de orificio generica dP = R*mdot^2/rho, regularizada cerca de dP = 0
    L = [
    "function mdot = fs_orifice_flow(R, rho, dP, FS)"
    hdr
    "dP = max(0, dP);"
    "mdot = sqrt(max(0, rho) / R) * dP / (dP^2 + FS.Num.dP_reg^2)^0.25;"
    "end"
    ];
    write_helper('fs_orifice_flow.m', L);

    % 10. Contenido atrapado en el colector (PV-1 cerrada): N2O en equilibrio y/o N2 de purga
    L = [
    "function [rho, C, x] = fs_trap_state(P, h, f_N2, FS)"
    hdr
    "% rho: densidad [kg/m3]; C = V*drho/dP: capacitancia [kg/Pa]; x: titulo equivalente."
    "% N2O: mezcla isoentalpica (h del liquido del tanque). N2: gas ideal isotermo. Mezcla con f_N2."
    "V = FS.Line.V_trap; Pmin = FS.N2O.Tab.P(1);"
    "dp = max(1.0e3, 1.0e-3 * P);"
    "Pp = [P; P + dp; max(Pmin, P - dp)];"
    "[xx, rr] = fs_mix_state(Pp, h, FS);"
    "drho = (rr(2) - rr(3)) / (Pp(2) - Pp(3));"
    "C_n2o = V * max(drho, rr(1) * FS.Num.beta_min);"
    "RT = FS.Purge.R_N2 * FS.Purge.T_N2;"
    "rho = (1 - f_N2) * rr(1) + f_N2 * P / RT;"
    "C   = (1 - f_N2) * C_n2o + f_N2 * V / RT;"
    "x   = (1 - f_N2) * xx(1) + f_N2;"
    "end"
    ];
    write_helper('fs_trap_state.m', L);

    % 11. ECU: secuencia de valvulas, presion de camara y fraccion de N2 en el colector
    L = [
    "function u_out = sim_ecu(t, FS)"
    hdr
    "% u_out = [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2]  (aperturas 0..1; SV-2 es NO: abierta = 1)"
    "if nargin < 2, FS = get_fs(); end"
    "sq = FS.Seq; w = FS.Valves.tau_act / FS.Valves.gate_sharpness;"
    "s = @(ton, toff) max(0, min(1, 1/(1 + exp(-(t - ton)/w)) - 1/(1 + exp(-(t - toff)/w))));"
    "u_PV1 = s(sq.t_PV1_on, sq.t_PV1_off);"
    "u_XV1 = max(s(sq.t_XV1_on, sq.t_XV1_off), s(sq.t_purge_on, sq.t_purge_off));"
    "bleed_pulse = s(sq.t_bleed_on, sq.t_bleed_off);"
    "vent_post   = s(sq.t_SV2_vent, sq.t_purge_on);"
    "fail_safe   = 1.0 - s(sq.t_PV1_on, sq.t_purge_off);"
    "u_SV2 = max(0, min(1, max([fail_safe, vent_post, bleed_pulse])));"
    "u_SV1 = s(sq.t_purge_on, sq.t_purge_off);"
    "Pc = FS.Chamber.P_atm + (FS.Chamber.Pc_nom - FS.Chamber.P_atm) * s(sq.t_XV1_on + FS.Chamber.t_Pc_delay_on, sq.t_XV1_off + FS.Chamber.t_Pc_delay_off);"
    "f_N2 = s(sq.t_purge_on, Inf);"
    "u_out = [u_PV1; u_XV1; u_SV2; u_SV1; Pc; f_N2];"
    "end"
    ];
    write_helper('sim_ecu.m', L);

    % 12. Gasto por la linea principal (tanque -> colector)
    L = [
    "function m_line = sim_line_flow(u, FS)"
    hdr
    "% u = [mdot_iny; mdot_vent; u_PV1]. Solo hay gasto desde el tanque con PV-1 abierta."
    "if nargin < 2, FS = get_fs(); end"
    "m_line = double(u(3) > FS.Num.u_open) * (max(0, u(1)) + max(0, u(2)));"
    "end"
    ];
    write_helper('sim_line_flow.m', L);

    % 13. Tanque bifasico saturado 0D: balance de masa + volumen + energia (CORREGIDO)
    L = [
    "function out = sim_tank_node(u, FS)"
    hdr
    "% u = [mdot_linea; T; m_l; m_v]"
    "% out = [dT/dt; dm_l/dt; dm_v/dt; S0(6)],  S = [P; h; x; rho; mdot_cap_linea; mdot_cap_iny]"
    "% Energia: d(m_l u_l + m_v u_v)/dt = -mdot h_l  ->  dT/dt = -mdot v_l h_lv / ((v_v - v_l) D)"
    "% D = m_l du_l/dT + m_v du_v/dT - (u_v - u_l)/(v_v - v_l) * (m_l dv_l/dT + m_v dv_v/dT)"
    "if nargin < 2, FS = get_fs(); end"
    "mdot = max(0, u(1)); T = u(2); ml = u(3); mv = u(4);"
    "m_cap = FS.Num.m_cap_inf;"
    "if ml <= FS.Num.m_l_min, mdot = 0.0; m_cap = 0.0; end"
    "e = FS.Num.dT_fd;"
    "[P, rl, vl, vv, hl, hlv, ul] = n2o_props(T, FS);"
    "[P2, ~, vl2, vv2, hl2, hlv2, ul2] = n2o_props(T + e, FS);"
    "uv  = hl + hlv - P * vv;"
    "uv2 = hl2 + hlv2 - P2 * vv2;"
    "dvl = (vl2 - vl) / e; dvv = (vv2 - vv) / e; dul = (ul2 - ul) / e; duv = (uv2 - uv) / e;"
    "A_vol = ml * dvl + mv * dvv;"
    "du_lv = uv - ul;"
    "den = ml * dul + mv * duv - (du_lv / (vv - vl)) * A_vol;"
    "dT = -mdot * vl * hlv / ((vv - vl) * den);"
    "m_evap = (vl * mdot - A_vol * dT) / (vv - vl);"
    "out = [dT; -m_evap - mdot; m_evap; P; hl; 0.0; rl; m_cap; FS.Num.m_cap_inf];"
    "end"
    ];
    write_helper('sim_tank_node.m', L);

    % 14. Tramo 1: valvula manual de tanque (TV) + tubo 1
    L = [
    "function [S_out, dg] = sim_seg1(u, FS)"
    hdr
    "% u = [S0(6); m_linea]"
    "if nargin < 2, FS = get_fs(); end"
    "S = u(1:6); m = max(0, u(7)); Patm = FS.Chamber.P_atm;"
    "P0 = S(1); h = S(2); rho0 = S(4);"
    "[dP_TV, mmax_TV] = fs_valve(m, rho0, FS.Valves.Cv_Manual, P0, FS);"
    "Pa = max(Patm, P0 - dP_TV);"
    "[~, rho_a] = fs_line_state(Pa, h, rho0, FS);"
    "v1 = m / (rho_a * FS.Line.A);"
    "dP_t1 = FS.Line.f1 * (FS.Line.L1 / FS.Line.D) * 0.5 * rho_a * v1^2;"
    "P1 = max(Patm, Pa - dP_t1);"
    "[x1, rho1] = fs_line_state(P1, h, rho_a, FS);"
    "S_out = [P1; h; x1; rho1; min(S(5), mmax_TV); S(6)];"
    "dg.P = [Pa, P1]; dg.v = v1;"
    "end"
    ];
    write_helper('sim_seg1.m', L);

    % 15. Tramo 2: valvula de aislamiento PV-1 + antirretorno CV-1
    L = [
    "function [S_out, dg] = sim_seg2_pv1(u, FS)"
    hdr
    "% u = [S1(6); u_PV1; m_linea; P_atrapada; f_N2]. Con PV-1 cerrada sale el estado atrapado."
    "if nargin < 2, FS = get_fs(); end"
    "S = u(1:6); u_PV1 = min(1, max(0, u(7))); m = max(0, u(8)); P_trap = u(9); f_N2 = u(10);"
    "Patm = FS.Chamber.P_atm; h = S(2);"
    "if u_PV1 > FS.Num.u_open"
    "  P_in = S(1); rho_in = S(4);"
    "  [dP_PV1, mmax_PV1] = fs_valve(m, rho_in, FS.Valves.Cv_PV1 * u_PV1, P_in, FS);"
    "  Pa = max(Patm, P_in - dP_PV1);"
    "  [~, rho_a] = fs_line_state(Pa, h, rho_in, FS);"
    "  [dP_CV1, mmax_CV1] = fs_valve(m, rho_a, FS.Valves.Cv_CV1, Pa, FS);"
    "  P2 = max(Patm, Pa - dP_CV1);"
    "  [x2, rho2] = fs_line_state(P2, h, rho_a, FS);"
    "  S_out = [P2; h; x2; rho2; min([S(5), mmax_PV1, mmax_CV1]); S(6)];"
    "  dg.P = [Pa, P2];"
    "else"
    "  [rho_t, ~, x_t] = fs_trap_state(P_trap, h, f_N2, FS);"
    "  S_out = [P_trap; h; x_t; rho_t; S(5); S(6)];"
    "  dg.P = [P_trap, P_trap];"
    "end"
    "end"
    ];
    write_helper('sim_seg2_pv1.m', L);

    % 16. Tramo 3: tubo 2 / colector + venteo SV-2 + purga N2 SV-1 + dinamica de presion atrapada
    L = [
    "function [out, dg] = sim_seg3_tube2(u, FS)"
    hdr
    "% u   = [S2(6); u_PV1; u_XV1; u_SV2; u_SV1; f_N2; Pc; m_linea; m_iny; m_vent; P_atrapada]"
    "% out = [S3(6); mdot_vent_objetivo; dP_atrapada/dt; mdot_purga_in; mdot_salida_atrapada]"
    "if nargin < 2, FS = get_fs(); end"
    "nm = FS.Num; K = FS.Valves.K_cv_SI; Patm = FS.Chamber.P_atm; x_ch = FS.Valves.x_choke_gas;"
    "S = u(1:6); u_PV1 = u(7); u_XV1 = min(1, max(0, u(8))); u_SV2 = min(1, max(0, u(9))); u_SV1 = min(1, max(0, u(10)));"
    "f_N2 = u(11); Pc = u(12); m_line = max(0, u(13)); m_inj = max(0, u(14)); m_vent = max(0, u(15)); P_trap = u(16);"
    "h = S(2); m_purge = 0.0; m_out_trap = 0.0; v2 = 0.0;"
    "if u_PV1 > nm.u_open"
    "  % Linea abierta desde el tanque: tubo 2 con el gasto total; P_atrapada sigue al colector"
    "  P_in = S(1); rho_in = S(4);"
    "  v2 = m_line / (rho_in * FS.Line.A);"
    "  dP_t2 = FS.Line.f2 * (FS.Line.L2 / FS.Line.D) * 0.5 * rho_in * v2^2;"
    "  P3 = max(Patm, P_in - dP_t2);"
    "  [x3, rho3] = fs_line_state(P3, h, rho_in, FS);"
    "  S3 = [P3; h; x3; rho3; S(5); S(6)];"
    "  dPtrap = (P3 - P_trap) / nm.tau_trap_track;"
    "  f_gas = 0.0;"
    "  m_cap_vent = max(0, S(5) - m_inj);"
    "else"
    "  % Colector aislado: C dP/dt = mdot_purga - mdot_vent - mdot_salida(XV-1 -> inyector)"
    "  S3 = S;"
    "  [rho_t, C_t] = fs_trap_state(P_trap, h, f_N2, FS);"
    "  if u_SV1 > nm.u_open"
    "    rho_N2 = FS.Purge.P_N2 / (FS.Purge.R_N2 * FS.Purge.T_N2);"
    "    dP_in = min(FS.Purge.P_N2 - P_trap, x_ch * FS.Purge.P_N2);"
    "    m_purge = fs_orifice_flow(K / (FS.Valves.Cv_SV1 * u_SV1)^2, rho_N2, dP_in, FS);"
    "  end"
    "  if u_XV1 > nm.u_open"
    "    R_out = K/(FS.Valves.Cv_XV1*u_XV1)^2 + K/FS.Valves.Cv_CV2^2 + FS.Line.f3*(FS.Line.L3/FS.Line.D)/(2*FS.Line.A^2) + 1/(2*(FS.Inj.Cd*FS.Inj.A)^2);"
    "    dP_ch_out = (1 - f_N2) * fs_choke_dp_liq(P_trap, FS) + f_N2 * x_ch * P_trap;"
    "    m_out_trap = fs_orifice_flow(R_out, rho_t, min(P_trap - Pc, dP_ch_out), FS);"
    "  end"
    "  dPtrap = (m_purge - m_vent - m_out_trap) / C_t;"
    "  f_gas = f_N2;"
    "  m_cap_vent = nm.m_cap_inf;"
    "end"
    "% Venteo SV-2 a atmosfera desde el colector (Cv_SV2 + flujo critico liquido/gas)"
    "if u_SV2 > nm.u_open && S3(1) > Patm"
    "  dP_ch_v = (1 - f_gas) * fs_choke_dp_liq(S3(1), FS) + f_gas * x_ch * S3(1);"
    "  m_vent_t = fs_orifice_flow(K / (FS.Valves.Cv_SV2 * u_SV2)^2, S3(4), min(S3(1) - Patm, dP_ch_v), FS);"
    "  m_vent_t = min(m_vent_t, m_cap_vent);"
    "else"
    "  m_vent_t = 0.0;"
    "end"
    "out = [S3; m_vent_t; dPtrap; m_purge; m_out_trap];"
    "dg.v = v2;"
    "end"
    ];
    write_helper('sim_seg3_tube2.m', L);

    % 17. Tramo 4: valvula principal XV-1 + tubo 3/latiguillo + antirretorno CV-2
    L = [
    "function [S_out, dg] = sim_seg4_xv1(u, FS)"
    hdr
    "% u = [S3(6); u_XV1; u_PV1; m_iny; Pc]. Sale el estado a la entrada del inyector."
    "if nargin < 2, FS = get_fs(); end"
    "S = u(1:6); u_XV1 = min(1, max(0, u(7))); u_PV1 = u(8); m = max(0, u(9)); Pc = u(10);"
    "h = S(2); v3 = 0.0;"
    "if u_PV1 > FS.Num.u_open && u_XV1 > FS.Num.u_open"
    "  P_in = S(1); rho_in = S(4);"
    "  [dP_XV1, mmax_XV1] = fs_valve(m, rho_in, FS.Valves.Cv_XV1 * u_XV1, P_in, FS);"
    "  Pa = max(Pc, P_in - dP_XV1);"
    "  [~, rho_a] = fs_line_state(Pa, h, rho_in, FS);"
    "  v3 = m / (rho_a * FS.Line.A);"
    "  dP_t3 = FS.Line.f3 * (FS.Line.L3 / FS.Line.D) * 0.5 * rho_a * v3^2;"
    "  Pb = max(Pc, Pa - dP_t3);"
    "  [~, rho_b] = fs_line_state(Pb, h, rho_a, FS);"
    "  [dP_CV2, mmax_CV2] = fs_valve(m, rho_b, FS.Valves.Cv_CV2, Pb, FS);"
    "  P4 = max(Pc, Pb - dP_CV2);"
    "  [x4, rho4] = fs_line_state(P4, h, rho_b, FS);"
    "  S_out = [P4; h; x4; rho4; S(5); min(mmax_XV1, mmax_CV2)];"
    "  dg.P = [Pa, Pb, P4];"
    "else"
    "  S_out = [Pc; h; 0.0; S(4); S(5); 0.0];"
    "  dg.P = [Pc, Pc, Pc];"
    "end"
    "dg.v = v3;"
    "end"
    ];
    write_helper('sim_seg4_xv1.m', L);

    % 18. Placa inyectora: modelo de Dyer (SPI + HEM)
    L = [
    "function out = sim_injector(u, FS)"
    hdr
    "% u   = [S4(6); Pc; m_vent]"
    "% out = [mdot_objetivo; mdot_SPI; mdot_HEM; kappa; x_salida; T_salida_K; activo]"
    "% (a) entrada liquida a T_tanque: rho_l, s = s_l(T_tanque), P_v = P_sat(T_tanque) (Dyer clasico)"
    "% (b) entrada bifasica en equilibrio: s de la mezcla, P_v = P_entrada -> kappa = 1"
    "if nargin < 2, FS = get_fs(); end"
    "S = u(1:6); Pc = u(7); m_vent = max(0, u(8));"
    "P1 = S(1); h1 = S(2); x1 = S(3); rho1 = S(4);"
    "out = zeros(7, 1);"
    "if S(6) > 0 && P1 > Pc + 1.0"
    "  if FS.Model.line_flashing"
    "    [~, ~, ~, ~, ~, sl1, sv1] = n2o_props_P(P1, FS);"
    "    s1 = sl1 + x1 * (sv1 - sl1); Pv = P1;"
    "  else"
    "    [Pv, s1] = n2o_props_hl(h1, FS);"
    "  end"
    "  A_eff = FS.Inj.Cd * FS.Inj.A;"
    "  m_SPI = A_eff * sqrt(2 * rho1 * (P1 - Pc));"
    "  P_scan = linspace(max(Pc, FS.N2O.Tab.P(1)), max(Pc + 100.0, P1 * 0.999), FS.Num.N_hem)';"
    "  [~, rl2, rv2, hl2, hv2, sl2, sv2] = n2o_props_P(P_scan, FS);"
    "  x2 = min(1, max(0, (s1 - sl2) ./ (sv2 - sl2)));"
    "  rho2 = 1 ./ (x2 ./ rv2 + (1 - x2) ./ rl2);"
    "  h2 = hl2 + x2 .* (hv2 - hl2);"
    "  m_HEM = A_eff * max(rho2 .* sqrt(2 * max(0, h1 - h2)));"
    "  kappa = sqrt((P1 - Pc) / max(FS.Num.dP_kappa_min, Pv - Pc));"
    "  m_dyer = (kappa / (1 + kappa)) * m_SPI + (1 / (1 + kappa)) * m_HEM;"
    "  m_t = min([m_dyer, S(6), max(0, S(5) - m_vent)]);"
    "  [T_out, ~, ~, ~, ~, slc, svc] = n2o_props_P(Pc, FS);"
    "  x_out = min(1, max(0, (s1 - slc) / max(1e-6, svc - slc)));"
    "  out = [m_t; m_SPI; m_HEM; kappa; x_out; T_out; 1.0];"
    "end"
    "end"
    ];
    write_helper('sim_injector.m', L);
end

function write_helper(fname, L)
    fid = fopen(fname, 'w');
    assert(fid ~= -1, 'No se pudo crear %s', fname);
    C = cellstr(L);
    fprintf(fid, '%s\n', C{:});
    fclose(fid);
end

%% ========================================================================
%  PANELES GRAFICOS (6 FIGURAS + COMPARACION SIMULINK)
%  ========================================================================
function plot_all_figures(FS, CFG, Sim50, Burn50, Sw, Cmp)
    % Solo se cierran las figuras de resultados (Tag 'FS_plot'); la GUI no se toca.
    close(findall(groot, 'Type', 'figure', 'Tag', 'FS_plot'));
    N_vec = Sw.N_vec; idx_best = Sw.idx_best;

    % --- Figura 1: Secuencia operativa y cascada hidraulica ---
    mk_fig('1 - Secuencia Operativa y Cascada Hidraulica', [40, 60, 1250, 740]);
    subplot(2,2,1); hold on; grid on; box on;
    plot(Sim50.t, Sim50.u_PV1, 'LineWidth', 2.0, 'DisplayName', 'PV-1 (Aislamiento)');
    plot(Sim50.t, Sim50.u_XV1, 'LineWidth', 2.0, 'DisplayName', 'XV-1 (Main Valve)');
    plot(Sim50.t, Sim50.u_SV2, '--', 'LineWidth', 1.8, 'DisplayName', 'SV-2 (Venteo/Bleed)');
    plot(Sim50.t, Sim50.u_SV1, '-.', 'LineWidth', 1.8, 'DisplayName', 'SV-1 (Purga N2)');
    ylim([-0.1, 1.25]); xlabel('Tiempo t [s]'); ylabel('Apertura [0-1]');
    title('1. Secuencia de actuacion de valvulas'); legend('Location', 'best');

    subplot(2,2,2); hold on; grid on; box on;
    plot(Sim50.t, Sim50.P_tank/1e5,   'LineWidth', 2.0, 'DisplayName', 'P_{tank}');
    plot(Sim50.t, Sim50.P_node1/1e5,  'LineWidth', 1.5, 'DisplayName', 'P_1 (Post Tubo 1)');
    plot(Sim50.t, Sim50.P_node2/1e5,  'LineWidth', 1.5, 'DisplayName', 'P_2 (Post PV-1/CV-1)');
    plot(Sim50.t, Sim50.P_node3/1e5,  'LineWidth', 1.5, 'DisplayName', 'P_3 (Colector)');
    plot(Sim50.t, Sim50.P_inj_in/1e5, 'LineWidth', 2.0, 'DisplayName', 'P_{inj,in}');
    plot(Sim50.t, Sim50.P_c/1e5,      '--k', 'LineWidth', 1.8, 'DisplayName', 'P_c (Camara)');
    xlabel('Tiempo t [s]'); ylabel('Presion [bar]');
    title('2. Evolucion de presiones por nodo'); legend('Location', 'best');

    subplot(2,2,3); hold on; grid on; box on;
    plot(Sim50.t, Sim50.mdot_inj,      'LineWidth', 2.0, 'DisplayName', sprintf('mdot_{Dyer} (N=%d)', FS.Inj.N_orif));
    plot(Sim50.t, Sim50.mdot_evap,     'LineWidth', 1.8, 'DisplayName', 'mdot_{evap} (Tanque)');
    plot(Sim50.t, Sim50.mdot_vent,     '--', 'LineWidth', 1.8, 'DisplayName', 'mdot_{vent} (SV-2)');
    plot(Sim50.t, Sim50.mdot_purge,    '-.', 'LineWidth', 1.8, 'DisplayName', 'mdot_{purga} (SV-1, N2)');
    plot(Sim50.t, Sim50.mdot_out_trap, ':',  'LineWidth', 1.8, 'DisplayName', 'mdot colector -> inyector (PV-1 cerrada)');
    xlabel('Tiempo t [s]'); ylabel('Gasto masico [kg/s]');
    title(sprintf('3. Caudales masicos (Config. actual: N_{orif}=%d)', FS.Inj.N_orif)); legend('Location', 'best');

    subplot(2,2,4); hold on; grid on; box on;
    plot(Sim50.t, Sim50.dP_line/1e5, 'LineWidth', 2.0, 'DisplayName', '\DeltaP_{linea} [bar]');
    plot(Sim50.t, Sim50.dP_inj/1e5,  '--', 'LineWidth', 1.8, 'DisplayName', '\DeltaP_{iny} [bar]');
    plot(Sim50.t, Sim50.v_line,      '-.', 'LineWidth', 1.8, 'DisplayName', 'v_{linea,max} [m/s]');
    xlabel('Tiempo t [s]'); ylabel('\DeltaP [bar] / Velocidad [m/s]');
    title('4. Perdidas de carga y velocidad en linea'); legend('Location', 'best');

    % --- Figura 2: Temperaturas del sistema y salida del inyector (CEA) ---
    mk_fig('2 - Temperaturas del Sistema y Salida del Inyector (CEA)', [60, 70, 1200, 520]);
    subplot(1,2,1); hold on; grid on; box on;
    plot(Sim50.t, Sim50.T_C,         'LineWidth', 2.0, 'DisplayName', 'T_{tanque} [°C]');
    plot(Sim50.t, Sim50.T_inj_in_C,  'LineWidth', 2.0, 'DisplayName', 'T_{inj,entrada} [°C]');
    plot(Sim50.t, Sim50.T_inj_out_C, '-r', 'LineWidth', 2.2, 'DisplayName', 'T_{inj,salida} (CEA) [°C]');
    xlabel('Tiempo t [s]'); ylabel('Temperatura [°C]');
    title('1. Evolucion de temperaturas en secuencia (50 L)');
    legend('Location', 'best');

    subplot(1,2,2); hold on; grid on; box on;
    idx_burn = Sim50.mdot_inj > 1e-3 & ~isnan(Sim50.T_inj_out_C);
    if any(idx_burn)
        plot(Sim50.t(idx_burn), Sim50.T_inj_out_C(idx_burn), '-r', 'LineWidth', 2.2, 'DisplayName', 'T_{inj,salida} [°C]');
        yyaxis right;
        plot(Sim50.t(idx_burn), Sim50.x_inj_out(idx_burn)*100, '--b', 'LineWidth', 1.8, 'DisplayName', 'x_{inj,salida} [%]');
        ylabel('Titulo de vapor a salida inyector [%]');
    end
    yyaxis left;
    xlabel('Tiempo t [s]'); ylabel('Temperatura salida inyector [°C]');
    title('2. Salida del inyector durante inyeccion (entrada CEA)');
    legend('Location', 'best');

    % --- Figura 3: Descarga transitoria del tanque de N2O (50 L) ---
    mk_fig('3 - Descarga Transitoria del Tanque N2O (50 L)', [80, 80, 1250, 700]);
    subplot(2,3,1); plot(Burn50.t, Burn50.T_C, 'LineWidth', 2.0); grid on; xlabel('t [s]'); ylabel('T [°C]'); title('1. Temperatura tanque');
    subplot(2,3,2); hold on; grid on;
    plot(Burn50.t, Burn50.P_tank/1e5, 'LineWidth', 2.0, 'DisplayName', 'P_{tank}');
    plot(Burn50.t, Burn50.P_inj_in/1e5, '--', 'LineWidth', 1.6, 'DisplayName', 'P_{inj,in}');
    xlabel('t [s]'); ylabel('Presion [bar]'); title('2. Presiones'); legend('Location', 'best');
    subplot(2,3,3); hold on; grid on;
    plot(Burn50.t, Burn50.mdot_inj, 'LineWidth', 2.0, 'DisplayName', 'mdot_{Dyer}');
    plot(Burn50.t, Burn50.mdot_evap, '--', 'LineWidth', 1.6, 'DisplayName', 'mdot_{evap}');
    xlabel('t [s]'); ylabel('[kg/s]'); title('3. Caudales'); legend('Location', 'best');
    subplot(2,3,4); plot(Burn50.t, Burn50.m_l - Burn50.m_l(1), 'LineWidth', 2.0); grid on; xlabel('t [s]'); ylabel('\Deltam_l [kg]'); title('4. Variacion masa liquida');
    subplot(2,3,5); plot(Burn50.t, Burn50.m_v - Burn50.m_v(1), 'LineWidth', 2.0); grid on; xlabel('t [s]'); ylabel('\Deltam_v [kg]'); title('5. Masa vaporizada interna');
    subplot(2,3,6); plot(Burn50.t, Burn50.rho_l, 'LineWidth', 2.0); grid on; xlabel('t [s]'); ylabel('\rho_l [kg/m^3]'); title('6. Densidad liquido');

    % --- Figura 4: Perfil de presiones y perdidas por componente (nodos reales de la simulacion) ---
    mk_fig('4 - Perfil de Presiones y Perdidas por Componente', [100, 100, 1150, 480]);
    subplot(1,2,1);
    nodos_nombres = {'1.Tanque', '2.V.Man', '3.Tubo1', '4.PV-1', '5.CV-1', '6.Tubo2', '7.XV-1', '8.Flex', '9.CV-2', '10.Camara'};
    plot(1:10, Sim50.P_profile_nom / 1e5, '-o', 'LineWidth', 2.2, 'MarkerSize', 7);
    grid on; box on; set(gca, 'XTick', 1:10, 'XTickLabel', nodos_nombres); xtickangle(30);
    ylabel('Presion absoluta [bar]'); title('1. Perfil de presiones en punto nominal');

    subplot(1,2,2);
    comp_nombres = {'V.Manual', 'Tubo1', 'PV-1', 'CV-1', 'Tubo2', 'XV-1', 'Tubo3+Flex', 'CV-2'};
    dP_comp_bar = Sim50.dP_breakdown_nom / 1e5;
    bar(1:8, dP_comp_bar);
    grid on; box on; set(gca, 'XTick', 1:8, 'XTickLabel', comp_nombres); xtickangle(30);
    ylabel('Caida de presion \DeltaP_i [bar]');
    title(sprintf('2. Perdidas por elemento (Total \\DeltaP_{linea} = %.2f bar)', sum(dP_comp_bar)));

    % --- Figura 5: Modelo de Dyer, flashing y dimensionado ---
    mk_fig('5 - Modelo de Dyer, Flashing y Dimensionado', [120, 90, 1250, 680]);
    subplot(2,2,1); hold on; grid on; box on;
    plot(Sim50.t, Sim50.mdot_SPI, '--b', 'LineWidth', 1.8, 'DisplayName', 'mdot_{SPI}');
    plot(Sim50.t, Sim50.mdot_inj, '-r',  'LineWidth', 2.2, 'DisplayName', 'mdot_{Dyer}');
    plot(Sim50.t, Sim50.mdot_HEM, '-.k', 'LineWidth', 1.8, 'DisplayName', 'mdot_{HEM}');
    xlabel('t [s]'); ylabel('[kg/s]'); title('1. Comparativa SPI vs Dyer vs HEM'); legend('Location', 'best');

    subplot(2,2,2); hold on; grid on; box on;
    plot(Sim50.t, Sim50.x_node1*100, 'LineWidth', 1.6, 'DisplayName', 'x_1 (Post V.Man + Tubo 1)');
    plot(Sim50.t, Sim50.x_node2*100, 'LineWidth', 1.8, 'DisplayName', 'x_2 (Post PV-1 + CV-1)');
    plot(Sim50.t, Sim50.x_node3*100, 'LineWidth', 1.8, 'DisplayName', 'x_3 (Colector Tubo 2)');
    plot(Sim50.t, Sim50.x_inj_in*100, 'LineWidth', 2.2, 'DisplayName', 'x_{inj,in}');
    plot(Sim50.t, Sim50.x_inj_out*100, '--r', 'LineWidth', 1.8, 'DisplayName', 'x_{salida iny} (isoentropico a P_c)');
    xlabel('t [s]'); ylabel('Titulo vapor x [%]');
    if FS.Model.line_flashing
        title('2. Flashing a lo largo de la linea (modelo b)');
    else
        title('2. Linea sin flashing (modelo a): flashing solo en el inyector');
    end
    legend('Location', 'best');

    subplot(2,2,3); hold on; grid on; box on;
    plot(Sim50.t, Sim50.alpha_inj*100, '-m', 'LineWidth', 2.0, 'DisplayName', '\alpha_{inj} [%]');
    plot(Sim50.t, Sim50.kappa_dyer*50, '--k', 'LineWidth', 1.8, 'DisplayName', '50 \times \kappa_{Dyer}');
    xlabel('t [s]'); ylabel('Valor'); title('3. Fraccion de hueco y parametro \kappa'); legend('Location', 'best');

    subplot(2,2,4); hold on; grid on; box on;
    plot(N_vec, Sw.mdot_med*1000, '-o', 'LineWidth', 2.0, 'DisplayName', 'Gasto medio [g/s]');
    plot(N_vec, Sw.mdot_max*1000, '--s', 'LineWidth', 1.5, 'DisplayName', 'Gasto pico [g/s]');
    yline(CFG.Sweep.mdot_obj*1000, ':r', 'LineWidth', 1.8, 'DisplayName', 'Objetivo');
    xline(N_vec(idx_best), '--g', 'LineWidth', 1.8, 'DisplayName', sprintf('N=%d', N_vec(idx_best)));
    xlabel('Numero de orificios N_{orif}'); ylabel('[g/s]'); title('4. Dimensionado de orificios'); legend('Location', 'best');

    % --- Figura 6: Presion de inyeccion y margen de estabilidad ---
    mk_fig('6 - Presion de Inyeccion y Estabilidad', [140, 110, 950, 440]);
    yyaxis left;
    plot(N_vec, Sw.Pinj_med, '-b', 'LineWidth', 2.0, 'DisplayName', 'P_{inj,in} media');
    ylabel('P_{inj,in} media [bar]');
    yyaxis right;
    plot(N_vec, Sw.dPinj_ratio, '--m', 'LineWidth', 1.8, 'DisplayName', '\DeltaP_{inj}/P_c');
    yline(20, ':k', 'LineWidth', 1.4, 'DisplayName', 'Referencia 20%');
    ylabel('\DeltaP_{inj} / P_c [%]');
    xlabel('Numero de orificios N_{orif}');
    title('Presion de inyeccion y relacion \DeltaP_{inj}/P_c');
    grid on; box on; legend('Location', 'best');

    % --- Figura 7: Verificacion MATLAB vs Simulink ---
    if ~isempty(Cmp)
        mk_fig('7 - Verificacion MATLAB vs Simulink (sim)', [160, 120, 1250, 650]);
        for i = 1:numel(Cmp.cols)
            subplot(2,3,i); hold on; grid on; box on;
            plot(Cmp.t, Cmp.Ym(:, i), '-', 'LineWidth', 2.2, 'DisplayName', 'MATLAB');
            plot(Cmp.t, Cmp.Ys(:, Cmp.cols(i)), '--', 'LineWidth', 1.6, 'DisplayName', 'Simulink');
            xlabel('t [s]'); ylabel(Cmp.names{i});
            title(sprintf('%s  (err. rel. %.1e)', Cmp.names{i}, Cmp.err_rel(i)));
            legend('Location', 'best');
        end
        if Cmp.ok
            sgtitle(sprintf('MATLAB y Simulink coinciden (tol. %.0e)', Cmp.tol));
        else
            sgtitle(sprintf('DISCREPANCIA MATLAB vs Simulink (tol. %.0e)', Cmp.tol));
        end
    end
end

function f = mk_fig(name, pos)
    f = figure('Name', name, 'Color', 'w', 'Position', pos, 'Tag', 'FS_plot');
end
