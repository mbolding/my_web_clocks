%% A7 starter: your own reaction times and a drift-diffusion model
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   Can one simple model explain both how fast and how accurately you decide?
%   The drift-diffusion model on the background page adds up noisy evidence,
%   dx = v dt + s dW, from a/2 until it reaches the correct bound a or the
%   error bound 0, then adds a non-decision time T_er. You fit it to your own
%   reaction times and accuracy at two or more levels of difficulty, with one
%   bound and one non-decision time shared by the levels and one drift per
%   level, and lay the fitted model over your reaction-time distributions.
%
% What it gives you (each a function file in this folder)
%   - load_rt: reads the CSV that the A7 task page saves (one row per trial:
%     block, instruction, level, stim_side, response, correct, rt_ms) and
%     drops the practice block.
%   - clean_trials: drops trials with no response and reaction times outside
%     RT_MIN to RT_MAX, and says how many went.
%   - summarize_rt: accuracy, the mean and variance of the correct reaction
%     times and the mean error reaction time for every instruction and level,
%     printed as a table. These are the numbers EZ needs.
%   - The model: ddm_pc and ddm_tdec (the page's closed forms for the
%     probability correct and the mean decision time) and simulate_ddm (the
%     Euler simulation from "Building it", many trials at once), with a check
%     against the page's worked numbers.
%   - Helpers for the fit: rt_quantiles (quantiles with no toolbox) and
%     bin_counts (counts in bins).
%   - Plots: plot_summary (accuracy and mean reaction time against level for
%     each instruction) and plot_rt_distributions (each condition's
%     reaction times, correct up, errors down, as proportions of all trials,
%     with a model drawn over them). Until your fit works the model drawn is
%     the page's starting values, labeled as not fitted.
%
% What is left for you (the minimum)
%   1. ez_diffusion.m: the EZ estimates of v, a and T_er from one condition's
%      accuracy and correct reaction times. Until you write it, it returns
%      NaN.
%   2. fit_ddm.m: the quantile (chi-square) fit of the whole distributions,
%      with a and T_er shared across levels and one drift per level, started
%      from your EZ estimates. Until you write it, it returns NaN and the
%      plots show the starting values instead.
%   Then judge the fit: does one drift per level, with a shared bound and
%   non-decision time, capture both your speed and your accuracy?
%   For the stretch, run the task with speed and accuracy blocks; the script
%   already fits each instruction separately, so compare the parameters.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: open this file and run it section by section
%   (sections start with "%%"), or type a7_starter at the prompt in this
%   folder. It needs no toolboxes. As given it runs in under half a minute;
%   your fit decides how long it takes after (a simulated fit evaluates the
%   model hundreds of times, so try a coarser DT_FIT first). With these
%   settings a working fit can take a few minutes, which is normal, and
%   parameter recovery repeats it for every simulated data set.
%
% Data it expects (in this folder)
%   - a7_rt.csv: your own trials, saved by the A7 task page (tasks/a7.html on
%     the course site). Change DATA_FILE if you saved it under another name.
%   - a7_sample_rt.csv: 416 trials (16 practice, 400 main) from a simulated
%     observer that is exactly the drift-diffusion model, used when your own
%     file is not there, so the script runs before you collect data. It has
%     the task's stretch design: two levels (54% and 60% of the dots on the
%     correct side, mixed at random), 100 trials per level under speed
%     instructions and 100 under accuracy instructions, in alternating blocks
%     of 40. The true values are v = 0.10 (level 54) and 0.25 (level 60) per
%     s under both instructions; a = 0.08 and T_er = 0.30 s for speed; a =
%     0.16 and T_er = 0.35 s for accuracy; s = 0.1. About 1.5% of trials are
%     fast guesses (100 to 200 ms, a coin flip) and 1% are lapses (1 to 2.5 s
%     added), as in real data, so you can test your cutoffs and your fit
%     against known values. Expect close, not exact: the lapses that RT_MAX
%     keeps throw the EZ estimates off, and with 100 trials per level the
%     fitted bound is uncertain by up to about 0.01 and a drift by more: a
%     correct fit can put the easy drift under speed instructions 0.05 or
%     more from its true value, because it rests on a handful of errors.
%     Report results from your own data.
%   Columns: block (0 is practice), instruction (neutral, speed or accuracy),
%   level (percent of the dots on the correct side), stim_side and response
%   (left or right; response is none if you did not answer in time), correct
%   (1 or 0) and rt_ms (from the frame the dots appeared to your key press or
%   tap, NaN with no response).

