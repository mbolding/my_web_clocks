function B = fit_ridge(F, V, alpha)
% FIT_RIDGE  B with V close to F * B: B = (F'F + alpha I) \ F'V, the page's
%   formula with bins as rows. F is (bins, features), V is (bins, outputs).
D = size(F, 2);
B = (F' * F + alpha * eye(D)) \ (F' * V);
end
