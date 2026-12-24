function r = r2_score(truth, est)
% R2_SCORE  R^2 of each variable (the last dimension), over all bins:
%   1 - sum (v - v_hat)^2 / sum (v - mean v)^2. Returns a row vector.
d = size(truth, ndims(truth));
truth = reshape(truth, [], d);
est = reshape(est, [], d);
mu = mean(truth, 1);
r = 1 - sum((truth - est) .^ 2, 1) ./ sum((truth - repmat(mu, size(truth, 1), 1)) .^ 2, 1);
end
