% A10 starter: your own movement noise with a phone accelerometer
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   Harris and Wolpert (1998) assumed that the noise in a motor command grows
%   in proportion to the command. You test that on yourself. You move your
%   phone back and forth in time with a metronome at four or more sizes of
%   movement, holding it the same way throughout. The moving mass (hand and
%   phone) is then fixed, so the force behind each stroke is proportional to
%   its peak acceleration, and the idea predicts that the standard deviation
%   of the peaks grows in proportion to their mean: a straight line through
%   zero, whose slope k is the coefficient of variation.
%
% What it gives you
%   - load_motion.m: reads the CSV the A10 motion-logging page saves (one
%     row per motion reading: t_ms, block, size_label, tempo_bpm, ax, ay, az,
%     ax_g, ay_g, az_g) and checks its columns.
%   - block_trace.m: one recording resampled to an even 100 Hz grid, gravity
%     removed, projected onto the axis the phone moved along (the direction
%     of largest variance) and lightly smoothed (gauss_smooth.m), in m/s^2.
%   - split_cycles.m: the movement cycles in a trace, found where the
%     smoothed acceleration crosses zero going up, with the first few cycles
%     dropped while you settle into the rhythm. Each cycle holds one push at
%     each end of the movement: one positive and one negative lobe of
%     acceleration.
%   - Plots (plot_block.m, plot_sd_vs_mean.m): a few seconds of each
%     recording with its cycles marked, and the plot the brief asks for
%     (spread against mean, one point per size), which draws your points and
%     fitted lines once you have them.
%
% What is left for you (the minimum)
%   1. cycle_peaks.m: the peak acceleration in each cycle. Until you write
%      it, it returns no peaks and the summary plot is empty.
%   2. summarize.m: the mean, the standard deviation and the standard error
%      of that standard deviation for each size of movement.
%   3. fit_lines.m: the line through zero (slope k) and the line with an
%      intercept, with 95% intervals.
%   Then decide whether your plot is a straight line through zero.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: open this file and run it section by section
%   (sections start with "%%"), or type a10_starter at the prompt. Keep the
%   helper files (load_motion.m, size_number.m, gauss_smooth.m,
%   block_trace.m, split_cycles.m, cycle_peaks.m, summarize.m, fit_lines.m,
%   plot_block.m, plot_sd_vs_mean.m) in the same folder. No toolboxes are
%   needed. As given it runs in a few seconds.
%
% Data it expects (in the folder you run it from)
%   - a10_motion.csv: your own recordings, saved by the A10 motion-logging
%     page (tasks/a10.html on the course site). Rename DATA_FILE if you
%     saved several sessions under other names.
%   - a10_sample_motion.csv: four 15 s recordings from a simulated phone,
%     used when your own file is not there, so the script runs before you
%     record. The metronome ran at 120 clicks a minute (one click at each end
%     of the movement, one cycle a second), at spans of 5, 10, 20 and 40 cm
%     end to end, in shuffled order. Each stroke's peak acceleration has a
%     standard deviation of 7% of its mean (k = 0.07), with an independent
%     0.03 m/s^2 that does not grow with it, and the trace carries a little
%     tremor and sensor noise, so your code should find k (the slope of the
%     line through zero) near 0.07 and an intercept near zero. Report results
%     from your own data.
%   Acceleration is in m/s^2. ax, ay, az exclude gravity (the phone's own
%   estimate; NaN where the phone gives none), ax_g, ay_g, az_g include it.
%   t_ms is milliseconds from the start of that block's logging, which begins
%   on a metronome click.

