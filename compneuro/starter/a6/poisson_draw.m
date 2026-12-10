function k = poisson_draw(lam)
% POISSON_DRAW  Poisson random counts with means lam (any shape), by
%   inverting the cumulative distribution with one uniform per count.
%   Uses rand, so seed it with rand('seed', ...) or rng first. Written out
%   so that no toolbox is needed (poissrnd is in the Statistics Toolbox).
%   Fine for the small means here (a few spikes); slow for means in the
%   hundreds.
u = rand(size(lam));
k = zeros(size(lam));
p = exp(-lam);
cdf = p;
todo = u > cdf;
n = 0;
while any(todo(:)) && n < 1000
    n = n + 1;
    p(todo) = p(todo) .* lam(todo) / n;
    cdf(todo) = cdf(todo) + p(todo);
    k(todo) = n;
    todo = todo & (u > cdf);
end
end
