function [starts, ends] = split_cycles(t, a, tempo_bpm, skip)
% SPLIT_CYCLES  Whole movement cycles in a trace.
%   [starts, ends] = split_cycles(t, a, tempo_bpm, skip)
%   Sample indices of whole cycles, each from one upward zero crossing of a
%   to the next. The metronome clicks at each end of the movement, so one
%   cycle takes two clicks, 120 / tempo_bpm seconds. Crossings closer
%   together than 0.6 of a cycle (noise near zero) are merged into the
%   first, cycles shorter than 0.6 or longer than 1.6 cycles (a pause or a
%   missed stroke) are dropped, and so are the first skip cycles.
period = 120 / tempo_bpm;
up = find(a(1:end-1) < 0 & a(2:end) >= 0) + 1;
kept = zeros(0, 1);
for i = 1:numel(up)
    if isempty(kept) || t(up(i)) - t(kept(end)) >= 0.6 * period
        kept(end + 1, 1) = up(i);
    end
end
if numel(kept) < 2
    starts = zeros(0, 1);
    ends = zeros(0, 1);
    return;
end
starts = kept(1:end-1);
ends = kept(2:end);
dur = t(ends) - t(starts);
good = dur >= 0.6 * period & dur <= 1.6 * period;
starts = starts(good);
ends = ends(good);
starts = starts(skip+1:end);
ends = ends(skip+1:end);
end
