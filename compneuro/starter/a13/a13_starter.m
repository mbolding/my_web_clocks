%% A13 starter: a harness that joins the four layers of the class system
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for: A13 asks whether the parts, inputs, core and output, put
% together, make a system that behaves reliably. Dr. Bolding assigns
% each student one layer at the start of Module 5, built from the
% student's own work in that module; a layer with no student keeps its
% stand-in. This file is the frame they plug
% into: one function per layer, each with a simple stand-in so the whole
% system already runs end to end, a stimulus in and a reach out. You
% replace the stand-in for your layer with your own model and keep its
% interface.
%
% The layers and the functions that stand in for them (each in its own .m
% file in this folder):
%   parts   (Module 1, A1 to A3)   parts_layer
%   inputs  (Module 2, A4 to A6)   sensory_input
%   core    (Module 3, A7 to A9)   decide_standin, and learn for the outcome
%   output  (Module 4, A10 to A12) plan_movement and move_arm
%
% The interfaces (one possible set, the table on the A13 page). Times are
% in seconds from stimulus onset unless a field says otherwise; positions
% in cm. Vectors are rows.
%   parts -> inputs:  parts = parts_layer(P, seed), a struct with
%       p_fail    release failure probability of the sensory synapses, one
%                 number from 0 to 1
%       jitter_s  standard deviation of spike timing jitter, s
%   inputs -> core:   sens = sensory_input(stim_deg, parts, P, seed), with
%       t         start of each bin, s, 1 x n_bins, bins of P.BIN = 50 ms
%       bin       the bin width, s
%       est       the population's estimate of the stimulus in each bin, deg
%       var       the variance of that estimate, deg^2, 1 x n_bins
%                 (in a bin with no spikes this stand-in gives var 0, as if
%                 it were certain: an edge to agree on in your contract)
%       counts    spike counts, n_neurons x n_bins
%       pool      each neuron's preferred side, +1 or -1, 1 x n_neurons
%                 (only plot_timeline uses it, to order the rows)
%   core -> output:   dec = decide_standin(sens, core, P, seed), with
%       choice    +1 (right target) or -1 (left)
%       t_dec     decision time, s
%       target_cm the chosen target, +10 or -10 cm
%       reached   true if a bound was reached, false if time ran out
%       t_x, x    the decision variable and its times, one value per 0.1 ms
%   inside output:    plan = plan_movement(dec, P, seed), with
%       t_start   when the movement starts, s (t_dec + T0)
%       aim_cm    where the plan aims: the target plus the planning error, cm
%       t         time from movement start, s, one value per 0.1 ms
%       p_aim_cm  the planned path (with the planning error), cm
%       p_ref_cm  the path to the target itself, which feedback compares to, cm
%       q_aim, dq_aim, q_ref  planned velocities (cm/s) and acceleration (cm/s^2)
%   output (and back to core): move = move_arm(plan, P, seed_muscles, seed_feedback)
%       t         time from movement start, s; p_cm the hand, cm
%       endpoint_cm  where the hand is at the end of the movement, cm
%   output -> core:   outcome, a struct with
%       correct   1 if the chosen target was the right one, 0 if not
%       hit       1 if correct and the hand ended within WIN (1 cm) of it
%       error_cm  endpoint minus the chosen target, cm (+ is to the right)
%     and core = learn(core, outcome, P) returns the core's state with its
%     expected reward V and reward prediction error rpe (A9).
%   Time bases: the spikes are made on a 1 ms grid and counted into 50 ms
%   bins; the decision and the arm step every 0.1 ms. Converting at a
%   boundary uses spike_bin_counts (to a coarser step) and hold_values (to
%   a finer one).
%
% What it gives you:
%   - a13_params: the parameters, in the struct P (seed, stimuli, every
%     stage's numbers, and P.NOISE, a switch per noise source: parts,
%     sensors, decision, plan, muscles, feedback; the parts stand-in draws
%     no random numbers, so its switch is for a parts layer that does);
%   - the stand-ins, each a few lines built from the earlier starters:
%       parts_layer: a fixed failure rate (0.3) and jitter (2 ms), guesses;
%       sensory_input: two pools of 20 neurons whose rates rise or fall
%         with the stimulus (20 spikes/s at 0, 0.5 spikes/s per degree),
%         spikes on a 1 ms grid, jittered, thinned by release failures,
%         counted in 50 ms bins and read by a plain difference of pool
%         averages (A6);
%       decide_standin: a drift-diffusion decision (A7), x from a/2 to
%         0 or a, with the drift KAPPA x est held through each 50 ms bin;
%       learn: a Rescorla-Wagner update of the expected reward (A9);
%       plan_movement: a minimum-jerk reach (A10 to A12) aimed with a
%         planning error of 0.5 cm;
%       move_arm: the A12 hand, 1.2 kg moved by a 1 kg model of itself,
%         with signal-dependent muscle noise held for 10 ms and delayed
%         (100 ms), noisy feedback on position and velocity;
%   - run_system, which runs one trial through all of them, each noise
%     source seeding the generator with its own seed from stage_seeds (so
%     any source can be frozen by giving it the same seed on every run);
%   - check_boundary, which checks a value crossing a boundary against the
%     interfaces above;
%   - save_boundaries, load_boundaries and boundary_from_file, to pass a
%     run's values to your neighbors as a .mat file (saved with -v7, so
%     either language reads either file): yours is saved as a13_my_run.mat,
%     and your neighbor's goes beside it as a13_neighbor_run.mat;
%   - plot_timeline, one trial with every stage on a shared time axis;
%   - spike_bin_counts, hold_values and min_jerk;
%   - five checks: every boundary of a run, the system with all noise off
%     (right choice and on target every time), a run repeated with the same
%     seeds (identical), a new seed for one stage at a time (the run must
%     change), and evidence that starts late (no decision before it).
%
% What is left for you (the minimum): your layer, connected to its
% neighbors. TODO 1: set MY_LAYER. TODO 2: write your layer from your own
% Module work as functions (their own .m files) with the same inputs and
% outputs as the stand-ins, and put them in LAYERS. TODO 3: test_my_layer.m,
% which feeds your layer a saved output of its real neighbor (their
% a13_my_run.mat, saved here as a13_neighbor_run.mat) and checks what
% comes back. Then run the whole file again: the one run end to end,
% the checks and the timeline now go through your layer. Write the
% contract for your boundaries in your README. The noise budget (the
% stretch) is yours too; the seeds and switches make it possible, but
% nothing here does it.
%
% How to run it: in MATLAB on Cheaha (or in GNU Octave), open this file
% with the folder that holds it as the current folder, and run it section
% by section (each section begins with %%), or all at once. It takes a
% few seconds. It writes one file, a13_my_run.mat, in the current folder
% (set SAVE_RUN = false to stop that), and reads a13_neighbor_run.mat if it
% is there.
% One call of run_system takes a tenth of a second or more in GNU Octave,
% nearly all of it in move_arm's 5000 steps, so when you need thousands of
% choices and not the reach, call the parts, inputs and decide stages alone.
%
% Data: none. Everything is simulated. No toolboxes needed.
% A Python version, a13_starter.py, does the same thing with the same
% names; its random numbers differ. Each stage calls rng(seed) before it
% draws; in Python each makes its own generator from its seed.

