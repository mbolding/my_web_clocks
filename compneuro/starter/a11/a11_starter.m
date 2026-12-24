%% A11 starter: simulated motor cortex during reaches, and a linear decoder
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A11 asks how well intended movement can be read out of a
% noisy population of motor cortex neurons. You decode hand movement from
% spike counts with a Kalman filter and compare it with a simpler decoder.
% This file builds the data and the simpler decoder, so your week goes into
% the Kalman filter.
%
% What it gives you (each function is its own .m file in this folder):
%   - simulate_reaches: the recipe in "Building it" on the A11 background
%     page. 200 center-out reaches of 10 cm to 8 targets (minimum-jerk
%     paths, minjerk.m, about 0.5 s each, with 0.3 s of stillness before and
%     after), cut into 50 ms bins, and 100 cosine-tuned neurons whose rates
%     follow hand velocity 100 ms ahead of the hand. Counts are Poisson by
%     default (poisson_counts.m, no toolbox needed); NOISE = 'gaussian' gives
%     Gaussian counts with the same mean and variance. The hand state in
%     each bin is [p_x p_y v_x v_y], in cm and cm/s. The first 100 reaches
%     are for training and the rest for testing.
%   - counts_at_lag: the counts paired with each bin of the hand state,
%     taken 0, 1, 2, ... bins earlier.
%   - The simpler decoder from "The simpler decoder" on the page: linear
%     (ridge) regression from the counts of the current bin and the 4
%     before it, plus a 1, to hand velocity (stack_lags, fit_ridge), with
%     position from the summed velocity (integrate_velocity). It is fit on
%     the training reaches and scored on the test reaches.
%   - r2_score, the page's R^2 for each dimension.
%   - Plots (plot_population, plot_paths, plot_velocity): the simulated
%     population; decoded against true paths of 8 test reaches, one per
%     target (show_reaches); and decoded against true velocity over time.
%     The Kalman filter's panels stay empty until you write it.
%
% What is left for you (the minimum):
%   1. fit_kalman.m: fit the movement model (A, W) and the encoding model
%      (H, Q) from the training reaches. Until you write it, it returns [].
%   2. kalman_decode.m: run the filter over one reach. Until you write it,
%      it returns NaN, so nothing is drawn.
%   3. Compare it with the regression decoder on the test reaches (R^2 of
%      velocity, how close the paths come to the targets), and choose the
%      Kalman filter's lag on validation reaches you hold out from the
%      training reaches (the starter makes no validation set).
%   Every place you need to write code is marked TODO.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once. No toolboxes
% needed; it runs in a few seconds.
%
% Data: none. Everything is simulated, seeded with rng so runs repeat. To
% use an open reaching dataset from DANDI instead (the page names MC_Maze,
% MC_RTT and MC_Maze_Small), bin the spikes and the hand yourself and
% replace simulate_reaches with a loader that returns the same arrays: X of
% size (reaches, bins, 4) and Y of size (reaches, bins + HIST, neurons),
% where Y's first HIST bins come before the first bin of X.
% A Python version, a11_starter.py, does the same thing with the same names.

%% Parameters
SEED = 11;           % change it for a new population and new reaches

% The simulation (the "Starting values" table on the background page)
DT = 0.05;           % bin width, s
N_NEURONS = 100;     % neurons simulated
TRIALS = 200;        % reaches
N_TRAIN = 100;       % the first N_TRAIN reaches train, the rest test
N_TARGETS = 8;       % targets, evenly spaced around the circle
DIST = 10.0;         % reach length, cm
REACH = 0.5;         % mean reach duration, s (each is drawn from 0.45 to 0.55 s)
PRE = 0.3; POST = 0.3;   % stillness before and after the reach, s
NB = round((PRE + REACH + POST) / DT);   % 22 bins of hand state a reach
HIST = 4;            % extra bins of counts before the first state bin, for lags
LEAD = 0.1;          % the neurons lead the hand by this much, s
B_RANGE = [5 20];    % baseline rate b_i, spikes/s
M_RANGE = [0.2 0.6]; % velocity gain m_i, (spikes/s) per (cm/s)
NOISE = 'poisson';   % 'poisson' or 'gaussian'

% The decoders
N_USE = 100;         % neurons the decoders see (the first N_USE); fewer for the stretch goal
N_LAGS = 5;          % regression: counts from the current bin and the 4 before (0 to 200 ms)
ALPHA = 100;         % regression: ridge penalty
KF_LAG_BINS = 0;     % Kalman filter: pair the state in bin k with the counts KF_LAG_BINS bins earlier
                     %   (0 is only a starting value: choosing it is part of your task)

