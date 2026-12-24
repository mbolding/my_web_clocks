function [pc, td] = ddm_formulas(v, a, s)
% DDM_FORMULAS  The A7 formulas for a start at a/2: pc, the probability of
%   reaching the bound the drift points to, and td, the mean decision time.
if nargin < 3, s = 0.1; end
z = abs(v) * a / s^2;
if z < 1e-9
    pc = 0.5;
    td = a^2 / (4 * s^2);
else
    pc = 1 / (1 + exp(-z));
    td = a / (2 * abs(v)) * tanh(z / 2);
end
end
