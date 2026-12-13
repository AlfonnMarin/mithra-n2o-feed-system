function [err_m, err_E_pct] = tank_balance_check(FS, Res, dt)
%TANK_BALANCE_CHECK Error a posteriori de los balances de masa y energia del tanque.
    % Comprueba a posteriori la conservacion de masa y energia del tanque (deberian ser ~0).
    N  = numel(Res.t);
    U  = zeros(N, 1); hl = zeros(N, 1); hlv = zeros(N, 1);
    for k = 1:N
        [P, ~, ~, vv, hl(k), hlv(k), ul] = n2o_props(Res.T_K(k), FS);
        uv   = hl(k) + hlv(k) - P*vv;
        U(k) = Res.m_l(k)*ul + Res.m_v(k)*uv;
    end
    m      = Res.m_l + Res.m_v;
    m_out  = dt * sum(Res.mdot_tank(1:N-1));
    H_out  = dt * sum(Res.mdot_tank(1:N-1) .* hl(1:N-1));
    err_m  = (m(1) - m(N)) - m_out;
    escala = max(m_out * hlv(1), eps);
    err_E_pct = ((U(1) - U(N)) - H_out) / escala * 100;
end
