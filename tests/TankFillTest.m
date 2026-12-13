classdef TankFillTest < matlab.unittest.TestCase
%TANKFILLTEST Control de llenado del deposito (README, seccion 6.4) y propiedades del N2O.

    methods (TestClassSetup)
        function setupPath(~)
            addpath(fileparts(fileparts(mfilename('fullpath'))));
            fs_setup();
        end
    end

    methods (Test)
        function saturationAt25C(tc)
            FS = build_fs_struct(fs_default_config());
            [P, rho_l] = n2o_props(298.15, FS);
            tc.verifyEqual(P / 1e5, 56.60, 'AbsTol', 0.01);
            tc.verifyEqual(rho_l, 743.9, 'AbsTol', 0.5);
        end

        function propertyTableRoundTrip(tc)
            FS = build_fs_struct(fs_default_config());
            T  = [250; 270; 290; 300];
            P  = arrayfun(@(t) n2o_props(t, FS), T);
            tc.verifyEqual(n2o_props_P(P, FS), T, 'AbsTol', 0.05);
        end

        function nominalLoadIsOk(tc)
            f = TankFillTest.fill(35.0, 25, 'adjust');
            tc.verifyEqual(f.status, 'ok');
            tc.verifyEqual(f.ullage_L, 3.96, 'AbsTol', 0.01);
        end

        function lowUllageWarns(tc)
            f = TankFillTest.fill(36.5, 25, 'adjust');
            tc.verifyEqual(f.status, 'low_ullage');
            tc.verifyEqual(f.ullage_L, 1.25, 'AbsTol', 0.01);
            tc.verifyEqual(f.T_full_C, 26.4, 'AbsTol', 0.05);
        end

        function overfillIsAdjusted(tc)
            f = TankFillTest.fill(37.5, 25, 'adjust');
            tc.verifyEqual(f.status, 'adjusted');
            tc.verifyEqual(f.m_used, 36.36, 'AbsTol', 0.01);
        end

        function hotOverfillIsAdjusted(tc)
            f = TankFillTest.fill(35.0, 30, 'adjust');
            tc.verifyEqual(f.status, 'adjusted');
            tc.verifyEqual(f.m_used, 33.72, 'AbsTol', 0.01);
        end

        function overfillIsBlocked(tc)
            f = TankFillTest.fill(37.5, 25, 'block');
            tc.verifyEqual(f.status, 'blocked');
        end

        function blockedPipelineDoesNotRun(tc)
            CFG = fs_default_config();
            CFG.Tank.m_tot0_50 = 37.5;
            CFG.Tank.overfill_action = 'block';
            opts = struct('plot', false, 'open_model', false, 'to_workspace', false);
            out = run_complete_pipeline(CFG, false, opts);
            tc.verifyFalse(out.ok);
            tc.verifyEmpty(out.Sim50);
        end
    end

    methods (Static, Access = private)
        function f = fill(m, T0_C, action)
            CFG = fs_default_config();
            CFG.Tank.m_tot0_50 = m;
            CFG.Tank.T0_C = T0_C;
            CFG.Tank.overfill_action = action;
            FS = build_fs_struct(CFG);
            f  = FS.Tank.fill;
        end
    end
end
