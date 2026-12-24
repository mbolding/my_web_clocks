function spike_trains = run_trials(I, n_trials, dt, tau_m, sigma_int, P)
% RUN_TRIALS  The same input I on every trial, through simulate_lif.
% Returns a 1 x n_trials cell array of spike-time vectors (ms).
spike_trains = cell(1, n_trials);
for k = 1:n_trials
    spike_trains{k} = simulate_lif(I, dt, tau_m, sigma_int, P);
end
end
