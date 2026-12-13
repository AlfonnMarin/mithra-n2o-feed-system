function m_line = sim_line_flow(u, FS)
%SIM_LINE_FLOW Bloque de gasto por la linea principal (tanque -> colector).
    % u = [mdot_iny; mdot_vent; u_PV1]. Solo hay gasto desde el tanque con PV-1 abierta.
    if nargin < 2, FS = get_fs(); end
    m_line = double(u(3) > FS.Num.u_open) * (max(0, u(1)) + max(0, u(2)));
end
