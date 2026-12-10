function c = bin_counts(x, edges)
% BIN_COUNTS  How many of x fall in each bin [edges(k), edges(k+1)), the
%   last bin closed on the right. edges may start at -Inf and end at Inf.
x = x(:);
x = x(~isnan(x));
nb = numel(edges) - 1;
c = zeros(1, nb);
for k = 1:nb
    if k < nb
        c(k) = sum(x >= edges(k) & x < edges(k + 1));
    else
        c(k) = sum(x >= edges(k) & x <= edges(k + 1));
    end
end
end
