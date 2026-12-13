function [fst, m_used] = check_tank_fill(FS, m_req)
%CHECK_TANK_FILL Comprueba que la carga del tanque deja camara de vapor; avisa, ajusta o bloquea.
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
