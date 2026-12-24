% A1 starter: an integrate-and-fire neuron and spike-timing reliability
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   Repeating Mainen and Sejnowski (1995) on a model neuron: does a neuron
%   fire at the same moments every time it gets the same input? You compare a
%   constant input with a frozen, fluctuating input, 20 trials each.
%
% What it gives you
%   - The model parameters from the background page (the same as the demo).
%   - The two inputs: a constant current and a frozen noisy current (an
%     Ornstein-Uhlenbeck process with a 5 ms correlation time, made once from
%     a fixed seed). Inputs are in millivolts: current times membrane
%     resistance, R*I.
%   - A neuron whose voltage already moves the way it should: it leaks, it
%     follows its input, and it has a little noise of its own. What it cannot
%     do yet is spike.
%   - A picture of its voltage, a check of its firing rate against the formula
%     on the background page, a loop that runs 20 trials of each input, and
%     the two rasters side by side.
%
% What is left for you (the minimum), in three steps
%   1. The spike, in simulate_lif.m: when the voltage reaches threshold,
%      record the time and reset the voltage.
%   2. The refractory period, in simulate_lif.m: after a spike, hold the
%      voltage at reset for 2 ms.
%   3. first_spike_spread.m: one number for how reliable the timing is.
%   Do them in order, and run a1_starter after each one. Every place you need to
%   write code is marked TODO, and the last line printed says what is left.
%   A slot marked STRETCH is for the stretch goal and can stay as it is.
%
% MATLAB, GNU Octave and Python each draw different random numbers from the
% same seed, so each makes a different frozen input, and your numbers will
% differ a little from those of a classmate who uses another one.
%
% How to run it
%   MATLAB or GNU Octave: open this file and run it section by section
%   (sections start with "%%"), or type a1_starter at the prompt. Keep the
%   helper files (simulate_lif.m, first_spike_spread.m, reliability_corr.m,
%   make_constant_input.m, make_frozen_input.m, run_trials.m, rate_theory.m,
%   plot_raster.m) in the same folder. No toolboxes are needed.
%
% Data it expects
%   None. Both inputs are made here.

%% Parameters
P = struct();       % start empty, so nothing left over from another script carries in
P.E_L = -65;        % resting (leak reversal) potential, mV
P.V_TH = -50;       % threshold, mV
P.V_RESET = -65;    % reset, mV
P.T_REF = 2;        % refractory period, ms
TAU_M = 20;         % membrane time constant, ms
SIGMA_INT = 0.4;    % intrinsic (private) noise, mV; new on every trial

DT = 0.1;           % time step, ms
T_MAX = 1000;       % length of one trial, ms
N_STEPS = round(T_MAX / DT);
t = (0:N_STEPS-1) * DT;   % time of each step, ms

N_TRIALS = 20;
MU = 16;            % mean input R*I, mV (threshold is reached at V_TH - E_L = 15 mV)
SIGMA_IN = 10;      % size of the input fluctuation, mV
TAU_S = 5;          % correlation time of the input fluctuation, ms
KERNEL_WIDTH = 2;   % STRETCH: width (sd) of the bump in reliability_corr.m, ms

SEED_INPUT = 20270114;   % the frozen input: the same on every trial
SEED_INTRINSIC = 1;      % the neuron's own noise: one stream, drawn from afresh on every trial

%% The two inputs (given: make_constant_input.m, make_frozen_input.m)
I_const = make_constant_input(MU, N_STEPS);
I_frozen = make_frozen_input(MU, SIGMA_IN, TAU_S, N_STEPS, DT, SEED_INPUT);
fprintf('Inputs made: constant %.1f mV; frozen noise mean %.2f mV, sd %.2f mV.\n', ...
    MU, mean(I_frozen), std(I_frozen));

%% Your neuron (steps 1 and 2)
% TODO: open simulate_lif.m and do step 1, then step 2.

%% Look at one neuron, and check it against the formula (given: rate_theory.m)
rng(0);
rates_ok = true;
for RI = [16 20 30]
    s = simulate_lif(make_constant_input(RI, N_STEPS), DT, TAU_M, 0, P);
    if numel(s) > 1
        rate = 1000 / mean(diff(s));   % from the mean interval, Hz
    else
        rate = 0;
    end
    fprintf('  constant %4.1f mV, no noise: your neuron %5.1f Hz, formula %5.1f Hz\n', ...
        RI, rate, rate_theory(RI, TAU_M, P));
    if abs(rate - rate_theory(RI, TAU_M, P)) > 0.5
        rates_ok = false;
    end
