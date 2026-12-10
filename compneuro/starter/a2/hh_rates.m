function [an, bn, am, bm, ah, bh] = hh_rates(V)
% HH_RATES  Opening and closing rates (per ms) of the n, m and h gates at V (mV).
%   V can be a number or an array. The 0/0 points of alpha_n (-55 mV) and
%   alpha_m (-40 mV) are caught: their limits are 0.1 and 1 per ms.
ratio = @(x) (abs(x) < 1e-7) + (abs(x) >= 1e-7) .* 0.1 .* x ./ (1 - exp(-0.1 * (x + (abs(x) < 1e-7))));
an = 0.1 * ratio(V + 55);      % 0.01 (V+55) / (1 - exp(-0.1 (V+55)))
bn = 0.125 * exp(-0.0125 * (V + 65));
am = ratio(V + 40);            % 0.1 (V+40) / (1 - exp(-0.1 (V+40)))
bm = 4.0 * exp(-0.0556 * (V + 65));
ah = 0.07 * exp(-0.05 * (V + 65));
bh = 1.0 ./ (1.0 + exp(-0.1 * (V + 35)));
end
