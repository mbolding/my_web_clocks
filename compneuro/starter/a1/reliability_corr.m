function R = reliability_corr(spike_trains, t_max, width, dt)
% RELIABILITY_CORR  One number for how reliable the spike timing is.
%
%   spike_trains  a cell array of spike-time vectors (ms), one per trial
%   t_max         length of a trial, ms
%   width         width of the Gaussian bump put at every spike, ms
%   dt            time step for the smoothed curves, ms
%
%   Returns a single number: 1 when every trial spikes at the same moments.

% TODO: compute the reliability here. The background page describes the
%   measure of Schreiber and colleagues (2003): smooth each spike train with
%   a Gaussian of standard deviation width, then average the cosine of the
%   angle between every pair of trials. Decide what to do with a trial that
%   has no spikes, and say so in your report.
%   For A1 you may instead return a simpler number from here: the standard
%   deviation (ms) of the first spike's time across the trials. Check on the
%   raster that it is the same event on every trial, and say in your README
%   which number you used.
R = NaN;   % placeholder: not computed yet
end
