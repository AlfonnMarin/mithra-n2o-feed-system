classdef FsRegressionTest < matlab.unittest.TestCase
%FSREGRESSIONTEST Pruebas de regresion frente a los resultados de referencia del README (seccion 8).
%   No necesitan Simulink ni pantalla. Ejecutar con:  results = runtests('tests');

    properties (Constant)
        RelTol = 2e-3;      % tolerancia relativa sobre los valores de referencia
    end

    properties (SetAccess = private)
        Out     % resultado de run_complete_pipeline con la configuracion por defecto
    end

    methods (TestClassSetup)
        function runDefaultPipeline(tc)
            addpath(fileparts(fileparts(mfilename('fullpath'))));
            fs_setup();
            opts = struct('plot', false, 'open_model', false, 'to_workspace', false);
            tc.Out = run_complete_pipeline(fs_default_config(), false, opts);
        end
    end

    methods (Test)
        function pipelineCompletes(tc)
            tc.verifyTrue(tc.Out.ok, tc.Out.msg);
            tc.verifyEqual(tc.Out.fill.status, 'ok');
        end

        function initialTankState(tc)
            T = tc.Out.FS.Tank;
            tc.verifyEqual(T.P_sat0 / 1e5, 56.60, 'AbsTol', 0.01);
            tc.verifyEqual(T.ml0_50, 34.247, 'AbsTol', 1e-3);
            tc.verifyEqual(T.mv0_50, 0.753, 'AbsTol', 1e-3);
            tc.verifyEqual(T.V_ullage0_L, 3.96, 'AbsTol', 0.01);
        end

        function nominalBurn(tc)
            s = tc.Out.summary;
            tc.verifyEqual(s.mdot_nom, 0.4526, 'RelTol', tc.RelTol);
            tc.verifyEqual(s.P_inj_in_bar, 47.48, 'RelTol', tc.RelTol);
            tc.verifyEqual(s.dPinj_Pc_pct, 58.7, 'AbsTol', 0.1);
            tc.verifyEqual(s.T_out_C, -1.70, 'AbsTol', 0.02);
            tc.verifyEqual(s.x_out_pct, 24.1, 'AbsTol', 0.1);
        end

        function massesAndPurge(tc)
            s = tc.Out.summary;
            tc.verifyEqual(s.m_inj, 2.320, 'AbsTol', 5e-3);
            tc.verifyEqual(s.m_vent, 0.925, 'AbsTol', 5e-3);
            tc.verifyEqual(s.m_bleed, 0.856, 'AbsTol', 5e-3);
            tc.verifyEqual(s.m_N2, 0.1545, 'AbsTol', 1e-3);
        end

        function tankBalancesClose(tc)
            s = tc.Out.summary;
            tc.verifyLessThan(abs(s.err_mass), 1e-9);
            tc.verifyLessThan(abs(s.err_energy_pct), 0.05);
        end

        function orificeSweep(tc)
            s = tc.Out.summary;
            tc.verifyEqual(s.N_best, 15);
            tc.verifyEqual(s.N_interp, 15.37, 'AbsTol', 0.05);
        end

        function lineFlashingModelB(tc)
            CFG = fs_default_config();
            CFG.Model.line_flashing = true;
            FS  = build_fs_struct(CFG);
            R   = run_fs_simulation(FS, FS.Tank.m_tot0_50, FS.Seq.t_XV1_off, FS.Seq.dt, true);
            idx = R.t >= FS.Seq.t_XV1_on + FS.Post.t_settle & R.t <= FS.Seq.t_XV1_off;
            tc.verifyEqual(mean(R.mdot_inj(idx)), 0.405, 'RelTol', 5e-3);
        end
    end
end
