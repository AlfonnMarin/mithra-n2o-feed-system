function [x, rho] = fs_mix_state(P, h, FS)
%FS_MIX_STATE Mezcla isoentalpica de N2O en equilibrio a presion P.
%   Devuelve el titulo x y la densidad de mezcla rho. Admite P vector columna.
    [~, rl, rv, hl, hv] = n2o_props_P(P, FS);
    x = min(1, max(0, (h - hl) ./ (hv - hl)));
    rho = 1 ./ (x ./ rv + (1 - x) ./ rl);
end
