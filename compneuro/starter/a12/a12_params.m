function P = a12_params()
% A12_PARAMS  The parameters in the table on the A12 background page.
%   Units are SI: seconds, meters, kilograms, newtons.
P.DT = 1e-4;          % time step, s (0.1 ms)
P.S = 0.1;            % decision noise, as in A7
P.V = 0.2;            % drift rate, per s (0.1 to 0.3); its sign says which target is correct
P.A_BOUND = 0.12;     % resting bound a0 (0.08 to 0.16); x starts at a/2
P.T0 = 0.2;           % latency from the decision to the start of the movement, s
P.T_ITI = 1.0;        % time between trials, s
P.M_REAL = 1.2;       % real mass of hand and tool, kg
P.M_HAT = 1.0;        % the brain's estimate of the mass, kg
P.B_REAL = 5.0;       % real damping, N s/m
P.B_HAT = 5.0;        % the brain's estimate of the damping, N s/m
P.TARGET = 0.10;      % targets at +-TARGET, m
P.WIN = 0.01;         % half-width of a target, m
P.T_MOVE = 0.5;       % movement duration T, s (0.2 to 0.8)
P.K_NOISE = 0.2;      % motor noise k
P.PIECE = 0.01;       % the motor noise is held for PIECE seconds (10 ms)
P.A_START = 0.10;     % starting reach amplitude A, m
P.BETA = 0.2;         % learning rate for the amplitude (0.1 to 0.5)
P.RHO = 0.2;          % how fast a raised bound relaxes back to A_BOUND
P.DELTA_A = 0.01;     % how much the bound jumps after a wrong choice
P.N_TRIALS = 200;     % trials in a run
P.BLOCK = 20;         % trials per block for the success rate
% For the stretch (feedback during the reach), not used yet:
P.KP = 100.0;         % N/m
P.KD = 10.0;          % N s/m
P.TAU = 0.1;          % sensory delay, s
P.SIG_Y = 0.001;      % sensory noise on position, m (hold it for a few ms)
P.SIG_Q = 0.01;       % sensory noise on velocity, m/s
P.SEED = 20270408;    % seed for the random numbers, so a run can be repeated
end
