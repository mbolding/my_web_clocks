function t1 = first_spike_after(spikes, t_on)
% FIRST_SPIKE_AFTER  Time (ms) of the first spike at or after t_on, or NaN if none.
%   spikes is a vector of spike times from find_spikes; t_on defaults to the
%   start of the step (50 ms).
%
%   TODO: write this. Decide what to do with a trial that fired on its own
%   just before t_on (see "What to watch for" on the background page), and
%   say so in your report.
P = hh_params();
if nargin < 2, t_on = P.T_HOLD; end
t1 = NaN;   % placeholder: replace with your code
end
