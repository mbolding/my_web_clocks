function spread = first_spike_spread(spike_trains)
% FIRST_SPIKE_SPREAD  How much the first spike moves from trial to trial:
%   the standard deviation of its time, in ms. Smaller means more reliable.
%
%   spike_trains  a cell array with one vector of spike times (ms) per trial

% TODO step 3:
%   - make a list of the first spike time of every trial. If
%     s = spike_trains{k} is trial k's spike times, s(1) is its first. Skip
%     a trial with no spikes.
%   - set spread to the standard deviation of that list (std)
%   Then look at the raster: is the first spike the same event on every trial?
spread = NaN;   % placeholder: replace this line
end
