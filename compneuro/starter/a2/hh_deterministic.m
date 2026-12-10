function V = hh_deterministic(t, I)
% HH_DETERMINISTIC  Euler-step the smooth Hodgkin-Huxley model.
%   V = hh_deterministic(t, I): t, evenly spaced time points (ms); I, the
%   input current at each (uA/cm^2). Each step updates the gates first and
%   then the voltage with the new gates, the same order hh_stochastic uses.
%   Returns V (mV) at each t, as a row.
P = hh_params();
dt = t(2) - t(1);
[n, m, h] = hh_steady(P.V_REST);
V = zeros(1, numel(t));
V(1) = P.V_REST;
for i = 1:numel(t) - 1
    [an, bn, am, bm, ah, bh] = hh_rates(V(i));
    n = n + dt * (an * (1 - n) - bn * n);
    m = m + dt * (am * (1 - m) - bm * m);
    h = h + dt * (ah * (1 - h) - bh * h);
    I_ion = P.G_NA * m^3 * h * (V(i) - P.E_NA) + P.G_K * n^4 * (V(i) - P.E_K) ...
            + P.G_L * (V(i) - P.E_L);
    V(i + 1) = V(i) + dt * (I(i) - I_ion) / P.CM;
end
end
