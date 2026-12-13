function build_fs_simulink_model(FS, open_model)
%BUILD_FS_SIMULINK_MODEL Genera FS_Simulink.slx con las mismas funciones de bloque que el simulador MATLAB.
%   BUILD_FS_SIMULINK_MODEL(FS) crea build/FS_Simulink.slx y lo abre.
%   BUILD_FS_SIMULINK_MODEL(FS, false) lo crea y lo deja cargado sin abrirlo (ejecucion sin pantalla).
%   Los bloques Interpreted MATLAB Function llaman a las funciones de src/blocks, que leen FS con
%   get_fs() desde build/fs_data.mat. El PreLoadFcn del modelo ejecuta fs_setup, de modo que el
%   .slx se puede abrir mas tarde en otra sesion de MATLAB sin preparar el path a mano.
    if nargin < 2, open_model = true; end
    paths = fs_paths();
    mdl = paths.model;
    fprintf('[2/5] Construyendo %s.slx (solver %s, dt = %.4g s)...\n', mdl, FS.Num.slx_solver, FS.Seq.dt);

    if bdIsLoaded(mdl)
        close_system(mdl, 0);
    end
    if isfile(paths.model_file)
        delete(paths.model_file);
    end

    setup_cmd = sprintf('addpath(''%s''); fs_setup;', strrep(paths.root, '''', ''''''));
    new_system(mdl);
    set_param(mdl, 'StopTime', sprintf('%.17g', FS.Seq.t_end), ...
        'PreLoadFcn', setup_cmd, ...
        'InitFcn', [setup_cmd ' clear get_fs; FS = get_fs();'], ...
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

    save_system(mdl, paths.model_file);
    if open_model
        open_system(mdl);
        fprintf('      Modelo guardado y abierto: %s\n', paths.model_file);
    else
        fprintf('      Modelo guardado: %s\n', paths.model_file);
    end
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
