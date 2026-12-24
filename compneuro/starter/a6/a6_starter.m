%% A6 starter: decoding a direction of motion from a noisy population
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A6 asks how many noisy neurons it takes to read out a
% stimulus reliably. This file gives you a population of direction-tuned
% model neurons with Poisson spike counts and a simple decoder, the
% population vector, so you can ask how the decoding error falls as the
% population grows, and what stops it falling.
%
% What it gives you (each function is its own .m file in this folder):
%   - a6_params: the parameters in the table on the A6 background page
%     (r0 = 2 spikes/s, rmax = 30 spikes/s, kappa = 2, T = 0.2 s,
%     N = 1, 2, 4, ... 1,024, 500 trials per size) and the input noise to
%     try, 2 degrees;
%   - preferred_directions: N preferred directions evenly spaced around
%     the circle;
%   - tuning_curves: the von Mises rates f_i(theta) of every neuron;
%   - draw_counts: one trial of Poisson spike counts, with mean
%     f_i(theta) T, for whatever direction you tell it the neurons encode
%     (it uses poisson_draw, so no toolbox is needed);
%   - population_vector: the decoder, atan2(sum n_i sin theta_i,
%     sum n_i cos theta_i). It returns NaN when there is no answer (no
%     spikes at all, or arrows that cancel exactly);
%   - wrap_angle: an angle or error wrapped onto -pi to pi;
%   - fisher_information: T sum f_i'^2 / f_i for independent Poisson
%     neurons, for the Cramer-Rao bound 1 / sqrt(I_F);
%   - two plotting helpers: plot_trial (one trial's counts against
%     preferred direction, with the true direction and any estimates) and
%     plot_error_curve (one RMS error curve against N on log-log axes);
%   - one trial of 64 neurons, decoded and plotted, and a check that the
%     mean counts match f_i(theta) T.
%
% What is left for you (the minimum):
%   1. decode_trials.m: run many trials at one population size, each with
%      a fresh random true direction, decode each from that one trial,
%      deal with the trials the population vector cannot answer, and
%      return the wrapped errors. Give it input noise: on each trial, one
%      shift delta, drawn from a normal distribution with standard
%      deviation sigma_delta, moves the direction that EVERY neuron
%      encodes. The error is still measured from the true direction, and
%      the decoder never sees delta. It is a stub for now.
%   2. The sweep: RMS error for every N in N_LIST, first with independent
%      noise only (sigma_delta = 0) and then with SIGMA_DELTA_DEG.
%   3. The plot: both curves against N, with the Cramer-Rao bound and the
%      error to expect with input noise, sqrt(sigma_delta^2 + 1 / I_F),
%      and where and why that curve stops getting better.
%   The places to write code are marked TODO.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once.
%
% Data: none. Everything is simulated. No toolboxes needed.
% A Python version, a6_starter.py, does the same thing with the same names.
% Angles are in radians inside the code and in degrees on the plots; rates
% are in spikes/s and times in seconds. The random numbers come from rand
% and randn, seeded once with rng below; in Python, draw_counts and
% decode_trials take the generator as an argument instead.

%% Parameters (the table on the background page; see a6_params.m)
P = a6_params();
N_LIST = P.N_LIST;
N_TRIALS = P.N_TRIALS;
SIGMA_DELTA_DEG = P.SIGMA_DELTA_DEG;
DEG = P.DEG;
rng(P.SEED);

%% One trial, decoded with the population vector
n_show = 64;
prefs = preferred_directions(n_show);
theta_true = 90 / DEG;
counts = draw_counts(theta_true, prefs, P);
est_pv = population_vector(counts, prefs);
fprintf('One trial of %d neurons: %d spikes, true direction %.1f deg, population vector %.1f deg (error %+.1f deg)\n', ...
    n_show, sum(counts), theta_true * DEG, est_pv * DEG, wrap_angle(est_pv - theta_true) * DEG);
fprintf('Cramer-Rao bound with %d neurons: %.1f deg\n', n_show, DEG / sqrt(fisher_information(theta_true, prefs, P)));

figure;
plot_trial(counts, prefs, theta_true, est_pv, {'population vector'}, P);
title(sprintf('One trial, %d neurons', n_show));

%% Check: the mean counts match f_i(theta) T
% Many trials at one direction; each neuron's average count should sit on
% its mean, and its variance should equal its mean (Poisson).
many = zeros(2000, n_show);
for k = 1:2000
    many(k, :) = draw_counts(theta_true, prefs, P);
end
expected = tuning_curves(theta_true, prefs, P) * P.T_COUNT;
fprintf('Check: largest gap between mean count and f(theta) T is %.3f spikes (counts up to %.1f); variance / mean = %.2f on average\n', ...
    max(abs(mean(many, 1) - expected)), max(expected), mean(var(many, 0, 1) ./ expected));

%% TODO 1: decode many trials at one population size
% Write decode_trials.m (it is a stub that returns NaN). Try it on one
% size first, for example:
%   err = decode_trials(64, N_TRIALS, 0, P);
%   fprintf('RMS error with 64 neurons: %.2f deg\n', DEG * sqrt(mean(err .^ 2)));

%% TODO 2: the error against the number of neurons
rms_indep = NaN(size(N_LIST));   % RMS error (degrees), independent noise only
rms_input = NaN(size(N_LIST));   % RMS error (degrees), with input noise
% TODO: for each N in N_LIST, call decode_trials with N_TRIALS trials, once
% with sigma_delta = 0 and once with SIGMA_DELTA_DEG / DEG, and store the
% root-mean-square of the errors, in degrees, in rms_indep and rms_input.
% This takes a few seconds in MATLAB, longer in Octave.

%% TODO 3: the plot
figure;
h_indep = plot_error_curve(N_LIST, rms_indep, 'o-');
h_input = plot_error_curve(N_LIST, rms_input, 's-');
% TODO: add the Cramer-Rao bound, 1 / sqrt(I_F) in degrees, for every N
% (fisher_information), and the error you expect with input noise,
% sqrt(sigma_delta^2 + 1 / I_F), which flattens toward the floor,
% sigma_delta. I_F is per radian squared, so keep sigma_delta in radians
% until the end and convert the result to degrees. For N of 8 or more I_F barely depends on
% the direction; below that it does, and at 0 deg it is 0 (or about 1e-33,
% from rounding) for N = 1 and 2, which makes the bound infinite or absurdly large. Decide what to use there. Then mark where
% the curve with input noise stops getting better, and say in your report
% why no number of neurons gets below it. Add a legend for the curves you
% drew, using the handles, for example legend([h_indep h_input],
% {'independent noise', 'input noise, 2 deg'}), so the dotted chance line
% does not take a name.
title('Decoding error against population size');
hold off

if all(isnan(rms_indep))
    fprintf('Still to do: decode_trials with input noise (TODO 1), the sweep over N with and without input noise (TODO 2), and the plot with the bound and the floor (TODO 3).\n');
else
    for k = 1:numel(N_LIST)
        fprintf('N = %4d: RMS error %.2f deg independent, %.2f deg with input noise\n', N_LIST(k), rms_indep(k), rms_input(k));
    end
end
