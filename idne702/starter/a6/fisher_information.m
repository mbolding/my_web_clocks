function I = fisher_information(theta, prefs, P)
% FISHER_INFORMATION  Fisher information (per radian squared) of
%   independent Poisson neurons: I_F(theta) = T sum_i f_i'(theta)^2 / f_i(theta),
%   so the Cramer-Rao bound on the RMS error is 1 / sqrt(I_F) radians.
%   With evenly spaced preferred directions and N of 8 or more it hardly
%   depends on theta.
%   theta is one direction (radians): call it once for each direction.
if nargin < 3, P = a6_params(); end
if numel(theta) ~= 1
    error('fisher_information takes one direction at a time.');
end
d = theta - prefs(:)';
g = exp(P.KAPPA * (cos(d) - 1));
f = P.R0 + P.RMAX * g;
df = -P.RMAX * P.KAPPA * sin(d) .* g;
I = P.T_COUNT * sum(df .^ 2 ./ f);
end
