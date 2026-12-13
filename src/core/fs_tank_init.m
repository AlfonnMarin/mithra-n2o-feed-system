function [ml, mv] = fs_tank_init(FS, m_tot)
%FS_TANK_INIT Reparto inicial liquido/vapor del tanque en volumen fijo.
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
