function R = reliability_corr(spike_trains, t_max, width, dt)
% RELIABILITY_CORR  The correlation measure of reliability (optional, for
%   the stretch goal).
%
%   spike_trains  a cell array of spike-time vectors (ms), one per trial
%   t_max         length of a trial, ms
%   width         width of the Gaussian bump put at every spike, ms
%   dt            time step for the smoothed curves, ms
%
%   Returns a single number: 1 when every trial spikes at the same moments.

% STRETCH: the background page describes the measure of Schreiber and
%   colleagues (2003). Smooth each spike train with a Gaussian of standard
%   deviation width, then average the cosine of the angle between every pair
%   of trials. Decide what to do with a trial that has no spikes, and say so
%   in your report.
R = NaN;   % placeholder: replace this line
end
