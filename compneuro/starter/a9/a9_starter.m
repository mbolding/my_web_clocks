%% A9 starter: a temporal-difference learning agent and the dopamine prediction error
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: a tone (the cue) comes on, and 1.5 s later a drop of
% juice arrives, but only on 75 percent of trials. A temporal-difference
% (TD) learner has to predict the reward from that unreliable experience.
% You write the TD rule and measure its prediction error at the cue and at
% the reward, before and after learning, to compare with what dopamine
% neurons do.
%
% What it gives you (each function is its own .m file in this folder):
%   - a9_params: the parameters in the table on the A9 background page
%     (DT = 0.1 s, the reward D = 15 steps after the cue, gamma = 0.98,
%     alpha = 0.2, the reward on P_REWARD = 0.75 of trials);
%   - make_session: one long session of N_TRIALS trials on a single time
%     line, with a random interval between trials (from the end of one
%     trial to the next cue, 1 to 3 s), so nothing before a cue predicts
%     it. It returns the reward on every step, the step of every cue and
%     whether each trial was rewarded. The random numbers come from
%     park_miller, a small generator written out in both languages, so this
%     and a9_starter.py run exactly the same session;
%   - delay_line: the tapped delay line (complete serial compound). Feature
%     k is 1 on the step exactly k steps after the most recent cue, for
%     k = 0 to K - 1 (column k + 1), and every feature is 0 between trials;
%   - run_td: the loop over the steps of the session, with the feature
%     vectors at this step and the one before, and the weights, all ready.
%     The TD rule inside it is yours;
%   - trial_windows: cuts the session's errors into one row per trial, from
%     1 s before the cue to 2.9 s after it, so the cue is column CUE_COL and
%     the reward column REW_COL, as in the background page's demo;
%   - plots: plot_error_heatmap (trial down, time across, the color clipped
%     at +-0.2 and grown as the square root, so the faint middle of the walk
%     shows), plot_trial_errors (single trials or averages) and
%     plot_cue_reward (the error at the cue and at the reward time against
%     trial number).
%
% What is left for you (the minimum):
%   1. run_td.m: the TD error delta_t = r_t + gamma V_t - V_(t-1) and the
%      weight update. Until you write it, every error is 0 and the plots
%      are flat.
%   2. The prediction error at the cue and at the reward before and after
%      learning, with the reward on 75 percent of trials: pick the trials,
%      plot them, and report the numbers (on rewarded and on unrewarded
%      trials apart) beside what the background page predicts.
%   The places to write code are marked TODO.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once. It runs in a
% few seconds. No toolboxes needed.
%
% Data: none. The session is made here.
% A Python version, a9_starter.py, does the same thing with the same names.
% MATLAB counts from 1, so trial i and step t here are i - 1 and t - 1
% there, and feature k is column k + 1 of X and entry k + 1 of w.

%% Parameters (the table on the background page; see a9_params.m)
P = a9_params();
DT = P.DT; D = P.D; K = P.K;
P_REWARD = P.P_REWARD; GAMMA = P.GAMMA; ALPHA = P.ALPHA;
N_TRIALS = P.N_TRIALS; N_LATE = P.N_LATE;
CUE_COL = P.CUE_COL; REW_COL = P.REW_COL; R_SIZE = P.R_SIZE;

%% Make the session and the delay line
[r, since_cue, cue_steps, rewarded] = make_session(N_TRIALS, P_REWARD, P.SEED, P);
X = delay_line(since_cue, K);
fprintf('Session: %d trials, %d steps (%.0f s), reward on %d trials (%.2f; P_REWARD = %.2f)\n', ...
        N_TRIALS, numel(r), numel(r) * DT, sum(rewarded), mean(rewarded), P_REWARD);

%% Run the learner and cut the session into trials
[delta, w] = run_td(X, r, ALPHA, GAMMA);
E = trial_windows(delta, cue_steps, P);    % N_TRIALS x WIN
cue_err = E(:, CUE_COL)';
rew_err = E(:, REW_COL)';

