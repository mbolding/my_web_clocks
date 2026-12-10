function [v, a, ter] = ez_diffusion(pc, vrt, mrt, n, s)
% EZ_DIFFUSION  v, a and ter from one condition by EZ-diffusion
%   (Wagenmakers and colleagues, 2007).
%   [v, a, ter] = ez_diffusion(pc, vrt, mrt, n, s)
%   pc: proportion correct; vrt and mrt: variance and mean of the correct
%   reaction times in seconds; n: the number of trials behind pc; s: the
%   noise, 0.1 by default.
%
%   TODO: with L = log(pc / (1 - pc)),
%     v = (s^4 L (pc^2 L - pc L + pc - 0.5) / vrt)^(1/4),
%     a = s^2 L / v and ter = mrt - ddm_tdec(v, a, s),
%   the formulas under "Fit it: a quick estimate" on the background page.
%   At pc = 1, L is infinite: replace pc with 1 - 1 / (2n) and say so. The
%   formula assumes pc > 0.5. Until you write it, it returns NaN.
if nargin < 5
    s = 0.1;
end
v = NaN;
a = NaN;
ter = NaN;
end
