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
%     resistance, R*I. MATLAB, GNU Octave and Python each draw different
%     random numbers from the same seed, so each makes a different frozen
%     input. Its sd comes out near SIGMA_IN but not exactly on it (10.37 mV
%     in Octave, 9.27 mV in Python), and your rates and reliability numbers
%     will differ a little from those of a classmate who uses another one.
%   - A loop that runs 20 trials of each input through your neuron
%     (run_trials.m).
%   - A spike raster plot, with the two conditions side by side, and a check
%     of your neuron against the firing-rate formula on the background page.
%
% What is left for you (the minimum)
%   1. simulate_lif.m: your own leaky integrate-and-fire neuron, with a small
%      intrinsic noise that is new on every trial. Until you write it, it
%      returns no spikes, so the rasters are empty.
%   2. reliability_corr.m: one number for how reliable the timing is. Until
%      you write it, it returns NaN. For A1 a simpler number is also accepted:
%      the spread (standard deviation) of the first spike's time across the
%      trials, which you can return from reliability_corr instead (a smaller
%      number then means more reliable). The background page explains both.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: open this file and run it section by section
%   (sections start with "%%"), or type a1_starter at the prompt. Keep the
%   helper files (make_constant_input.m, make_frozen_input.m, simulate_lif.m,
%   run_trials.m, rate_theory.m, reliability_corr.m, plot_raster.m) in the
%   same folder. No toolboxes are needed.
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
KERNEL_WIDTH = 2;   % width (standard deviation) of the Gaussian bump for reliability, ms
NUMBER_NAME = 'R';  % the raster titles' name for your reliability number; if you use the
                    % first spike's spread, change it to 'first-spike SD in ms' (smaller is better)

SEED_INPUT = 20270114;   % the frozen input: the same on every trial
SEED_INTRINSIC = 1;      % the neuron's own noise: one stream, drawn from afresh on every trial

%% The two inputs (given: make_constant_input.m, make_frozen_input.m)
I_const = make_constant_input(MU, N_STEPS);
I_frozen = make_frozen_input(MU, SIGMA_IN, TAU_S, N_STEPS, DT, SEED_INPUT);
fprintf('Inputs made: constant %.1f mV; frozen noise mean %.2f mV, sd %.2f mV.\n', ...
    MU, mean(I_frozen), std(I_frozen));

%% Your neuron
% TODO: open simulate_lif.m and write your leaky integrate-and-fire neuron.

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

%% Check your neuron against the formula (given: rate_theory.m)
rng(0);
for RI = [16 20 30]
    s = simulate_lif(make_constant_input(RI, N_STEPS), DT, TAU_M, 0, P);
    if numel(s) > 1
        rate = 1000 / mean(diff(s));   % from the mean interval, Hz
    else
        rate = 0;
    end
    fprintf('  constant %4.1f mV, no noise: your neuron %5.1f Hz, formula %5.1f Hz\n', ...
        RI, rate, rate_theory(RI, TAU_M, P));
end

%% Reliability
% TODO: open reliability_corr.m and write the reliability measure.
R_const = reliability_corr(spikes_const, T_MAX, KERNEL_WIDTH, DT);
R_frozen = reliability_corr(spikes_frozen, T_MAX, KERNEL_WIDTH, DT);
fprintf('Reliability: constant %.3f, frozen noise %.3f.\n', R_const, R_frozen);

%% Plot the inputs and the two rasters side by side (given: plot_raster.m)
names = {'Constant input', 'Frozen noise'};
inputs = {I_const, I_frozen};
trains = {spikes_const, spikes_frozen};
rates = [rate_const, rate_frozen];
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
    if isnan(Rs(col))
        rtxt = 'R not computed yet';
    else
        rtxt = sprintf('%s = %.2f', NUMBER_NAME, Rs(col));
    end
    subplot(2, 2, col + 2);
    plot_raster(trains{col}, T_MAX, sprintf('%s: %.1f Hz, %s', names{col}, rates(col), rtxt));
end
% To save the figure as a picture file, remove the % from the next line:
% saveas(gcf, 'a1_rasters.png')

%% What is left
todo = {};
if sum(cellfun(@numel, [spikes_const, spikes_frozen])) == 0
    todo{end+1} = 'write simulate_lif.m (the rasters are empty)';
end
if isnan(R_const) || isnan(R_frozen)
    todo{end+1} = 'write reliability_corr.m, or your own simpler number (no reliability number yet)';
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf('Both parts written. Check the rates against the formula, then compare the two rasters.\n');
end