%% Parameters (see a13_params.m)
P = a13_params();
STAGES = {'parts', 'sensors', 'decision', 'plan', 'muscles', 'feedback'};
SAVE_RUN = true;
MY_RUN_FILE = 'a13_my_run.mat';              % this run, for your neighbors
NEIGHBOR_FILE = 'a13_neighbor_run.mat';      % your neighbor's run, for TODO 3

% Which function plays each part. Replace the ones for your layer (TODO 2).
LAYERS.parts = @parts_layer;
LAYERS.inputs = @sensory_input;
LAYERS.decide = @decide_standin;
LAYERS.learn = @learn;
LAYERS.plan = @plan_movement;
LAYERS.move = @move_arm;

%% TODO 1: your layer
MY_LAYER = '';   % TODO 1: 'parts', 'inputs', 'core' or 'output', as Dr. Bolding assigned

%% TODO 2: put your layer in
% Write your layer from your own Module work as functions, each in its own
% .m file in this folder, with the same inputs and outputs as the stand-ins
% (read the interfaces at the top), and put them in LAYERS, for example
%   my_sensory_input.m:  function sens = my_sensory_input(stim_deg, parts, P, seed)
%   LAYERS.inputs = @my_sensory_input;
% parts: LAYERS.parts; inputs: LAYERS.inputs; core: LAYERS.decide and
% LAYERS.learn; output: LAYERS.plan and LAYERS.move. Start every random
% draw in your layer from rng(seed) with the seed it is given, keep its
% noise behind its switch in P.NOISE, and convert time bases at your
% boundaries with spike_bin_counts and hold_values. Add any parameters to
% a13_params.m. Leave the other stand-ins in place until your neighbors'
% code replaces them.
% Copy only the functions your layer needs from your earlier folders, and
% give each a new name (my_...): other starters have files with the same
% names as each other but different inputs (bin_counts.m in A7, decide.m in
% A12, plot_raster.m, plot_trial.m), and a copy can replace a helper here.
% For the same reason, do not add the other starter folders to the path.