%% Settings
DATA_FILE = 'a10_motion.csv';            % your own recordings, from the motion-logging page
SAMPLE_FILE = 'a10_sample_motion.csv';   % the simulated phone, used if DATA_FILE is missing
USE_GRAVITY = false;    % false: the columns without g; true: the columns with g, slow part removed
FS_GRID = 100;          % Hz, the even grid each recording is resampled to
SMOOTH_HZ = 10;         % Hz, the -3 dB point of the Gaussian smoothing
SKIP_CYCLES = 2;        % cycles dropped at the start of each recording
SHOW_S = 6;             % seconds of each recording to plot
N_BOOT = 1000;          % bootstrap resamples, for your fit_lines
SEED = 1;               % for your bootstrap
rng(SEED);

%% Load the recordings (given: load_motion.m)
data_path = DATA_FILE;
if exist(data_path, 'file') ~= 2
    data_path = SAMPLE_FILE;
    fprintf('%s not found, so using the simulated phone in %s.\n', DATA_FILE, SAMPLE_FILE);
end
if exist(data_path, 'file') ~= 2
    error('Neither %s nor %s is here. Put one in the folder you run from.', DATA_FILE, SAMPLE_FILE);
end
M = load_motion(data_path);
blocks = unique(M.block);
fprintf('Loaded %d readings in %d blocks from %s.\n', numel(M.t_ms), numel(blocks), data_path);

%% One recording at a time: trace and cycles (given: block_trace.m, split_cycles.m)
R = struct('block', {}, 'label', {}, 'tempo', {}, 't', {}, 'a', {}, 'axis', {}, 'rate', {}, ...
    'starts', {}, 'ends', {}, 'peaks_t', {}, 'peaks_v', {});
for i = 1:numel(blocks)
    r = struct();
    b = blocks(i);
    k = find(M.block == b, 1);
    r.block = b;
    r.label = M.size_label{k};
    r.tempo = M.tempo_bpm(k);
    [r.t, r.a, r.axis, r.rate] = block_trace(M, b, USE_GRAVITY, FS_GRID, SMOOTH_HZ);
    [r.starts, r.ends] = split_cycles(r.t, r.a, r.tempo, SKIP_CYCLES);
    r.peaks_t = zeros(0, 1);
    r.peaks_v = zeros(0, 1);
    R(end + 1) = r;
    fprintf('  block %d: size %s at %g per minute, %.1f s at about %.0f readings/s, axis (%.2f, %.2f, %.2f), %d cycles kept.\n', ...
        b, r.label, r.tempo, r.t(end) - r.t(1), r.rate, r.axis(1), r.axis(2), r.axis(3), numel(r.starts));
end
% Sort by size, then tempo, then block.
keys = zeros(numel(R), 3);
for i = 1:numel(R)
    keys(i, :) = [size_number(R(i).label), R(i).tempo, R(i).block];
end
[~, order] = sortrows(keys);
R = R(order);

%% Plot the recordings with their cycles (given: plot_block.m)
n = numel(R);
ncol = min(4, n);
nrow = ceil(n / ncol);
figure('Position', [100 100 300 * ncol 280 * nrow]);
for i = 1:n
    subplot(nrow, ncol, i);
    plot_block(R(i), SHOW_S);
end

%% Your analysis: peaks, spread against mean, and the lines (TODO, the minimum)
% TODO: open cycle_peaks.m, summarize.m and fit_lines.m and write them. The
% next section calls them for every recording and every size.

%% Run the analysis (given loop)
for i = 1:n
    [pt, pv] = cycle_peaks(R(i).t, R(i).a, R(i).starts, R(i).ends);
    R(i).peaks_t = pt(:);
    R(i).peaks_v = pv(:);
end

% Pool the blocks that share a size label and a tempo.
gk = cell(n, 1);
for i = 1:n
    gk{i} = sprintf('%06d|%s|%010.3f', size_number(R(i).label), R(i).label, R(i).tempo);