end

[s, V_one] = simulate_lif(make_constant_input(20, N_STEPS), DT, TAU_M, 0, P);
figure('Position', [100 100 800 300]);
plot(t, V_one, 'b'); hold on;
plot([0 T_MAX], P.V_TH * [1 1], 'k--');
hold off;
xlim([0 200]);
xlabel('Time (ms)'); ylabel('V (mV)');
title('One neuron, constant 20 mV input, its own noise off (dashed: threshold)');

%% Run 20 trials of each input (given: run_trials.m)
% The same input on every trial. The intrinsic noise comes from randn, which
% keeps drawing new numbers after this one seed, so it differs on every trial.
rng(SEED_INTRINSIC);
spikes_const = run_trials(I_const, N_TRIALS, DT, TAU_M, SIGMA_INT, P);
spikes_frozen = run_trials(I_frozen, N_TRIALS, DT, TAU_M, SIGMA_INT, P);

mean_rate = @(spike_trains, t_max) mean(cellfun(@numel, spike_trains)) / (t_max / 1000);
rate_const = mean_rate(spikes_const, T_MAX);
rate_frozen = mean_rate(spikes_frozen, T_MAX);
fprintf('Mean rate: constant %.1f Hz, frozen noise %.1f Hz.\n', rate_const, rate_frozen);

%% Step 3: one number for reliability
% TODO: open first_spike_spread.m and do step 3.
spread_const = first_spike_spread(spikes_const);
spread_frozen = first_spike_spread(spikes_frozen);
fprintf('First-spike spread: constant %.2f ms, frozen noise %.2f ms.\n', spread_const, spread_frozen);

%% STRETCH: a number that uses every spike (optional)
% STRETCH: open reliability_corr.m and write the correlation measure.
R_const = reliability_corr(spikes_const, T_MAX, KERNEL_WIDTH, DT);
R_frozen = reliability_corr(spikes_frozen, T_MAX, KERNEL_WIDTH, DT);
if ~isnan(R_const)
    fprintf('Correlation measure: constant %.3f, frozen noise %.3f.\n', R_const, R_frozen);
end

%% Plot the inputs and the two rasters side by side (given: plot_raster.m)
names = {'Constant input', 'Frozen noise'};
inputs = {I_const, I_frozen};
trains = {spikes_const, spikes_frozen};
rates = [rate_const, rate_frozen];
spreads = [spread_const, spread_frozen];
Rs = [R_const, R_frozen];
lims = [min(I_frozen), max(I_frozen)];
figure('Position', [100 100 1100 600]);
for col = 1:2
    subplot(2, 2, col);
    plot(t, inputs{col}, 'b'); hold on;
    plot([0 T_MAX], (P.V_TH - P.E_L) * [1 1], 'k:');
    hold off;
    xlim([0 T_MAX]); ylim(lims);
    ylabel('Input R*I (mV)');
    title(names{col});
    label = sprintf('%s: %.1f Hz', names{col}, rates(col));
    if ~isnan(spreads(col))
        label = sprintf('%s, first-spike spread %.2f ms', label, spreads(col));
    end
    if ~isnan(Rs(col))
        label = sprintf('%s, R = %.2f', label, Rs(col));
    end
    subplot(2, 2, col + 2);
    plot_raster(trains{col}, T_MAX, label);
end
% To save this figure as a picture file, remove the % from the next line:
% saveas(gcf, 'a1.png')

%% What is left
todo = {};
if sum(cellfun(@numel, [spikes_const, spikes_frozen])) == 0
    todo{end+1} = 'step 1, the spike (no spike times are recorded yet)';
    todo{end+1} = 'step 2, the refractory period';
elseif rate_const > 1000
    todo{end+1} = 'step 1, the reset (your neuron spikes at every time step: set the voltage back after a spike)';
    todo{end+1} = 'step 2, the refractory period';
elseif ~rates_ok
    todo{end+1} = 'step 2, the refractory period (your rates do not match the formula yet)';
end
if isnan(spread_const) || isnan(spread_frozen)
    todo{end+1} = 'step 3, first_spike_spread.m';
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf('All three steps done. Now compare the two rasters: what is different, and why?\n');
end
