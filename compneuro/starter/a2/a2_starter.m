%% A2 starter: Hodgkin-Huxley with stochastic channels
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A2 asks how big a patch of membrane must be before its
% spikes come at dependable times when every ion channel opens and closes at
% random. This file gives you the model to ask that with.
%
% What it gives you (each function is its own .m file in this folder):
%   - hh_params, hh_rates, hh_steady: the squid-axon Hodgkin-Huxley model
%     with rest at -65 mV, the parameters and rate functions on the A2
%     background page (0/0 points caught);
%   - hh_deterministic: the smooth model, Euler-stepped at dt = 0.01 ms;
%   - hh_stochastic: the same patch with its gates replaced by a finite
%     number of random channels (5 potassium states, 8 sodium states),
%     stepped with binomial draws as the page's "Building it" section
%     describes. It runs several trials at once, each with its own random
%     channels, and can make both kinds of channel random or only one;
%   - binom_draw: binomial random numbers, since binornd needs the
%     Statistics Toolbox and this code needs none;
%   - step_input (the assignment's protocol: 50 ms at zero, then a step),
%     find_spikes (upward crossings of 0 mV), plot_traces and plot_raster;
%   - a check that the deterministic model fires about 2 ms after the step,
%     and one stochastic trial drawn over it.
%
% What is left for you (the minimum): run a small patch and a large patch
% (say 100 and 1,000 square micrometers) through the same input, 20 trials
% each; plot a few voltage traces of each; find each trial's first spike
% after the step (first_spike_after.m, a stub for now); and measure the
% jitter (its standard deviation across trials, and a robust spread, the
% interquartile range divided by 1.35). The places to write code are marked
% TODO.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once.
% In Octave, hh_stochastic takes about 8 s for one trial and 20 s for 20
% trials run together; MATLAB is faster.
%
% Data: none. Everything is simulated. No toolboxes needed.
% A Python version, a2_starter.py, does the same thing with the same names.

%% Parameters (the table on the background page; see hh_params.m)
P = hh_params();
DT = P.DT;
T_HOLD = P.T_HOLD;
T_END = P.T_END;

%% Check the deterministic model
t = 0:DT:T_END;
I = step_input(t);
V_det = hh_deterministic(t, I);
s_det = find_spikes(t, V_det);
fprintf('Deterministic model: V at 49.99 ms = %.2f mV (rest should be near -65)\n', ...
        V_det(round(49.99 / DT) + 1));
after = s_det(s_det > T_HOLD);
if ~isempty(after)
    rate = 0;
    if numel(after) > 1
        rate = (numel(after) - 1) / (after(end) - after(1)) * 1000;
    end
    fprintf('  first spike %.2f ms after the step (about 2 ms expected), then %.0f spikes/s (about 70 expected)\n', ...
            after(1) - T_HOLD, rate);
end

%% One stochastic trial, as a check that the option works
AREA_EXAMPLE = 300;   % square micrometers: 18,000 sodium and 5,400 potassium channels
V_one = hh_stochastic(t, I, AREA_EXAMPLE, 1, 1);
s_one = find_spikes(t, V_one(1, :));
if isempty(s_one), first_one = NaN; else first_one = s_one(1); end
fprintf('One stochastic trial at %g um^2: %d spikes, the first at %.2f ms\n', ...
        AREA_EXAMPLE, numel(s_one), first_one);

figure;
subplot(2, 1, 1);
plot_traces(t, V_one, V_det, [0 T_END], 5, ...
            sprintf('One stochastic trial at %g um^2 over the deterministic model', AREA_EXAMPLE));
subplot(2, 1, 2);
plot_traces(t, V_one, V_det, [40 80], 5, 'Zoomed in on the step');

%% TODO 1: the first spike after the step
% TODO: write first_spike_after.m (in this folder). It takes the spike times
% from find_spikes and returns the first at or after T_HOLD, or NaN if none.
% Decide what to do with a trial that fired on its own just before the step.

%% TODO 2: a small patch and a large patch under the same input
SMALL_AREA = 100;    % square micrometers (6,000 sodium, 1,800 potassium channels)
LARGE_AREA = 1000;
N_TRIALS = 20;
% TODO: run hh_stochastic for SMALL_AREA and for LARGE_AREA, N_TRIALS trials
% each, with the same input I and different seeds. With n_trials = 20 all 20
% trials run together.
V_small = NaN(0, numel(t));   % placeholder: replace with your run
V_large = NaN(0, numel(t));   % placeholder: replace with your run

% TODO: plot a few traces of each, small above large, with plot_traces
% (deterministic on top).

%% TODO 3: the jitter
% TODO: for each patch size, find the spikes in each trial (find_spikes) and
% draw them as a raster (plot_raster). Then find the first spike after the
% step (first_spike_after), and then the jitter: the standard deviation of
% those times across trials (std) and the robust spread, the interquartile
% range divided by 1.35 (sort the times and take the 25th and 75th
% percentiles yourself, since prctile and iqr need the Statistics Toolbox:
% with the n times sorted in x, the median of the lower half,
% median(x(1:floor(n/2))), and of the upper, median(x(ceil(n/2)+1:n)), will do).
% If you marked a trial as left out with NaN, remove the NaNs first, x =
% x(~isnan(x)), because sort puts them last, and report how many trials are
% left. Count the trials that fired during the hold, too.
jitter_small = NaN;   % placeholder
jitter_large = NaN;   % placeholder
fprintf('Jitter (SD of first spike after the step): small %g ms, large %g ms\n', ...
        jitter_small, jitter_large);

if isnan(jitter_small) || isnan(jitter_large)
    fprintf('Still to do: first_spike_after (TODO 1), the small and large patch runs and their plots (TODO 2), and the jitter of each (TODO 3).\n');
else
    fprintf('Both jitters measured. Compare them with the ranges under "Measuring jitter" on the background page.\n');
end
