function X = delay_line(since_cue, k_features)
% DELAY_LINE  The tapped delay line: X(t, k + 1) = 1 when exactly k steps
%   have passed since the most recent cue, and 0 otherwise (all 0 between
%   trials). One row per step, one column per feature.
n = numel(since_cue);
X = zeros(n, k_features);
on = find(since_cue >= 0);
X(sub2ind(size(X), on, since_cue(on) + 1)) = 1;
end