end
[gnames, ~, gid] = unique(gk);
ng = numel(gnames);
tempos = unique([R.tempo]);
labels = cell(ng, 1);
means = NaN(ng, 1);
sds = NaN(ng, 1);
ses = NaN(ng, 1);
peaks_by_size = cell(ng, 1);
for g = 1:ng
    peaks = zeros(0, 1);
    members = find(gid(:) == g);
    for i = members'
        peaks = [peaks; R(i).peaks_v];
    end
    label = R(members(1)).label;
    if numel(members) > 1 && ~isempty(peaks)
        % Two recordings of one size are never quite the same size. Shift each to
        % their shared mean, so the difference is not counted as noise.
        shared = mean(peaks);
        peaks = zeros(0, 1);
        for i = members'
            if ~isempty(R(i).peaks_v)
                fprintf('    block %d, size %s: mean peak %.3f m/s^2\n', R(i).block, label, mean(R(i).peaks_v));
                peaks = [peaks; R(i).peaks_v - mean(R(i).peaks_v) + shared];
            end
        end
    end
    [means(g), sds(g), ses(g), npk] = summarize(peaks);
    if numel(tempos) == 1
        labels{g} = label;
    else
        labels{g} = sprintf('%s at %g', label, R(members(1)).tempo);
    end
    peaks_by_size{g} = peaks;
    fprintf('  %s: %d peaks, mean %.3f m/s^2, SD %.3f m/s^2.\n', labels{g}, npk, means(g), sds(g));
end
fit = fit_lines(means, sds, peaks_by_size, N_BOOT);
if isfinite(fit.k)
    fprintf('Line through zero: k = %.3f (95%% interval %.3f to %.3f).\n', fit.k, fit.k_ci(1), fit.k_ci(2));
end
if isfinite(fit.slope)
    fprintf('Line with an intercept: %.3f m/s^2 (95%% interval %.3f to %.3f), slope %.3f.\n', ...
        fit.intercept, fit.intercept_ci(1), fit.intercept_ci(2), fit.slope);
end

%% The plot the brief asks for (given: plot_sd_vs_mean.m)
figure('Position', [100 100 1100 420]);
subplot(1, 2, 1);
plot_sd_vs_mean(labels, means, sds, ses, fit);
% The same points as a coefficient of variation: flat if the noise is purely signal dependent.
subplot(1, 2, 2);
ok = isfinite(means) & isfinite(sds) & means > 0;
if any(ok)
    plot(means(ok), sds(ok) ./ means(ok), 'ko');
    if isfinite(fit.k)
        hold on;
        plot([0 1.1 * max(means(ok))], [fit.k fit.k], 'Color', [0.17 0.63 0.17], 'LineWidth', 2);
        hold off;
    end
    yl = ylim;
    ylim([0 yl(2)]);
else
    text(0.5, 0.5, 'No points yet', 'Units', 'normalized', 'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5]);
end
xlabel('Mean peak acceleration (m/s^2)');
ylabel('SD / mean');
title('Coefficient of variation at each size');

% With peaks found, the recordings again, now with the peaks marked.
have_peaks = false;
for i = 1:n
    have_peaks = have_peaks || ~isempty(R(i).peaks_v);
end
if have_peaks
    figure('Position', [100 100 300 * ncol 280 * nrow]);
    for i = 1:n
        subplot(nrow, ncol, i);
        plot_block(R(i), SHOW_S);
    end
end

%% What is left
todo = {};
if ~have_peaks
    todo{end + 1} = 'write cycle_peaks (no peaks yet)';
end
if ~any(isfinite(sds))
    todo{end + 1} = 'write summarize (no mean or SD for any size yet)';
end
if ~isfinite(fit.k) || ~all(isfinite(fit.k_ci))
    todo{end + 1} = 'write fit_lines (no lines or intervals yet)';
end
if ng < 4
    todo{end + 1} = sprintf('record at least four sizes of movement (this file has %d)', ng);
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf(['All three parts written. On the sample file k should come out between about 0.065 and 0.08 ', ...
        '(95%% interval from about 0.05 to 0.09), with ', ...
        'zero inside the interval for the intercept (the sample is read when %s is not in the ', ...
        'folder). Then run your code on your own recordings.\n'], DATA_FILE);
end
