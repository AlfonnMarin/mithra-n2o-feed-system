function plot_all_figures(FS, CFG, Sim50, Burn50, Sw, Cmp)
%PLOT_ALL_FIGURES Dibuja las figuras de resultados (1-6) y la comparacion con Simulink (7).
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
