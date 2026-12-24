function [itd, az] = estimate_direction(total, delays, a, c)
% ESTIMATE_DIRECTION  The ITD (s) and azimuth (degrees, + is left) that the
% summed counts point to, for head radius a (m) and speed of sound c (m/s).
% Returns NaN, NaN when the counts are all zero.
% TODO: find the detector with the largest total, refine its delay with a
%   parabola through it and its two neighbors (see "Spike times on a grid" on
%   the background page; the first and last detectors have only one
%   neighbor, so use their own delay), and turn the ITD into an azimuth by inverting
%   itd_of_azimuth from a table. An estimate can land just past the largest
%   ITD in the table, where interp1 returns NaN: treat it as 90 degrees on
%   that side.
itd = NaN;   % placeholder: not estimated yet
az = NaN;
end
