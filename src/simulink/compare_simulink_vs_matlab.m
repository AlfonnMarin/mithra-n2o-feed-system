function Cmp = compare_simulink_vs_matlab(FS, Sim)
%COMPARE_SIMULINK_VS_MATLAB Simula FS_Simulink.slx con sim() y lo compara con el simulador MATLAB.
    % Simula el .slx con sim() y lo compara con run_fs_simulation (mismo FS, mismas funciones).
    Cmp = [];
    paths = fs_paths();
    mdl = paths.model;
    if ~bdIsLoaded(mdl)
        load_system(paths.model_file);
    end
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
