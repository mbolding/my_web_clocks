function [times, values] = cycle_peaks(t, a, starts, ends)
% CYCLE_PEAKS  The peak acceleration in each cycle.
%   [times, values] = cycle_peaks(t, a, starts, ends)
%
%   TODO: for each cycle (a(starts(j):ends(j)-1)) find its peak. Each cycle
%   has two, a positive one at one end of the movement and a negative one at
%   the other. Keep both, as the brief asks. If the two ends have nearly the
%   same mean, pool them as magnitudes; if not, return one end, then the
%   other, in two runs of a10_starter.m, and report both. Taking the larger
%   of the two in each cycle biases the mean up and the spread down. A peak caught between samples reads low: fit a parabola
%   through the sample at the peak and its two neighbors to refine it.
%   Return the peaks' times (s) and values (m/s^2) as column vectors; return
%   the values as magnitudes (positive) if you pool the two ends.
times = zeros(0, 1);
values = zeros(0, 1);
end
