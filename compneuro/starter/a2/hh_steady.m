function [n, m, h] = hh_steady(V)
% HH_STEADY  Steady-state values of the gates n, m and h at voltage V (mV).
[an, bn, am, bm, ah, bh] = hh_rates(V);
n = an ./ (an + bn);
m = am ./ (am + bm);
h = ah ./ (ah + bh);
end
