function p = ddm_pc(v, a, s)
% DDM_PC  Probability of reaching the correct bound from a/2:
%   1 ./ (1 + exp(-v a / s^2)).
if nargin < 3
    s = 0.1;
end
p = 1 ./ (1 + exp(-v .* a ./ s .^ 2));
end
