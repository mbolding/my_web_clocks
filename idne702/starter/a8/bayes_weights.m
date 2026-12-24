function [w_v, sigma_va] = bayes_weights(sigma_v, sigma_a)
% BAYES_WEIGHTS  The visual weight and the combined sigma of the Bayesian observer.
%   w_v = sigma_a^2 / (sigma_v^2 + sigma_a^2)
%   sigma_va = sqrt(sigma_v^2 sigma_a^2 / (sigma_v^2 + sigma_a^2))
vv = sigma_v .^ 2;
aa = sigma_a .^ 2;
w_v = aa ./ (vv + aa);
sigma_va = sqrt(vv .* aa ./ (vv + aa));
end
