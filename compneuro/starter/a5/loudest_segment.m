function [seg, t_start] = loudest_segment(x, fs, seg_s)
% LOUDEST_SEGMENT  The loudest seg_s seconds of x (searched in 10 ms steps),
% scaled to a peak of 1, and its start time in s.
x = x(:)';
n = round(seg_s * fs);
if numel(x) <= n
    seg = x;
    start = 0;
else
    step = round(0.010 * fs);
    c = [0, cumsum(x .^ 2)];
    starts = 0:step:(numel(x) - n);
    energy = c(starts + n + 1) - c(starts + 1);
    [~, i] = max(energy);
    start = starts(i);
    seg = x(start + 1:start + n);
end
peak = max(abs(seg));
if peak > 0
    seg = seg / peak;
end
t_start = start / fs;
end
