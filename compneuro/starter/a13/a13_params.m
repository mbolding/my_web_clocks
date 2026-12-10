function P = a13_params()
% A13_PARAMS  The parameters of the A13 harness and its stand-in layers.
%   Times in s, positions in cm, angles in degrees, rates in spikes/s.
%   Add your own layer's parameters here.
P.SEED = 20270415;    % seed for every generator, so a run can be repeated
P.STIM_HARD = 2.0;    % stimulus, deg from the boundary (+ means the right target is correct)
P.STIM_EASY = 10.0;
% parts
P.P_FAIL = 0.3;       % release failure probability (A3), a guess until the parts layer is in
P.JITTER = 0.002;     % spike timing jitter, s (A1, A2), a guess too
% inputs
P.N_POOL = 20;        % neurons in each of the two pools
P.R0 = 20.0;          % rate at stimulus 0, spikes/s
P.R_GAIN = 0.5;       % change in rate per degree, spikes/s per deg (+ for the right pool, - for the left)
P.DT_SPIKE = 1e-3;    % grid the spikes are made on, s
P.BIN = 0.05;         % counting bin, s (as in the A11 decoder)
P.T_STIM = 2.0;       % how long the stimulus and the sensory response last, s
% core
P.DT = 1e-4;          % step of the decision and the arm, s (0.1 ms, as in A7 and A12)
P.KAPPA = 0.06;       % drift per degree of estimated stimulus, per s
P.S = 0.1;            % decision noise, as in A7
P.A_BOUND = 0.2;      % bound a; x starts at a/2
P.ALPHA = 0.2;        % learning rate for the expected reward (A9)
P.V0 = 0.5;           % starting expected reward
% output
P.T0 = 0.2;           % latency from the decision to the start of the movement, s
P.T_MOVE = 0.5;       % movement duration, s
P.TARGET = 10.0;      % targets at +-TARGET, cm
P.WIN = 1.0;          % half-width of a target, cm
P.PLAN_SD = 0.5;      % planning (aiming) error, cm
P.M_REAL = 1.2;       % real mass of the hand, kg
P.M_HAT = 1.0;        % the brain's estimate of the mass, kg
P.B = 5.0;            % damping, real and estimated, N s/m
P.K_NOISE = 0.2;      % signal-dependent muscle noise k
P.PIECE = 0.01;       % muscle noise held for PIECE s
P.KP = 30.0;          % feedback gain on position, N/m (A12's 100 and 10 overshoot by about 8 mm here)
P.KD = 5.0;           % feedback gain on velocity, N s/m
P.TAU = 0.1;          % sensory delay of the feedback, s
P.SIG_Y = 0.1;        % feedback sensor noise on position, cm
P.SIG_Q = 1.0;        % feedback sensor noise on velocity, cm/s
P.SENSE_PIECE = 0.005;  % feedback sensor noise held for SENSE_PIECE s
% one switch per noise source: 1 on, 0 off
P.NOISE.parts = 1;     % the parts stand-in draws nothing; for a parts layer that does
P.NOISE.sensors = 1;
P.NOISE.decision = 1;
P.NOISE.plan = 1;
P.NOISE.muscles = 1;
P.NOISE.feedback = 1;
end
