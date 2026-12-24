%% A12 starter: closing the loop from a decision to a simulated arm
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A12 asks whether a decision model can drive a simulated
% body to act reliably, with noise at every stage. A drift-diffusion
% decision picks one of two targets, a hand reaches for it, and the outcome
% of each reach changes the next trial. This file gives you the body and
% the pieces around it; the loop that joins them is yours.
%
% What it gives you (each function is its own .m file in this folder):
%   - a12_params: the parameters from the A12 background page, its table
%     and its text (time step 0.1 ms, s = 0.1, T0 = 0.2 s, a 1.2 kg real hand against a
%     1 kg model of it, b = 5 N s/m, targets at +-10 cm with a 1 cm
%     half-width, T = 0.5 s, motor noise k = 0.2 held for 10 ms, and the
%     between-trial values beta, rho and delta a);
%   - decide: a PLACEHOLDER drift-diffusion decision, a few lines so the
%     rest runs. Replace it with your A7 model (your own function, your
%     fitted drift and bound, divided by 10 if your fit used s = 1),
%     keeping what it returns: the choice (+1 right, -1 left), the decision
%     time and the path of x. ddm_formulas gives the A7 formulas to check
%     it against;
%   - min_jerk_plan: the minimum-jerk path p*, q* and dq*/dt for a reach
%     of signed distance D over T seconds;
%   - feedforward_command: u = m^ dq*/dt + b^ q*, from the brain's
%     estimates of mass and damping;
%   - simulate_arm: the point-mass hand, m d2p/dt2 = F - b dp/dt, stepped
%     with semi-implicit Euler, with the muscle delivering F = u (1 + k xi),
%     xi drawn once per 10 ms piece and held (signal-dependent noise);
%   - checks of those pieces: the decision against the A7 formulas, and
%     the hand landing on target with no noise and a correct model of
%     itself, short with the heavier hand, and spread out with the noise;
%   - plotting helpers: plot_decisions, plot_reaches, plot_trial (one trial
%     in time: x to its bound, then the hand), replay_trial (the same,
%     redrawn every 15 ms of simulated time, for the live demo),
%     plot_endpoints (every reach's error, colored by outcome), plot_run
%     (the quantity your feedback updates, and the success rate in blocks
%     of 20 trials, with and without the update), block_rate and
%     shade_band.
%
% What is left for you (the minimum): the body of the loop. The file runs
% N_TRIALS trials twice, once with your between-trial update and once
% without it, and leaves each trial empty. On each trial, pick the correct
% target, let the decision choose, reach toward the chosen target, score
% the trial (wrong choice, correct but missed, or hit) and feed the
% outcome back with one or both of the update rules on the background
% page ("Closing the loop between trials"), filling the arrays the plots
% read. The places to write code are marked TODO. (The stretch, feedback
% during the reach, goes inside simulate_arm.m; KP, KD, TAU, SIG_Y and
% SIG_Q are there for it.)
%
% Run time: the checks take a few seconds. A loop of 200 trials, twice,
% takes about a second in MATLAB and about 20 s in Octave (the arm's 5000
% steps per reach are the slow part).
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once.
%
% Data: none. Everything is simulated. No toolboxes needed.
% A Python version, a12_starter.py, does the same thing with the same
% names. Units are SI throughout: seconds, meters, kilograms, newtons. The
% random numbers come from randn, seeded with rng; in Python, decide and
% simulate_arm take the generator as an argument instead.

%% Parameters (the table on the background page; see a12_params.m)
P = a12_params();
DT = P.DT;  S = P.S;  V = P.V;  A_BOUND = P.A_BOUND;  T0 = P.T0;
M_REAL = P.M_REAL;  M_HAT = P.M_HAT;  B_REAL = P.B_REAL;  B_HAT = P.B_HAT;
TARGET = P.TARGET;  WIN = P.WIN;  T_MOVE = P.T_MOVE;  K_NOISE = P.K_NOISE;
PIECE = P.PIECE;  A_START = P.A_START;  BETA = P.BETA;  RHO = P.RHO;
DELTA_A = P.DELTA_A;  N_TRIALS = P.N_TRIALS;  BLOCK = P.BLOCK;  SEED = P.SEED;
rng(SEED);

%% Check the pieces
% The decision against the A7 formulas (with your A7 model in place, this
% should still agree).
N_CHECK = 1000;
choices = zeros(1, N_CHECK);
t_decs = zeros(1, N_CHECK);
paths = {};
for j = 1:N_CHECK
    [choices(j), t_decs(j), x] = decide(V, A_BOUND, DT, S);
    if j <= 8
        paths{end + 1} = x;
    end
end
[pc, td] = ddm_formulas(V, A_BOUND, S);
fprintf('Decision check: P(right) = %.3f (formula %.3f), mean decision time = %.3f s (formula %.3f s)\n', ...
        mean(choices > 0), pc, mean(t_decs), td);

% The arm: with no noise and a correct model of itself it lands on target;
% the 1.2 kg hand with the 1 kg model falls short; with noise it spreads.
[t_m, p_star, q_star, dq_star] = min_jerk_plan(TARGET, T_MOVE, DT);
u = feedforward_command(q_star, dq_star, M_HAT, B_HAT);
p_match = simulate_arm(u, M_HAT, B_REAL, 0, DT, PIECE);
p_heavy = simulate_arm(u, M_REAL, B_REAL, 0, DT, PIECE);
fprintf('Arm check, no noise: endpoint %.2f mm from the target with m = m^, %.2f mm with the %.1f kg hand\n', ...
        1000 * (p_match(end) - TARGET), 1000 * (p_heavy(end) - TARGET), M_REAL);
noisy = cell(1, 40);
ends = zeros(1, 40);
for j = 1:40
    noisy{j} = simulate_arm(u, M_REAL, B_REAL, K_NOISE, DT, PIECE);
    ends(j) = noisy{j}(end);
end
fprintf('Arm check, k = %.2f: 40 reaches end %.2f mm from the target on average, standard deviation %.2f mm\n', ...
        K_NOISE, 1000 * (mean(ends) - TARGET), 1000 * std(ends));

figure;
subplot(1, 2, 1);
plot_decisions(paths, A_BOUND, DT);
subplot(1, 2, 2);
plot_reaches(t_m, noisy(1:15), TARGET, WIN, sprintf('Reaches to +10 cm, %.1f kg hand, k = %.2f', M_REAL, K_NOISE));
hold on;
plot(t_m, 100 * p_star, 'k--');
hold off;

%% TODO: the loop
% Arrays the plots read, one entry per trial. The run with the update fills
% the *_with arrays and the histories; the run without it fills ok_without.
amp_hist = NaN(1, N_TRIALS);     % A before each trial (m), if you learn the amplitude
bound_hist = NaN(1, N_TRIALS);   % a before each trial, if you move the bound
err_with = NaN(1, N_TRIALS);     % endpoint error along the reach, m (+ overshoot)
outcome_with = zeros(1, N_TRIALS);   % 1 hit, 2 correct but missed, 3 wrong choice
ok_with = NaN(1, N_TRIALS);      % 1 success, 0 failure
ok_without = NaN(1, N_TRIALS);   % the same, from the run without the update
t_dec_with = NaN(1, N_TRIALS);   % decision times, s
trial_rec = [];                  % one trial for plot_trial (see plot_trial.m)

for update = [true false]        % the run with your update, then the same trials without it
    A = A_START;                 % the amplitude the brain plans
    a = A_BOUND;                 % the bound the decision uses
    for n = 1:N_TRIALS
        % Seeds for this trial's three random steps (target, decision,
        % arm), made from SEED and n alone: call rng(seeds(k)) before step
        % k, so both runs see the same targets and the same noise, and a
        % change in one stage does not shift the noise of another.
        seeds = SEED + 10 * n + (1:3);
        % TODO 1, target: pick the correct side at random.
        % TODO 2, decide: run decide (your A7 model, once it replaces the
        %   placeholder).
        % TODO 3, reach: plan, command and arm, toward the chosen target.
        % TODO 4, score: the endpoint error along the reach (negative when
        %   the hand stops short, on the left as on the right) and the
        %   outcome code, then fill this trial's entries in the arrays above.
        % TODO 5, feed back, only when update is true: one or both of the
        %   page's rules, with each kind of failure sent to the part it
        %   should fix.
        % TODO 6, keep a trial in trial_rec for the figure (and replay it
        %   with replay_trial for the live demo).
    end
end

%% Figures for the run
figure;
ax_x = subplot(2, 1, 1);
ax_p = subplot(2, 1, 2);
plot_trial(ax_x, ax_p, trial_rec, P);

figure;
subplot(3, 1, 1);
plot_endpoints(err_with, outcome_with, WIN);
title(sprintf('The run, %d trials', N_TRIALS));
ax_u = subplot(3, 1, 2);
ax_r = subplot(3, 1, 3);
% If your update moves the bound, plot bound_hist (label 'bound a') in place of 100 * amp_hist.
plot_run(ax_u, ax_r, 100 * amp_hist, 'amplitude A (cm)', ok_with, ok_without, BLOCK);

n_run = sum(isfinite(ok_with));
fprintf('Trials run in the loop: %d of %d.\n', n_run, N_TRIALS);
if n_run == 0
    fprintf(['Still to do: the body of the loop (TODO 1 to 6): pick the target, decide, reach, score and ' ...
             'feed the outcome back; then replace decide with your A7 model.\n']);
else
    fprintf('If decide is still the placeholder, replace it with your own A7 model.\n');
end