%% Check the harness
core.V = P.V0;
core.rpe = 0;
seeds = stage_seeds(1, P);

% One run end to end, at the hard stimulus, with every boundary checked.
trial = run_system(P.STIM_HARD, seeds, core, P, LAYERS);
ok = [check_boundary('parts->inputs', trial.parts, P), ...
      check_boundary('inputs->core', trial.sens, P), ...
      check_boundary('core->output', trial.dec, P), ...
      check_boundary('output->core', trial.outcome, P)];
if all(ok)
    fprintf('Boundaries of one run: all as the interfaces say\n');
else
    fprintf('Boundaries of one run: PROBLEMS above\n');
end
o = trial.outcome;
if o.hit
    word = 'hit';
elseif o.correct
    word = 'missed';
else
    word = 'wrong target';
end
fprintf('One run, stimulus %+.1f deg: choice %+d at %.3f s, endpoint %.2f cm, %s, RPE %+.2f\n', ...
        trial.stim_deg, trial.dec.choice, trial.dec.t_dec, trial.move.endpoint_cm, word, trial.core.rpe);

% All noise off: the right target, on target, every time.
P_quiet = P;
fn = fieldnames(P.NOISE);
for k = 1:numel(fn)
    P_quiet.NOISE.(fn{k}) = 0;
end
quiet_ok = true;
quiet_same = true;
for stim = [P.STIM_HARD, P.STIM_EASY, -P.STIM_HARD]
    tq = run_system(stim, seeds, core, P_quiet, LAYERS);
    quiet_ok = quiet_ok && tq.outcome.hit == 1;
    % Other seeds must change nothing once every noise switch is off.
    tr = run_system(stim, stage_seeds(2, P), core, P_quiet, LAYERS);
    quiet_same = quiet_same && isequaln(tr.dec.t_dec, tq.dec.t_dec) && ...
        isequaln(tr.move.endpoint_cm, tq.move.endpoint_cm);
    if tq.outcome.hit
        word = 'right target, on it';
    else
        word = 'WRONG: look at your noise switch, units and signs';
    end
    fprintf('Noise off, stimulus %+5.1f deg: choice %+d at %.3f s, endpoint %+.2f cm (%s)\n', ...
            stim, tq.dec.choice, tq.dec.t_dec, tq.move.endpoint_cm, word);
end
if quiet_same
    fprintf('Noise off, other seeds, same run: yes\n');
else
    fprintf('Noise off, other seeds, same run: NO: a stage is still noisy with its switch in P.NOISE at 0\n');
end

% The same seeds twice: identical runs (so each stage can be frozen).
again = run_system(P.STIM_HARD, seeds, core, P, LAYERS);
same = again.dec.t_dec == trial.dec.t_dec && again.move.endpoint_cm == trial.move.endpoint_cm ...
       && isequal(again.sens.counts, trial.sens.counts);
if same
    fprintf('Same seeds, same run: yes\n');
else
    fprintf('Same seeds, same run: NO: a stage is using a random state it was not given\n');
end

