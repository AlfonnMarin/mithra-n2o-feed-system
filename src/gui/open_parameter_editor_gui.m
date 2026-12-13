function open_parameter_editor_gui(CFG_init, build_slx, fill0)
%OPEN_PARAMETER_EDITOR_GUI Ventana interactiva para editar parametros y recalcular.
    delete(findall(groot, 'Type', 'figure', 'Tag', 'FS_GUI'));
    fig = uifigure('Name', ['Editor de Parametros - Sistema de Alimentacion (v' fs_version() ')'], ...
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
