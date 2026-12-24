function [f, se] = failure_fraction(K, spike_times, t_settle)
% FAILURE_FRACTION  The fraction of spikes after t_settle (s) with K = 0,
%   and its standard error sqrt(f (1 - f) / M) over the M spikes counted.
%
% TODO: write this.
if nargin < 3
    P = a3_params();
    t_settle = P.T_SETTLE;
end
f = NaN;    % placeholder
se = NaN;   % placeholder
end