% Checks. On the first rewarded trial (trial 1 with this seed) every weight
% is still 0, so the error must be exactly 1 at the reward and 0 everywhere
% else. On the trial after it, the weight learned there gives an error of
% gamma x alpha x r one step before the reward time, whether or not that
% trial is rewarded.
i1 = find(rewarded, 1);                 % the first rewarded trial
if ~isempty(i1) && i1 < N_TRIALS
    others = E(i1, [1:REW_COL - 1, REW_COL + 1:end]);
    ok1 = abs(E(i1, REW_COL) - R_SIZE) < 1e-12 && max(abs(others)) < 1e-12;
    verdict = 'not right yet (write or check run_td)';
    if ok1
        verdict = 'right';
    end
    fprintf('Check, trial %d (the first rewarded): error %.3f at the reward, largest elsewhere %.3f: %s\n', ...
            i1, E(i1, REW_COL), max(abs(others)), verdict);
    step_before = E(i1 + 1, REW_COL - 1);
    ok2 = abs(step_before - GAMMA * ALPHA * R_SIZE) < 1e-12;
    verdict = 'not right yet (write or check run_td)';
    if ok2
        verdict = 'right';
    end
    fprintf('Check, trial %d (the next): error %.3f one step before the reward time, should be %.3f: %s\n', ...
            i1 + 1, step_before, GAMMA * ALPHA * R_SIZE, verdict);
else
    fprintf('Checks skipped: they need a rewarded trial before the last one, and this session has none.\n');
end

%% Plots of the whole session
figure(1); clf;
subplot(1, 2, 1);
plot_error_heatmap(E, sprintf('TD error on every trial (P_REWARD = %.2f)', P_REWARD), P);
subplot(1, 2, 2);
plot_cue_reward(cue_err, rew_err, rewarded);
title('Error at the cue and at the reward time');

%% TODO 2: before and after learning
% TODO: choose the trials that show the error before learning (the first
% rewarded trial, and the first unrewarded trial after it: trials 1 and 2
% with this seed) and after it (the last N_LATE trials), and plot them with
% plot_trial_errors: single early trials, and the late
% average of the rewarded and of the unrewarded trials apart (each as a
% 1 x WIN row). Then fill in the numbers below: the mean error at the cue
% and at the reward time over the late trials, rewarded and unrewarded
% apart, with the trial to trial standard deviation, and set the predicted
% values from the page (gamma^D p at the cue, 1 - p and -p at the reward
% time). That SD is the spread from trial to trial within this one run, not
% the spread across independent runs that the page's Going deeper works out.
figure(2); clf;
subplot(1, 2, 1);
plot_trial_errors(E, 1, {'trial 1'}, P);      % placeholder: add your early trials
title('Before learning');
subplot(1, 2, 2);
title(sprintf('After learning (last %d trials)', N_LATE));   % TODO: plot the late averages here

after = struct('cue', NaN, 'cue_sd', NaN, 'rew_yes', NaN, 'rew_no', NaN);   % placeholders
predicted = struct('cue', NaN, 'rew_yes', NaN, 'rew_no', NaN);              % placeholders
fprintf(['After learning: cue %.3f (sd %.3f, predicted %.3f), reward time %.3f when rewarded ' ...
         '(predicted %.3f) and %.3f when not (predicted %.3f)\n'], ...
        after.cue, after.cue_sd, predicted.cue, after.rew_yes, ...
        predicted.rew_yes, after.rew_no, predicted.rew_no);

if any(isnan([cell2mat(struct2cell(after)); cell2mat(struct2cell(predicted))]))
    fprintf(['Still to do: the TD rule in run_td (TODO 1), and the error at the cue and ' ...
             'the reward before and after learning, plotted and compared with the ' ...
             'predictions (TODO 2).\n']);
else
    fprintf('All the numbers are filled in. Compare each with its prediction, and with the checks above.\n');
end
