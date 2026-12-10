function F = stack_lags(Y, n_lags, P)
% STACK_LAGS  A 1 and the counts of each state bin and the n_lags - 1 bins
%   before it. Y is (reaches, NB + HIST, neurons); F is
%   (reaches, NB, 1 + neurons * n_lags).
if n_lags - 1 > P.HIST
    error('n_lags - 1 must be at most HIST');
end
F = ones(size(Y, 1), P.NB, 1);
for lag = 0:n_lags - 1
    F = cat(3, F, counts_at_lag(Y, lag, P));
end
end
