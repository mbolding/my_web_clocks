function ci = bootstrap_cis(v_stim, v_resp, a_stim, a_resp, conflict, from_sound, n_boot)
% BOOTSTRAP_CIS  95% percentile intervals, each a [low high] pair (given).
%   ci = bootstrap_cis(v_stim, v_resp, a_stim, a_resp, conflict, from_sound, n_boot)
%   ci has the fields sigma_v, sigma_a, sigma_va, sigma_va_pred, w_pred and
%   slope (each 1 x 2) and means (one row of [low high] per conflict level).
%
% Each of the n_boot repeats draws a new data set from your own trials, with
% replacement and within its own group (vision alone, hearing alone, and
% each conflict level of the trials with both), then runs your two functions
% on it. The 2.5th and 97.5th percentiles of the answers are the interval.
% The prediction is recomputed too, so it gets an interval of its own: it
% inherits the noise of your single-sense estimates. The intervals are NaN
% until estimate_sigma and measure_combined work. You write a bootstrap
% yourself in A10, so read how this one works.
%
% If the script stops with an error in here, check what your own functions
% return first: sigma, sigma_va and slope must each be a single number, and
% means one value per conflict level, with the levels rounded to 0.1 deg.
group = round(conflict(:) * 10) / 10;
levels = unique(group);
n_v = numel(v_stim);
n_a = numel(a_stim);
names = {'sigma_v', 'sigma_a', 'sigma_va', 'sigma_va_pred', 'w_pred', 'slope'};
draws = NaN(n_boot, numel(names));
means = NaN(n_boot, numel(levels));
[~, ~, s_va] = measure_combined(conflict, from_sound);
written = isfinite(estimate_sigma(v_stim, v_resp)) || isfinite(s_va);
for i = 1:n_boot * written
    % One index picks a whole trial, so its position and response stay together.
    iv = randi(n_v, n_v, 1);
    ia = randi(n_a, n_a, 1);
    ib = [];
    for k = 1:numel(levels)
        members = find(group == levels(k));
        ib = [ib; members(randi(numel(members), numel(members), 1))];
    end
    s_v = estimate_sigma(v_stim(iv), v_resp(iv));
    s_a = estimate_sigma(a_stim(ia), a_resp(ia));
    [w, s_pred] = bayes_weights(s_v, s_a);
    [~, m, s_va, slope] = measure_combined(conflict(ib), from_sound(ib));
    draws(i, :) = [s_v, s_a, s_va, s_pred, w, slope];
    means(i, :) = m(:)';
end
for k = 1:numel(names)
    ci.(names{k}) = percentile_95(draws(:, k));
end
ci.means = NaN(numel(levels), 2);
for k = 1:numel(levels)
    ci.means(k, :) = percentile_95(means(:, k));
end
end

function q = percentile_95(x)
% The 2.5th and 97.5th percentiles, by interpolating in the sorted values
% (prctile needs a toolbox in MATLAB). NaN if any value is NaN.
if any(isnan(x))
    q = [NaN NaN];
else
    q = interp1(1:numel(x), sort(x(:))', 1 + [0.025 0.975] * (numel(x) - 1));
end
end
