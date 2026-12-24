function P = a9_params()
% A9_PARAMS  The parameters in the table on the A9 background page.
%   Steps are DT = 0.1 s long. The same values as a9_starter.py.
P.DT = 0.1;          % time step, s
P.D = 15;            % steps from the cue to the reward (1.5 s); keep D below K, raising K if you need to
P.K = 30;            % features in the delay line: steps 0 to 29 after the cue (3 s)
P.R_SIZE = 1;        % reward size (arbitrary units)
P.P_REWARD = 0.75;   % fraction of trials with the reward
P.GAMMA = 0.98;      % discount per step
P.ALPHA = 0.2;       % learning rate
P.N_TRIALS = 500;    % trials in the session
P.ITI_MIN = 10;      % shortest interval between trials, steps (1 s), from the
P.ITI_MAX = 30;      %   end of the delay line to the next cue; longest is 3 s
P.PRE = 10;          % steps before the cue kept in each trial's window (1 s)
P.WIN = P.PRE + P.K; % steps in a window: 40, so 4 s
P.CUE_COL = P.PRE + 1;        % the cue's column in a window (11 in MATLAB, 10 in Python)
P.REW_COL = P.PRE + P.D + 1;  % the reward's column in a window (26 in MATLAB, 25 in Python)
P.N_LATE = 200;      % the last N_LATE trials count as "after learning"
P.CLIP = 0.2;        % heat map color limit
P.SEED = 20270311;   % seed for park_miller; with this one trial 1 is rewarded and trial 2 is not
end
