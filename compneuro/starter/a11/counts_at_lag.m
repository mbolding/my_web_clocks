function Yk = counts_at_lag(Y, lag_bins, P)
% COUNTS_AT_LAG  The counts paired with each state bin, taken lag_bins bins
%   earlier: Y is (reaches, NB + HIST, neurons) and Yk is (reaches, NB, neurons).
if lag_bins < 0 || lag_bins > P.HIST
    error('lag_bins must be from 0 to HIST');
end
Yk = Y(:, P.HIST - lag_bins + (1:P.NB), :);
end