% A new seed for one stage at a time must change the run. (parts is left out:
% its stand-in draws no random numbers.)
other = stage_seeds(2, P);
ignored = {};
for stage = {'sensors', 'decision', 'plan', 'muscles', 'feedback'}
    s2 = seeds;
    s2.(stage{1}) = other.(stage{1});
    t2 = run_system(P.STIM_HARD, s2, core, P, LAYERS);
    if isequal(t2.sens.counts, trial.sens.counts) && isequal(t2.dec.x, trial.dec.x) ...
            && t2.move.endpoint_cm == trial.move.endpoint_cm
        ignored{end + 1} = stage{1};
    end
end
if isempty(ignored)
    fprintf('A new seed gives new noise: yes\n');
else
    fprintf('A new seed gives new noise: NO for %s: it ignores its seed, unless you left its noise out on purpose\n', ...
            strjoin(ignored, ', '));
end

% Evidence that arrives late: no signal for 0.5 s, then the easy stimulus.
tq = run_system(P.STIM_EASY, seeds, core, P_quiet, LAYERS);
late = tq.sens;
late.est(late.t < 0.5 - 1e-9) = 0;
d_late = LAYERS.decide(late, core, P_quiet, seeds.decision);
late_ok = d_late.t_dec >= 0.5;
if late_ok
    word = 'after it, as it should be';
else
    word = 'WRONG: before the evidence, look at your noise switch and your time base';
end
fprintf('Evidence starting at 0.5 s: decision at %.3f s (%s)\n', d_late.t_dec, word);

if SAVE_RUN
    save_boundaries(trial, MY_RUN_FILE);
    fprintf('Saved this run for your neighbors: %s (they save it as %s)\n', MY_RUN_FILE, NEIGHBOR_FILE);
end

%% The timeline of the run
figure(1);
clf;
plot_timeline(trial, P);
if isempty(MY_LAYER)
    who_ = 'all four layers';
else
    who_ = ['all but the ', MY_LAYER, ' layer'];
end
subplot(4, 1, 1);
title(sprintf('One trial through the class system (stand-ins: %s); sensor counts per %d ms bin', ...
              who_, round(1000 * P.BIN)));

%% What is left
todo = {};
if isempty(MY_LAYER)
    todo{end + 1} = 'set MY_LAYER and put your layer in LAYERS (TODO 1 and 2)';
else
    fields = struct('parts', {{'parts'}}, 'inputs', {{'inputs'}}, 'core', {{'decide', 'learn'}}, 'output', {{'plan', 'move'}});
    mine = fields.(MY_LAYER);
    standins = {'parts_layer', 'sensory_input', 'decide_standin', 'learn', 'plan_movement', 'move_arm'};
    still = true;
    for k = 1:numel(mine)
        still = still && any(strcmp(strrep(func2str(LAYERS.(mine{k})), '@', ''), standins));
    end
    if still
        todo{end + 1} = 'put your own functions in LAYERS (TODO 2): your layer is still the stand-in';
    end
end
if ~(all(ok) && quiet_ok && quiet_same && same && late_ok)
    todo{end + 1} = 'fix the checks marked PROBLEMS, WRONG or NO above';
end
% The parts layer has no neighbor feeding it, so its test needs no file.
if exist(NEIGHBOR_FILE, 'file') || strcmp(MY_LAYER, 'parts')
    passed = test_my_layer(NEIGHBOR_FILE, P, LAYERS);
else
    passed = [];
    todo{end + 1} = sprintf('copy your neighbor''s %s from their folder in the class repository (or, until there is one, the one the untouched starter saves) and put it here as %s', ...
                            MY_RUN_FILE, NEIGHBOR_FILE);
end
if isempty(passed)
    todo{end + 1} = 'write test_my_layer.m and run it on your neighbor''s saved run (TODO 3)';
elseif ~passed
    todo{end + 1} = 'make your layer pass test_my_layer';
end
if ~isempty(todo)
    fprintf('Still to do: %s; then run the file again and write the contract in your README.\n', ...
            strjoin(todo, '; '));
else
    fprintf('Your layer is in and passes its test: this run went end to end through it.\n');
end
