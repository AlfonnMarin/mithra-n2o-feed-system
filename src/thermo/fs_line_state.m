function [x, rho] = fs_line_state(P, h, rho_in, FS)
%FS_LINE_STATE Estado del fluido en la linea tras una caida de presion.
%   Modelo (a) liquido sin flashing o (b) flashing en equilibrio, segun FS.Model.line_flashing.
    % (a) line_flashing = false: liquido sin flashing (metaestable): x = 0 y rho = rho de entrada.
    % (b) line_flashing = true : flashing isoentalpico en equilibrio a la presion local P.
    if FS.Model.line_flashing
        [x, rho] = fs_mix_state(P, h, FS);
    else
        x = 0.0; rho = rho_in;
    end
end
