function P = a3_params()
% A3_PARAMS  The parameters in the table on the A3 background page.
%   Times are in seconds and rates in Hz.
P.P_RELEASE = 0.5;       % release probability of a site that holds a vesicle
P.TAU_REC = 0.5;         % recovery time constant, s (500 ms)
P.TAU_REC_NONE = 0;      % no depression: an empty site refills before the next spike
P.RATE_SLOW = 5;         % Hz
P.RATE_FAST = 50;        % Hz
P.EPS = 0.01;            % the course's tolerance: failures on at most 1 percent of spikes
P.N_MAX = 200;           % most synapses to try
P.N_LIST = [1 2 3 4 5 7 10 14 17 20 25 30 40 50 70 100 110 120 130 140 170 200];
P.T_SETTLE = 5 * P.TAU_REC;  % s: drop the spikes before this, while the pool settles
P.N_COUNT = 10000;       % spikes to count after T_SETTLE when measuring failures
P.N_TRIALS_AVG = 300;    % trials of one synapse to average for TODO 1
P.SEED = 20270128;       % seed for the random numbers, so a run can be repeated
end
