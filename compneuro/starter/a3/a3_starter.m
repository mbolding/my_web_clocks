%% A3 starter: a probabilistic synapse with short-term depression
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A3 asks how many unreliable synapses it takes to make
% transmission reliable. For this assignment, reliable means a failure (no
% vesicle released at any synapse) on no more than 1 percent of presynaptic
% spikes, judged at 5 Hz and at 50 Hz. This file gives you the model
% synapse and the spike trains to ask that with.
%
% What it gives you (each function is its own .m file in this folder):
%   - a3_params: the parameters in the table on the A3 background page
%     (p = 0.5, tau_rec = 500 ms, 5 and 50 Hz, the 1 percent tolerance);
%   - regular_train and poisson_train: presynaptic spike times in seconds;
%   - synapse: ONE release site with at most one docked vesicle, run event
%     by event as the page's "Building it" section describes (an empty site
%     refills with probability 1 - exp(-interval / tau_rec), a full site
%     releases with probability p). It returns, for each spike, whether the
%     site released and whether it held a vesicle when the spike arrived.
%     tau_rec = 0 turns depression off;
%   - three plotting helpers: plot_train_response (one synapse on one
%     train), plot_release_average (release per spike, simulated and
%     expected) and plot_failures (failure fraction against the number of
%     synapses on a log axis, with the 1 percent line);
%   - a check that, without depression, the synapse releases on about a
%     fraction p of spikes.
%
% What is left for you (the minimum):
%   1. One synapse's response to a regular 5 Hz train: plot it, average the
%      release over a few hundred trials, write expected_release.m (p x
%      from the Tsodyks-Markram equations on the page) and lay it on top,
%      once with depression and once without.
%   2. Many synapses on the same train: write release_counts.m (K, the
%      number of synapses that released on each spike) and
%      failure_fraction.m (the fraction of spikes with K = 0 after the pool
%      settles, and its standard error). Both are stubs for now.
%   3. Failures against the number of synapses at 5 Hz and at 50 Hz, with
%      depression, with the curve (1 - p)^N for no depression on the same
%      plot, and the number of synapses needed for 1 percent failures.
%   The places to write code are marked TODO.
% Recommended checks, not required (marked "Check" in TODO 3): the points
% without depression, the formula (1 - p x*)^N over each set, and a Poisson
% train in place of the regular one. The comparison without depression is
% also where the stretch starts.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once.
%
% Data: none. Everything is simulated. No toolboxes needed.
% A Python version, a3_starter.py, does the same thing with the same names.
% Times are in seconds and rates in Hz throughout. The random numbers come
% from rand, seeded once with rng below; in Python, synapse, poisson_train
% and release_counts take the generator as an argument instead.

%% Parameters (the table on the background page; see a3_params.m)
P = a3_params();
P_RELEASE = P.P_RELEASE;
TAU_REC = P.TAU_REC;
TAU_REC_NONE = P.TAU_REC_NONE;
RATE_SLOW = P.RATE_SLOW;
RATE_FAST = P.RATE_FAST;
EPS = P.EPS;
N_LIST = P.N_LIST;
T_SETTLE = P.T_SETTLE;
N_COUNT = P.N_COUNT;
N_TRIALS_AVG = P.N_TRIALS_AVG;
rng(P.SEED);

%% Check the model: without depression a spike releases with probability p
t_check = regular_train(RATE_SLOW, 200);
[rel_check, full_check] = synapse(t_check, P_RELEASE, TAU_REC_NONE);
fprintf('Check, no depression: %d spikes, the site was full on %.3f of them and released on %.3f (p = %.2f)\n', ...
        numel(t_check), mean(full_check), mean(rel_check), P_RELEASE);

%% TODO 1: one synapse's response to a regular 5 Hz train
T_ONE = 10;                          % s
t_one = regular_train(RATE_SLOW, T_ONE);

% TODO 1a: run synapse on t_one once (with depression, TAU_REC) and keep
% what it returns in released_one and full_one.
released_one = false(1, 0);   % placeholder: replace with your run
full_one = false(1, 0);       % placeholder: replace with your run

