% A8 starter: a Bayesian observer for vision and hearing
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   When a light and a sound come from slightly different places, where do
%   you hear and see the event? The Bayesian (maximum-likelihood) observer on
%   the background page averages the two senses, each weighted by its
%   reliability, 1 / sigma^2. You measure how noisy your own vision and
%   hearing are alone, predict from those two numbers, with nothing left to
%   fit, how you should combine them, and compare the prediction with what
%   you did when both were present.
%
% What it gives you
%   - load_trials.m: reads the CSV that the A8 task page saves (one row per
%     trial: block, condition, blur, visual_deg, audio_deg, response_deg,
%     rt_ms) and drops the practice block.
%   - The Bayesian observer from the page: bayes_weights.m (the visual
%     weight w_V and the combined sigma_VA from sigma_V and sigma_A),
%     bayes_predict.m (the predicted mean response on each trial) and
%     simulate_observer.m (one simulated response per trial, for checking
%     your analysis on data whose answer you know).
%   - The prediction from GIVEN single-sense noise levels, SIGMA_V_GIVEN and
%     SIGMA_A_GIVEN (the page's worked example, 1 and 4 degrees), until your
%     own estimates replace them.
%   - Plots (plot_raw.m, plot_spreads.m, plot_conflict.m, plot_weights.m):
%     your raw responses in each condition, the spread of responses
%     (vision, hearing, both, predicted) and the conflict plot (mean response
%     from the sound against the conflict, with the predicted slope), one
%     panel per blur level, plus measured against predicted weights when the
%     data have more than one blur level (the stretch).
%   - bootstrap_cis.m: a 95% interval for every number, the prediction
%     included, once your two functions work.
%
% What is left for you (the minimum)
%   1. estimate_sigma.m: sigma_V and sigma_A from your vision-alone and
%      hearing-alone trials. Until you write it, it returns NaN and the
%      prediction uses the given placeholder values.
%   2. measure_combined.m: from the trials with both, the mean response
%      (measured from the sound) at each conflict, the combined sigma_VA and
%      the conflict slope, your empirical visual weight. Until you write it,
%      it returns NaN.
%   Then compare the measured combined sigma and slope with the prediction.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: open this file and run it section by section
%   (sections start with "%%"), or type a8_starter at the prompt. Keep the
%   helper files (load_trials.m, bayes_weights.m, bayes_predict.m,
%   simulate_observer.m, estimate_sigma.m, measure_combined.m,
%   bootstrap_cis.m, plot_raw.m, plot_spreads.m, plot_conflict.m,
%   plot_weights.m, errbar_ci.m, blur_colors.m) in the same folder. No
%   toolboxes are needed. As given it runs in a few seconds,
%   and longer once your functions work and the bootstrap runs.
%
% Data it expects (in the folder you run it from)
%   - a8_localization.csv: your own trials, saved by the A8 task page
%     (tasks/a8.html on the course site). Rename DATA_FILE if you saved
%     several runs under other names.
%   - a8_sample_localization.csv: 548 trials (8 practice, 540 main) from a
%     simulated observer that combines optimally, used when your own file is
%     not there, so the script runs before you collect data. It is the task's
%     full design with the stretch: three blur levels (0.3, 3 and 6 degrees),
%     60 vision-alone trials at each, 60 hearing-alone trials, and 20 trials
%     with both at each of five conflicts (-4 to 4 degrees) and each blur.
%     The observer's true values are sigma_V = 1, 2.5 and 5 degrees, sigma_A
%     = 4 degrees, and click noise 0.5 degrees, so you can check that your
%     code finds them: with the click noise added, the single-sense spreads
%     should come out near 1.1, 2.5, 5.0 and 4.0 degrees. Report results
%     from your own data.
%   Positions are in degrees from the center of the screen, positive to the
%   right. A missing value (no light on a hearing-alone trial, no sound on a
%   vision-alone trial, no blur when there is no light) is NaN.

%% Settings
DATA_FILE = 'a8_localization.csv';          % your own run, from the task page
SAMPLE_FILE = 'a8_sample_localization.csv';  % the simulated observer, used if DATA_FILE is missing
KEEP_PRACTICE = false;                       % the practice block (block 0) is dropped unless true

SIGMA_V_GIVEN = 1.0;    % deg, placeholder visual noise (the page's sharp dot)
SIGMA_A_GIVEN = 4.0;    % deg, placeholder auditory noise (the page's worked example)
N_BOOT = 1000;          % bootstrap resamples, for bootstrap_cis
SEED = 1;               % for simulate_observer and the bootstrap
rng(SEED);

%% Load the trials (given: load_trials.m)
data_path = DATA_FILE;
if exist(data_path, 'file') ~= 2
    data_path = SAMPLE_FILE;
    fprintf('%s not found, so using the simulated observer in %s.\n', DATA_FILE, SAMPLE_FILE);
end
if exist(data_path, 'file') ~= 2
    error('Neither %s nor %s is here. Put one in the folder you run from.', DATA_FILE, SAMPLE_FILE);
end
T = load_trials(data_path, KEEP_PRACTICE);

is_v = strcmp(T.condition, 'V');
is_a = strcmp(T.condition, 'A');
is_va = strcmp(T.condition, 'VA');
blurs = unique(T.blur(is_va | is_v));
blurs = blurs(isfinite(blurs));
fprintf('Loaded %d trials from %s: %d light alone, %d sound alone, %d both.\n', ...
    numel(T.block), data_path, sum(is_v), sum(is_a), sum(is_va));
for i = 1:numel(blurs)
    k = is_va & T.blur == blurs(i);
    conf = round((T.visual_deg(k) - T.audio_deg(k)) * 10) / 10;
    lv = unique(conf);
    parts = cell(1, numel(lv));
    for j = 1:numel(lv)
        parts{j} = sprintf('%g (%d)', lv(j), sum(conf == lv(j)));
    end
    fprintf('  blur %g deg: %d light alone; both at conflicts %s\n', blurs(i), ...
        sum(is_v & T.blur == blurs(i)), strjoin(parts, ', '));
end

%% The Bayesian observer (given: bayes_weights.m, bayes_predict.m, simulate_observer.m)
[w_given, s_given] = bayes_weights(SIGMA_V_GIVEN, SIGMA_A_GIVEN);
fprintf('Given sigma_V = %g deg and sigma_A = %g deg: w_V = %.2f, predicted sigma_VA = %.2f deg.\n', ...
    SIGMA_V_GIVEN, SIGMA_A_GIVEN, w_given, s_given);

% A check of the model on your own trial list: run the observer once through
% every trial with both, and compare the spread of its responses around the
% predicted means with the formula.
sim = simulate_observer(T.visual_deg(is_va), T.audio_deg(is_va), SIGMA_V_GIVEN, SIGMA_A_GIVEN);
resid = sim - bayes_predict(T.visual_deg(is_va), T.audio_deg(is_va), SIGMA_V_GIVEN, SIGMA_A_GIVEN);
fprintf('Simulated observer on your %d trials with both: spread %.2f deg (formula %.2f deg).\n', ...
    sum(is_va), std(resid), s_given);

%% Plot your raw data (given: plot_raw.m)
figure('Position', [100 100 1300 420]);
plot_raw(T, blurs, SIGMA_V_GIVEN, SIGMA_A_GIVEN);

%% Your analysis: the noise in each sense and in both (TODO, the minimum)
% TODO: open estimate_sigma.m and measure_combined.m and write them. The
% next section calls them for every blur level.

%% Run the analysis for each blur level (given loop)
% The hearing-alone trials are shared by every blur level.
[sig_a, slope_a] = estimate_sigma(T.audio_deg(is_a), T.response_deg(is_a));
R = struct('blur', {}, 'sigma_v', {}, 'sigma_a', {}, 'sigma_va', {}, 'sigma_va_pred', {}, ...
    'w_pred', {}, 'slope', {}, 'levels', {}, 'means', {}, 'ci', {}, 'given', {});
for i = 1:numel(blurs)
    kv = is_v & T.blur == blurs(i);
    kb = is_va & T.blur == blurs(i);
    [sig_v, slope_v] = estimate_sigma(T.visual_deg(kv), T.response_deg(kv));
    % The prediction uses your estimates once estimate_sigma works, the given values until then.
    use_v = SIGMA_V_GIVEN;
    if isfinite(sig_v)
        use_v = sig_v;
    end
    use_a = SIGMA_A_GIVEN;
    if isfinite(sig_a)
        use_a = sig_a;
    end
    [w_pred, sva_pred] = bayes_weights(use_v, use_a);
    conflict = T.visual_deg(kb) - T.audio_deg(kb);
    from_sound = T.response_deg(kb) - T.audio_deg(kb);
    [levels, means, sig_va, slope] = measure_combined(conflict, from_sound);
    ci = bootstrap_cis(T.visual_deg(kv), T.response_deg(kv), T.audio_deg(is_a), T.response_deg(is_a), ...
        conflict, from_sound, N_BOOT);
    R(i).blur = blurs(i);
    R(i).sigma_v = sig_v;
    R(i).sigma_a = sig_a;
    R(i).sigma_va = sig_va;
    R(i).sigma_va_pred = sva_pred;
    R(i).w_pred = w_pred;
    R(i).slope = slope;
    R(i).levels = levels;
    R(i).means = means;
    R(i).ci = ci;
    R(i).given = ~(isfinite(sig_v) && isfinite(sig_a));
    note = '';
    if R(i).given
        note = ' (from the given sigmas)';
    end
    fprintf('Blur %g deg: sigma_V %.2f, sigma_A %.2f, both %.2f deg measured, %.2f predicted; slope %.2f measured, w_V %.2f predicted%s.\n', ...
        blurs(i), sig_v, sig_a, sig_va, sva_pred, slope, w_pred, note);
    show = {'sigma_V', 'sigma_v'; 'sigma_A', 'sigma_a'; 'both, measured', 'sigma_va'; ...
        'both, predicted', 'sigma_va_pred'; 'slope', 'slope'; 'w_V', 'w_pred'};
    for j = 1:size(show, 1)
        q = ci.(show{j, 2});
        if all(isfinite(q))
            fprintf('  95%% interval for %s: %.2f to %.2f\n', show{j, 1}, q(1), q(2));
        end
    end
end

%% Plots for the minimum and the stretch (given: plot_spreads.m, plot_conflict.m, plot_weights.m)
n = numel(R);
ncol = n + 1 + (n > 1);
figure('Position', [100 100 min(1800, 330 * ncol) 420]);
subplot(1, ncol, 1);
plot_spreads(R);
for i = 1:n
    subplot(1, ncol, 1 + i);
    plot_conflict(R(i));
end
if n > 1
    subplot(1, ncol, ncol);
    plot_weights(R);
end
drawnow;

%% What is left
todo = {};
if ~isfinite(sig_a) || any(~isfinite([R.sigma_v]))
    todo{end + 1} = 'write estimate_sigma.m (the prediction still uses the given sigmas)';
end
if any(~isfinite([R.sigma_va])) || any(~isfinite([R.slope]))
    todo{end + 1} = 'finish measure_combined.m (its combined sigma or slope is still NaN at one blur or more)';
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf(['Both parts written. Check them on the sample file first (it is read when %s ', ...
        'is not in the folder). Your code should find the simulated observer''s single-sense sigmas, ', ...
        'and since that observer combines optimally, the measured combined sigma and slope should ', ...
        'agree with the prediction within their intervals at every blur. The combined sigmas should be 1.08, ', ...
        '2.01 and 3.25 deg; if yours are not, look for a bug in measure_combined. Then compare your own data with the prediction.\n'], DATA_FILE);
end
