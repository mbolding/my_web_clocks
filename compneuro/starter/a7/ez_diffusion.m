function [v, a, ter] = ez_diffusion(pc, vrt, mrt, n, s)
% EZ_DIFFUSION  v, a and ter from one condition by EZ-diffusion
%   (Wagenmakers and colleagues, 2007).
%   [v, a, ter] = ez_diffusion(pc, vrt, mrt, n, s)
%   pc: proportion correct; vrt and mrt: variance and mean of the correct
%   reaction times in seconds; n: the number of trials behind pc; s: the
%   noise, 0.1 by default.
%
%   TODO: write the three EZ formulas under "Fit it: a quick estimate" on
%   the background page (ddm_tdec gives the mean decision time they need).
%   Watch the edges: at pc = 1 the log odds are infinite, so nudge pc just
%   below 1 by an amount that depends on n and say in your report that you
%   did; and the formulas assume pc > 0.5. Until you write it, it returns
%   NaN.
if nargin < 5
    s = 0.1;
end
v = NaN;
a = NaN;
ter = NaN;
end