% TODO 1b: run N_TRIALS_AVG trials of synapse on the same train t_one
% (each call draws new random numbers) and average released over the
% trials to get the release probability at each spike.
observed_dep = NaN(1, numel(t_one));    % placeholder
% TODO 1c: do 1b again with TAU_REC_NONE (no depression).
observed_nodep = NaN(1, numel(t_one));  % placeholder
% TODO 1d: write expected_release.m, which the plots below call.

figure;
subplot(3, 1, 1);
plot_train_response(t_one(1:numel(released_one)), released_one, full_one, [0 T_ONE], ...
                    sprintf('One synapse, regular %g Hz train', RATE_SLOW));
subplot(3, 1, 2);
plot_release_average(t_one, observed_dep, expected_release(t_one, P_RELEASE, TAU_REC), ...
                     sprintf('Average of %d trials, tau_{rec} = %g ms', N_TRIALS_AVG, 1000 * TAU_REC));
subplot(3, 1, 3);
plot_release_average(t_one, observed_nodep, expected_release(t_one, P_RELEASE, TAU_REC_NONE), ...
                     sprintf('Average of %d trials, no depression', N_TRIALS_AVG));

%% TODO 2: many synapses on the same train
% TODO: write release_counts.m and failure_fraction.m (stubs for now).

%% TODO 3: failures against the number of synapses, at 5 Hz and at 50 Hz
% TODO: for each rate in [RATE_SLOW RATE_FAST], make a regular train long
% enough to count N_COUNT spikes after T_SETTLE, and for each N in N_LIST
% measure the failure fraction with depression (TAU_REC). Store it, with its
% standard error, in f_dep and se_dep below: row 1 is RATE_SLOW, row 2 is
% RATE_FAST. (Faster: one run of N_MAX synapses gives every N at once, if
% you keep which synapses released on each spike.)
% Check (recommended, not required): do the same without depression
% (TAU_REC_NONE) into f_none and se_none, and then with a Poisson train.
% At 50 Hz a Poisson train needs more than N_MAX synapses, so its curve
% will not reach EPS unless you go past N_MAX.
f_dep = NaN(2, numel(N_LIST));     % placeholder
se_dep = NaN(2, numel(N_LIST));    % placeholder
f_none = NaN(2, numel(N_LIST));    % placeholder
se_none = NaN(2, numel(N_LIST));   % placeholder

% Check (recommended, not required): the formula. Compute p x* for a
% regular train (the equation for x*_reg on the page) and draw
% (1 - p x*)^N over each set of points with plot_failures(..., [], '-').
% For a Poisson train the points should sit above it.

% TODO: the number of synapses needed: the smallest N whose failure
% fraction with depression is at most EPS, at each rate. Read it from
% every N if you have them, since N_LIST is coarse at large N. (Check: the
% formula gives N >= ln(EPS) / ln(1 - p x*).)
n_needed = [NaN NaN];   % placeholder: [at RATE_SLOW, at RATE_FAST]

figure;
rates = [RATE_SLOW RATE_FAST];
for k = 1:2
    subplot(1, 2, k);
    cla;
    plot_failures(N_LIST, f_dep(k, :), se_dep(k, :), 'o', EPS);
    plot_failures(N_LIST, f_none(k, :), se_none(k, :), 's', EPS);
    % TODO: draw (1 - p)^N, the curve for no depression, here. The formula
    % check goes here too.
    hold off
    title(sprintf('Regular train at %g Hz (circles: depression, squares: none)', rates(k)));
end

fprintf('Synapses needed for 1 percent failures: %g at %g Hz, %g at %g Hz\n', ...
        n_needed(1), RATE_SLOW, n_needed(2), RATE_FAST);
if any(isnan(n_needed))
    fprintf('Still to do: one synapse''s response and expected_release (TODO 1), release_counts and failure_fraction (TODO 2), and the failures against N with depression, the curve for no depression and the synapses needed at 5 and 50 Hz (TODO 3).\n');
else
    fprintf('Both counts filled in. Check them against the formula on the background page.\n');
end
