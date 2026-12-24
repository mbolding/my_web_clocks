function fit = fit_ddm(conds, start, seed, s, dt)
% FIT_DDM  Fit one instruction's levels together: one drift per level, the
%   bound a and the non-decision time ter shared.
%   fit = fit_ddm(conds, start, seed, s, dt)
%   conds: struct array, one element per level in order, with fields rt_c
%     and rt_e (correct and error reaction times in s) and n (kept trials).
%   start: struct with v (one per level), a and ter, the place to start the
%     search (your EZ estimates, or the page's starting values).
%   seed, s, dt: the random seed for every simulation, the noise (0.1) and
%     the Euler step to use in the fit (1e-3 is faster; check with 1e-4).
%   fit: struct with v (one per level), a, ter and chi2.
%
%   TODO, following "Fit it: the whole distribution" on the background page:
%     1. For each level, the observed proportions in the page's quantile
%        bins, for the correct trials and for the errors (rt_quantiles and
%        bin_counts help).
%     2. A score for one set of parameters: simulate every level with
%        simulate_ddm and compare its bin proportions with yours by the
%        chi-square score on the page. Decide how to keep the score from
%        jumping between calls with the same parameters, and what to do
%        when the model puts nothing in a bin. Before you search, call the
%        score twice with the same parameters: the two must be identical.
%     3. Minimize it with a simplex search, keeping every parameter in a
%        sensible range, and do not trust a single starting point.
%   Until you write it, it returns NaN and the plots show the starting
%   values instead.
if nargin < 3 || isempty(seed), seed = 1; end
if nargin < 4 || isempty(s), s = 0.1; end
if nargin < 5 || isempty(dt), dt = 1e-3; end
fit.v = NaN(1, numel(conds));
fit.a = NaN;
fit.ter = NaN;
fit.chi2 = NaN;
end
