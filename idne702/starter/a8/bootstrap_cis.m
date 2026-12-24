function ci = bootstrap_cis(v_stim, v_resp, a_stim, a_resp, conflict, from_sound, n_boot)
% BOOTSTRAP_CIS  95% percentile intervals, each a [low high] pair.
%   ci = bootstrap_cis(v_stim, v_resp, a_stim, a_resp, conflict, from_sound, n_boot)
%   ci has the fields sigma_v, sigma_a, sigma_va, sigma_va_pred, w_pred and
%   slope (each 1 x 2) and means (one row of [low high] per conflict level).
%
% TODO: repeat n_boot times: resample the vision-alone trials, the
% hearing-alone trials and the trials with both at each conflict level, each
% with replacement and within its own group (randi), keeping each trial's
% position (or conflict) and response together; recompute sigma_V,
% sigma_A, the predicted w_V and sigma_VA (bayes_weights), the measured
% sigma_VA, the slope and the mean at each level. Then take the 2.5th and
% 97.5th percentiles of each (sort the values and index into them; prctile
% needs a toolbox in MATLAB). The prediction gets an interval too: it
% inherits the noise of your single-sense estimates.
nan2 = [NaN NaN];
n_levels = numel(unique(round(conflict * 10) / 10));
ci.sigma_v = nan2;
ci.sigma_a = nan2;
ci.sigma_va = nan2;
ci.sigma_va_pred = nan2;
ci.w_pred = nan2;
ci.slope = nan2;
ci.means = NaN(n_levels, 2);
end
