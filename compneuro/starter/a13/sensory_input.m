function sens = sensory_input(stim_deg, parts, P, seed)
% SENSORY_INPUT  STAND-IN for the inputs layer (A4 to A6). Two pools of
%   N_POOL neurons, rate R0 +- R_GAIN stim_deg, spikes on a DT_SPIKE grid,
%   each spike moved by jitter_s and lost with probability p_fail, counted
%   in BIN bins, read by the difference of the pool averages. Returns a
%   struct with t (bin starts, s), bin (s), est (deg), var (deg^2), counts
%   (neurons x bins) and pool (+1 or -1 per neuron). See a13_starter.m.
rng(seed);
n_pool = P.N_POOL;  bw = P.BIN;
n_bins = round(P.T_STIM / bw);
pool = [ones(1, n_pool), -ones(1, n_pool)];
rate = max(P.R0 + pool * P.R_GAIN * stim_deg, 0);          % spikes/s
keep = 1 - parts.p_fail;
if P.NOISE.sensors
    n_grid = round(P.T_STIM / P.DT_SPIKE);
    fired = rand(2 * n_pool, n_grid) < repmat(rate' * P.DT_SPIKE, 1, n_grid);
    [neuron, step] = find(fired);
    times = (step - 0.5) * P.DT_SPIKE + parts.jitter_s * randn(numel(step), 1);
    arrived = rand(numel(step), 1) >= parts.p_fail;
    counts = spike_bin_counts(neuron(arrived), times(arrived), 2 * n_pool, bw, n_bins);
else
    counts = repmat(rate' * keep * bw, 1, n_bins);         % the expected counts
end
m_r = mean(counts(pool > 0, :), 1);
m_l = mean(counts(pool < 0, :), 1);
scale = 2 * P.R_GAIN * keep * bw;                          % counts per degree
sens.t = (0:n_bins - 1) * bw;
sens.bin = bw;
sens.est = (m_r - m_l) / scale;
sens.var = (m_r + m_l) / n_pool / scale^2;                 % Poisson variance of est
sens.counts = counts;
sens.pool = pool;
end
