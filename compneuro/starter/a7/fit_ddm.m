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
%     1. For each level, bin edges at the 10th, 30th, 50th, 70th and 90th
%        percentiles of the correct RTs (rt_quantiles), giving six bins with
%        -Inf and Inf at the ends, and the same for the errors if there are
%        at least a dozen; otherwise one bin for all errors. Observed
%        proportions are bin_counts(...) / n, so the correct bins sum to pc.
%     2. A score chi2(theta): rng(seed), then simulate about 10,000 trials
%        per level with simulate_ddm(v_k, a, ter, 10000, s, dt), the same
%        seed on every call so the score is not noisy; the model's
%        proportion in each bin is its count / number simulated; add
%        n * sum((p_obs - p_model).^2 ./ p_model) over bins and levels, with
%        a small floor (say 1e-4) under p_model. An anonymous function or a
%        function file of your own can hold it.
%     3. Minimize with fminsearch (Nelder-Mead). Search over log v_k, log a
%        and ter, or return a large score when a parameter leaves a
%        sensible range (a > 0, 0 < ter below the 10th percentile of the
%        correct RTs). Start from several places, including start, and keep
%        the best.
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
