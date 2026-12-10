function [m, s, se, n] = summarize(peaks)
% SUMMARIZE  Mean, SD and the standard error of the SD for one size.
%   [m, s, se, n] = summarize(peaks)
%
%   TODO: the mean and the standard deviation (std, which divides by n - 1)
%   of the peaks, and the standard error of that standard deviation, about
%   s / sqrt(2 (n - 1)) for n independent peaks (or bootstrap it). Return
%   NaNs when there are fewer than three peaks.
n = numel(peaks);
m = NaN;
s = NaN;
se = NaN;
end
