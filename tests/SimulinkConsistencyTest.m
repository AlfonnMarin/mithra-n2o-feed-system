classdef SimulinkConsistencyTest < matlab.unittest.TestCase
%SIMULINKCONSISTENCYTEST Genera build/FS_Simulink.slx, lo simula y lo compara con el simulador MATLAB.
%   Se omite (no falla) si Simulink no esta instalado.

    methods (TestClassSetup)
        function requireSimulink(tc)
            addpath(fileparts(fileparts(mfilename('fullpath'))));
            fs_setup();
            tc.assumeTrue(~isempty(ver('simulink')) && license('test', 'Simulink'), ...
                'Simulink no esta disponible: se omite la comparacion MATLAB vs Simulink.');
        end
    end

    methods (TestMethodTeardown)
        function closeModel(~)
            P = fs_paths();
            if bdIsLoaded(P.model), close_system(P.model, 0); end
        end
    end

    methods (Test)
        function matlabAndSimulinkAgree(tc)
            CFG = fs_default_config();
            FS  = build_fs_struct(CFG);
            P   = fs_paths();
            save(P.data_file, 'FS');
            clear get_fs;
            build_fs_simulink_model(FS, false);
            tc.verifyTrue(isfile(P.model_file));

            Sim = run_fs_simulation(FS, FS.Tank.m_tot0_50, FS.Seq.t_end, FS.Seq.dt, true);
            Cmp = compare_simulink_vs_matlab(FS, Sim);
            tc.assertNotEmpty(Cmp, 'La simulacion de Simulink no produjo telemetria.');
            tc.verifyTrue(Cmp.ok, sprintf('Error relativo maximo %.3g > %.1g', max(Cmp.err_rel), Cmp.tol));
        end
    end
end