P = struct('DT', DT, 'N_NEURONS', N_NEURONS, 'TRIALS', TRIALS, 'N_TARGETS', N_TARGETS, ...
           'DIST', DIST, 'REACH', REACH, 'PRE', PRE, 'POST', POST, 'NB', NB, 'HIST', HIST, ...
           'LEAD', LEAD, 'B_RANGE', B_RANGE, 'M_RANGE', M_RANGE);
rng(SEED);

%% The simulated reaches and neurons
sim = simulate_reaches(P, NOISE);
X = sim.X;
Y = sim.Y(:, :, 1:N_USE);
train = 1:N_TRAIN;
test = N_TRAIN + 1:TRIALS;
fprintf('%d reaches of %d bins, %d of %d neurons, %s counts; mean count %.2f a bin, peak speed %.1f cm/s\n', ...
        TRIALS, NB, N_USE, N_NEURONS, NOISE, mean(Y(:)), max(max(max(abs(X(:, :, 3:4))))));

%% Plot the simulated population
figure;
plot_population(sim, 1, P);

%% The simpler decoder: ridge regression from lagged counts to velocity
F = stack_lags(Y, N_LAGS, P);             % (TRIALS, NB, 1 + N_USE * N_LAGS)
D = size(F, 3);
B = fit_ridge(reshape(F(train, :, :), [], D), reshape(X(train, :, 3:4), [], 2), ALPHA);
v_reg = reshape(reshape(F, [], D) * B, TRIALS, NB, 2);   % decoded velocity
p_reg = integrate_velocity(v_reg, DT);                   % decoded position
reg_est = cat(3, p_reg, v_reg);
r2_reg_train = r2_score(X(train, :, 3:4), v_reg(train, :, :));
r2_reg_test = r2_score(X(test, :, 3:4), v_reg(test, :, :));
fprintf('Regression: %d weights per velocity component; velocity R^2 train %.3f, test %.3f (x %.3f, y %.3f)\n', ...
        size(B, 1), mean(r2_reg_train), mean(r2_reg_test), r2_reg_test(1), r2_reg_test(2));

%% The Kalman filter (yours to write, in fit_kalman.m and kalman_decode.m)
Yk = counts_at_lag(Y, KF_LAG_BINS, P);
kf = fit_kalman(X(train, :, :), Yk(train, :, :));
kf_est = zeros(TRIALS, NB, 4);
for tr = 1:TRIALS
    kf_est(tr, :, :) = reshape(kalman_decode(kf, reshape(Yk(tr, :, :), NB, [])), [1 NB 4]);
end
r2_kf_test = r2_score(X(test, :, 3:4), kf_est(test, :, 3:4));
if all(isnan(r2_kf_test))
    fprintf('Kalman filter (lag %.0f ms): velocity R^2 test not computed yet\n', KF_LAG_BINS * DT * 1000);
else
    fprintf('Kalman filter (lag %.0f ms): velocity R^2 test %.3f (x %.3f, y %.3f)\n', ...
            KF_LAG_BINS * DT * 1000, mean(r2_kf_test), r2_kf_test(1), r2_kf_test(2));
end

% TODO: compare the two decoders on the test reaches: velocity R^2, the mean
%   distance between decoded and true hand, and how far from the target each
%   decoded reach ends. Choose KF_LAG_BINS (0 to 4) on validation reaches, not
%   on the test reaches: the starter has no validation set, so hold some of
%   the training reaches out as one (the last 20, say), fit on the rest for
%   each lag, keep the lag that scores best there, then refit on all the
%   training reaches with it.

%% Plots: decoded against true
shown = show_reaches(sim.target, test, N_TARGETS);
figure;
subplot(1, 2, 1);
plot_paths(X, reg_est, shown, sprintf('Regression, test R^2 = %.2f', mean(r2_reg_test)), P);
subplot(1, 2, 2);
if isempty(kf)
    plot_paths(X, kf_est, shown, 'Kalman filter (not written yet)', P);
else
    plot_paths(X, kf_est, shown, sprintf('Kalman filter, test R^2 = %.2f', mean(r2_kf_test)), P);
end

figure;
plot_velocity(X, {reg_est, kf_est}, {'regression', 'Kalman filter'}, shown, P);

%% What is left
todo = {};
if isempty(kf)
    todo{end + 1} = 'write fit_kalman (it returns [])';
end
if all(isnan(kf_est(:)))
    todo{end + 1} = 'write kalman_decode (it returns NaN)';
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf(['The filter runs. This file cannot check the last two parts: choosing the lag on ', ...
        'validation reaches, and comparing the two decoders on the test reaches.\n']);
end
