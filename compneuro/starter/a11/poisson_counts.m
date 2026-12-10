function k = poisson_counts(mu)
% POISSON_COUNTS  Poisson random counts with means mu (any shape), by
%   inversion of the cumulative distribution, so no toolbox is needed. It
%   uses rand, so seed with rng first if you want a run to repeat. Fine for
%   the small means of 50 ms bins (a few spikes at most).
u = rand(size(mu));
k = zeros(size(mu));
p = exp(-mu);          % P(K = 0)
F = p;                 % P(K <= k)
left = u > F;
n = 0;
while any(left(:)) && n < 1000
    n = n + 1;
    p = p .* mu / n;
    F = F + p;
    k(left) = n;
    left = left & (u > F);
end
end
