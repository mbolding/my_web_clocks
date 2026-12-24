function [levels, means, sigma_va, slope] = measure_combined(conflict, from_sound)
% MEASURE_COMBINED  Mean responses, combined sigma and conflict slope for the trials with both.
%   [levels, means, sigma_va, slope] = measure_combined(conflict, from_sound)
%   conflict: light minus sound position on each trial (deg).
%   from_sound: the response minus the sound position on each trial (deg).
%   The positions are saved to 0.01 deg, so the levels are the conflicts
%   rounded to 0.1 deg; group the trials with the same rounding.
%
% TODO: for each conflict level, the mean of from_sound (means, one per
% level); sigma_va, the standard deviation of from_sound after subtracting
% each level's own mean (pool the squared deviations over the levels and
% divide by the number of trials minus the number of levels); and slope, the
% least-squares slope of the means against the levels, your empirical visual
% weight. If your clicks compress space (a slope g below 1 for response
% against position on the no-conflict trials), this slope is
% g w_V + (1 - g) / 2, so correct it before comparing (see "What to watch
% for" on the background page). This function sees only the conflict and
% the response from the sound, so it cannot find g: return the slope as
% measured and make the correction outside it. Compression biases
% sigma_va from this function too: if g is well below 1, compare the
% prediction with estimate_sigma run on the no-conflict trials instead
% (fewer trials, so a wider interval).
levels = unique(round(conflict * 10) / 10);
means = NaN(size(levels));
sigma_va = NaN;
slope = NaN;
end
