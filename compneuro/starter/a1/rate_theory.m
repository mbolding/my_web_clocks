function rate = rate_theory(RI, tau_m, P)
% RATE_THEORY  Firing rate (Hz) for a constant input RI with no noise, from
% the background page: T_ISI = t_ref + tau_m ln(RI / (RI - (V_th - E_L))).
gap = P.V_TH - P.E_L;
if RI <= gap
    rate = 0;
else
    rate = 1000 / (P.T_REF + tau_m * log(RI / (RI - gap)));
end
end
