function pe = expected_release(spike_times, p, tau_rec)
% EXPECTED_RELEASE  Expected release per spike, p x, with x the occupancy
%   just before each spike from the Tsodyks-Markram equations on the
%   background page (x starts at 1, recovers toward 1 between spikes with
%   time constant tau_rec, and becomes (1 - p) x at each spike).
%
% TODO: write this. Return one value per spike (a row vector). With
% tau_rec = 0 every value should be p.
pe = NaN(1, numel(spike_times));   % placeholder: replace with your code
end
