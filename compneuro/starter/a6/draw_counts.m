function counts = draw_counts(theta_encoded, prefs, P)
% DRAW_COUNTS  One trial of Poisson spike counts, one per neuron (a row),
%   with mean f_i(theta) T. theta_encoded is the direction the neurons
%   encode on this trial, in radians. Without input noise it is the true
%   direction; with input noise it is the true direction plus that
%   trial's shift delta.
if nargin < 3, P = a6_params(); end
rates = tuning_curves(theta_encoded, prefs, P);
counts = poisson_draw(rates(1, :) * P.T_COUNT);
end
