function x = binom_draw(n, p)
% BINOM_DRAW  Binomial random numbers without the Statistics Toolbox.
%   x = binom_draw(n, p): one draw from Binomial(n(i), p(i)) for each
%   element; n and p are arrays of the same size (p can also be a number).
%   Small draws are exact (inverting the cumulative distribution). Draws
%   whose variance n p (1 - p) is above 9 use the normal approximation,
%   rounded and kept between 0 and n, as the page's demo does; in a time
%   step of 0.01 ms that only happens for large patches, where it changes
%   nothing you can see.
if isscalar(p), p = p * ones(size(n)); end
p = min(max(p, 0), 1);
flip = p > 0.5;              % draw the failures instead
anyflip = any(flip(:));
if anyflip, p(flip) = 1 - p(flip); end
v = n .* p .* (1 - p);
big = v > 9;
% Exact draws: step up the cumulative distribution until it passes u.
u = rand(size(n));
pr = (1 - p) .^ n;
F = pr;
x = zeros(size(n));
s = p ./ (1 - p);
go = (u > F) & ~big;
while any(go(:))
    x = x + go;
    pr = pr .* (n - x + 1) ./ max(x, 1) .* s;
    F = F + go .* pr;
    go = go & (u > F) & (x < n);
end
% Large draws: the normal approximation.
if any(big(:))
    nb = n(big); pb = p(big); vb = v(big);
    xb = round(nb(:) .* pb(:) + sqrt(vb(:)) .* randn(nnz(big), 1));
    x(big) = min(max(xb, 0), nb(:));
end
if anyflip, x(flip) = n(flip) - x(flip); end
end
