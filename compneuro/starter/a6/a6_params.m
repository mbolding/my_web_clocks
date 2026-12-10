function P = a6_params()
% A6_PARAMS  The parameters in the table on the A6 background page.
%   Angles are in radians in the code, rates in spikes/s, times in seconds.
P.R0 = 2;                % baseline rate, spikes/s
P.RMAX = 30;             % peak rate above baseline, spikes/s
P.KAPPA = 2;             % von Mises concentration (about 98 degrees wide at half height)
P.T_COUNT = 0.2;         % counting window, s
P.N_LIST = 2 .^ (0:10);  % 1, 2, 4, ..., 1024 neurons
P.N_TRIALS = 500;        % trials per population size
P.SIGMA_DELTA_DEG = 2;   % input noise to try: SD of the shift every neuron sees, degrees
P.SEED = 20270218;       % seed for the random numbers, so a run can be repeated
P.DEG = 180 / pi;        % degrees per radian
end
