function [r, since_cue, cue_steps, rewarded] = make_session(n_trials, p_reward, seed, P)
% MAKE_SESSION  One session of n_trials trials on a single time line.
%   Each trial is a random interval (P.ITI_MIN to P.ITI_MAX steps, every
%   feature off), then the cue and the P.K steps of the delay line, with the
%   reward P.D steps after the cue on the rewarded trials. Returns
%     r          reward on every step of the session (1 x n_steps)
%     since_cue  steps since the most recent cue, or -1 in an interval
%     cue_steps  the step of each trial's cue (1 x n_trials, 1-based)
%     rewarded   true on the trials with the reward (logical, 1 x n_trials)
u = park_miller(2 * n_trials, seed);
rewarded = u(1:2:end) < p_reward;
iti = P.ITI_MIN + floor(u(2:2:end) * (P.ITI_MAX - P.ITI_MIN + 1));
n_steps = sum(iti) + n_trials * P.K;
r = zeros(1, n_steps);
since_cue = -ones(1, n_steps);
cue_steps = zeros(1, n_trials);
s = 0;                               % steps used so far
for i = 1:n_trials
    s = s + iti(i);                  % the interval, every feature off
    cue_steps(i) = s + 1;
    since_cue(s + 1:s + P.K) = 0:P.K - 1;
    if rewarded(i)
        r(s + 1 + P.D) = P.R_SIZE;
    end
    s = s + P.K;
end
end
