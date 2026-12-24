function t = ddm_tdec(v, a, s)
% DDM_TDEC  Mean decision time from a/2: (a / 2v) tanh(v a / 2 s^2),
%   which is a^2 / 4 s^2 at v = 0.
if nargin < 3
    s = 0.1;
end
t = zeros(size(v));
small = abs(v) < 1e-9;
t(small) = a .^ 2 ./ (4 * s .^ 2);
vv = v(~small);
t(~small) = a ./ (2 * vv) .* tanh(vv .* a ./ (2 * s .^ 2));
end