%% Settings
DATA_FILE = 'a7_rt.csv';            % your own run, from the task page
SAMPLE_FILE = 'a7_sample_rt.csv';   % the simulated observer, used if DATA_FILE is missing
KEEP_PRACTICE = false;              % the practice block (block 0) is dropped unless true

RT_MIN = 0.20;      % s, faster than this is a guess (decide before you fit, and report it)
RT_MAX = 3.0;       % s, slower than this is a lapse
S = 0.1;            % noise, fixed by convention (Ratcliff's scaling, time in seconds)
DT = 1e-4;          % s, Euler step for the plots and checks, as on the page
DT_FIT = 1e-3;      % s, a coarser step you may use inside the fit (then check with DT)
N_SIM = 10000;      % simulated trials per condition for the model lines
SEED = 1;           % for every simulation, so runs repeat

% The page's starting values, used for the model lines until your fit works.
% The drifts follow the page (0.10 at 54%, 0.25 at 60%): v = 2.5 (p - 0.5).
A_START = 0.12;
TER_START = 0.35;
v_start = @(level) max(0.02, 2.5 * (level / 100 - 0.5));

%% Load the trials (given)
data_path = DATA_FILE;
if ~exist(data_path, 'file')
    data_path = SAMPLE_FILE;
    fprintf('%s not found, so using the simulated observer in %s.\n', DATA_FILE, SAMPLE_FILE);
end
if ~exist(data_path, 'file')
    error('Neither %s nor %s is here. Put one in this folder.', DATA_FILE, SAMPLE_FILE);
end
T = load_rt(data_path, KEEP_PRACTICE);
fprintf('Loaded %d trials from %s.\n', numel(T.block), data_path);
keep = clean_trials(T, RT_MIN, RT_MAX);

% The instructions in the file, in a fixed order, and the levels, hardest first.
instructions = {};
order = {'neutral', 'speed', 'accuracy'};
for k = 1:numel(order)
    if any(strcmp(T.instruction, order{k}))
        instructions{end + 1} = order{k}; %#ok<SAGROW>
    end
end
others = setdiff(unique(T.instruction), order);
for k = 1:numel(others)
    instructions{end + 1} = others{k}; %#ok<SAGROW>
end
levels = unique(T.level)';

%% Summarize accuracy and reaction time by level (given)
G = summarize_rt(T, keep, instructions, levels);
fprintf('Reaction times in seconds. EZ uses %% correct, mean RT and the variance (sd squared) of correct RTs.\n');

%% The drift-diffusion model (given)
% Check the simulation against the page's numbers: a = 0.12, T_er = 0.35 s,
% drift 0.25 gives 95% correct and a mean RT near 0.57 s; drift 0.1 gives 77%
% and about 0.67 s.
for v = [0.25 0.10]
    rng(SEED);
    [rt, ok] = simulate_ddm(v, 0.12, 0.35, N_SIM, S, DT);
    fprintf('Check, v = %.2f: simulated %.1f%% correct, mean RT %.3f s; formulas %.1f%%, %.3f s.\n', ...
        v, 100 * mean(ok), mean(rt(~isnan(rt))), 100 * ddm_pc(v, 0.12, S), ddm_tdec(v, 0.12, S) + 0.35);
end

%% Plot accuracy and mean reaction time by level (given)
figure('Name', 'Your accuracy and speed by level');
plot_summary(G, instructions, levels);

%% EZ: a quick estimate for each condition (TODO, the minimum: write ez_diffusion.m)
EZ = NaN(numel(G), 3);
for k = 1:numel(G)
    [EZ(k, 1), EZ(k, 2), EZ(k, 3)] = ez_diffusion(G(k).pc, G(k).vrt, G(k).mrt, G(k).n, S);
    fprintf('EZ, %s, level %g: v = %.3f per s, a = %.3f, T_er = %.3f s\n', G(k).ins, G(k).level, EZ(k, 1), EZ(k, 2), EZ(k, 3));
end

%% Fit the whole distributions (TODO, the minimum: write fit_ddm.m)
P = struct('ins', {}, 'v', {}, 'a', {}, 'ter', {});
FITS = struct('ins', {}, 'v', {}, 'a', {}, 'ter', {}, 'chi2', {});
labels = cell(1, numel(instructions));
for i = 1:numel(instructions)
    sel = find(strcmp({G.ins}, instructions{i}));
    conds = G(sel);
    ez_i = EZ(sel, :);
    if all(isfinite(ez_i(:)))
        start = struct('v', ez_i(:, 1)', 'a', mean(ez_i(:, 2)), 'ter', mean(ez_i(:, 3)));
    else
        start = struct('v', arrayfun(v_start, [conds.level]), 'a', A_START, 'ter', TER_START);
    end
    fit = fit_ddm(conds, start, SEED, S, DT_FIT);
    FITS(i) = struct('ins', instructions{i}, 'v', fit.v, 'a', fit.a, 'ter', fit.ter, 'chi2', fit.chi2);
    full_v = NaN(1, numel(levels));
    for k = 1:numel(sel)
        full_v(levels == conds(k).level) = fit.v(k);
    end
    if all(isfinite(fit.v)) && isfinite(fit.a) && isfinite(fit.ter)
        P(i) = struct('ins', instructions{i}, 'v', full_v, 'a', fit.a, 'ter', fit.ter);
        labels{i} = 'model, fitted';
        fprintf('Fit, %s: v = %s per s; a = %.3f; T_er = %.3f s; chi2 = %.1f\n', instructions{i}, ...
            mat2str(fit.v, 3), fit.a, fit.ter, fit.chi2);
    else
        P(i) = struct('ins', instructions{i}, 'v', arrayfun(v_start, levels), 'a', A_START, 'ter', TER_START);
        labels{i} = 'starting values, not fitted';
    end
end

%% Your distributions with the model laid over them (given; this is the plot to show)
all_rt = [];
for k = 1:numel(G)
    all_rt = [all_rt; G(k).rt_c; G(k).rt_e]; %#ok<AGROW>
end
srt = sort(all_rt);
top = srt(max(1, round(0.995 * numel(srt))));
edges = (floor(min(all_rt) * 20) / 20):0.05:(top + 0.05);
figure('Name', 'Reaction-time distributions: correct up, errors down; lines are the model');
plot_rt_distributions(G, instructions, levels, P, labels, edges, N_SIM, SEED);

figure('Name', 'Data (filled) and model (open)');
plot_summary(G, instructions, levels, P);

%% Speed against accuracy (the stretch)
% With speed and accuracy blocks in the file, each instruction was fitted on
% its own above. Compare the parameters: which moved, and by more than your
% parameter recovery says is noise? (Fit simulated data with known values and
% as many trials as yours to find out how much they scatter.)
if numel(instructions) > 1 && all(isfinite([FITS.a]))
    for i = 1:numel(FITS)
        fprintf('%9s: a = %.3f, T_er = %.3f s, v = %s\n', FITS(i).ins, FITS(i).a, FITS(i).ter, mat2str(FITS(i).v, 3));
    end
end

%% What still needs doing
todo = {};
if ~all(isfinite(EZ(:)))
    todo{end + 1} = 'ez_diffusion.m (EZ estimates)';
end
if ~all(isfinite([FITS.a]))
    todo{end + 1} = 'fit_ddm.m (the quantile fit; the plots show the starting values, not a fit)';
end
if ~isempty(todo)
    fprintf('Still to do: %s.\n', strjoin(todo, '; '));
else
    fprintf('Everything runs. Now check the fit: see where the model misses your data. For the stretch, add parameter recovery.\n');
end
