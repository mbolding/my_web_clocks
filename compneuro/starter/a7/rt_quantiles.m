function q = rt_quantiles(x, p)
% RT_QUANTILES  Quantiles of x at the probabilities p, by linear
%   interpolation between the sorted values, the same rule as numpy's
%   default, so the Python and MATLAB starters find the same bin edges.
%   Needs no toolbox (MATLAB's own quantile is in the Statistics Toolbox
%   and uses a slightly different rule).
x = sort(x(:));
n = numel(x);
if n == 0
    q = NaN(size(p));
    return
end
h = (n - 1) * p(:)' + 1;
lo = floor(h);
hi = min(lo + 1, n);
x = x';                            % a row, so a single value works too
q = x(lo) + (h - lo) .* (x(hi) - x(lo));
q = reshape(q, size(p));
end
