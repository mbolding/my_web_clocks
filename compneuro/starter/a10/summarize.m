function [m, s, se, n] = summarize(peaks)
% SUMMARIZE  Mean, SD and the standard error of the SD for one size.
%   [m, s, se, n] = summarize(peaks)
%
%   TODO: the mean and the sample standard deviation of the peaks, and the
%   standard error of that standard deviation: "Your part" under "Building
%   it" on the A10 page gives an approximation for n independent peaks, or
%   bootstrap it. Return NaNs when there are fewer than three peaks.
n = numel(peaks);
m = NaN;
s = NaN;
se = NaN;
end
