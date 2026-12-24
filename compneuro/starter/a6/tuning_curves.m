function rates = tuning_curves(theta, prefs, P)
% TUNING_CURVES  Mean rates f_i(theta) in spikes/s, von Mises tuning:
%   f_i(theta) = r0 + rmax exp(kappa (cos(theta - theta_i) - 1)).
%   theta can be one direction or a vector of them (radians). The result
%   has one row per direction and one column per neuron. P is a6_params()
%   or a copy with other values (P.KAPPA, P.R0, P.RMAX).
if nargin < 3, P = a6_params(); end
theta = theta(:);
prefs = prefs(:)';
d = repmat(theta, 1, numel(prefs)) - repmat(prefs, numel(theta), 1);
rates = P.R0 + P.RMAX * exp(P.KAPPA * (cos(d) - 1));
end
