# %%
# A13 starter: a harness that joins the four layers of the class system
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for: A13 asks whether the parts, inputs, core and output,
# put together, make a system that behaves reliably. Dr. Bolding
# assigns each student one layer at the start of Module 5, built from the
# student's own work in that module; a layer with no student keeps its
# stand-in. This file is the frame they plug into:
# one function per layer, each with a simple stand-in so the whole system
# already runs end to end, a stimulus in and a reach out. You replace the
# stand-in for your layer with your own model and keep its interface.
#
# The layers and the functions that stand in for them:
#   parts   (Module 1, A1 to A3)  parts_layer
#   inputs  (Module 2, A4 to A6)  sensory_input
#   core    (Module 3, A7 to A9)  decide_standin, and learn for the outcome
#   output  (Module 4, A10 to A12) plan_movement and move_arm
#
# The interfaces (one possible set, the table on the A13 page). Times are in
# seconds from stimulus onset unless a field says otherwise; positions in cm.
#   parts -> inputs:  parts = parts_layer(P, seed), a dict with
#       p_fail    release failure probability of the sensory synapses, one
#                 number from 0 to 1
#       jitter_s  standard deviation of spike timing jitter, s
#   inputs -> core:   sens = sensory_input(stim_deg, parts, P, seed), a dict with
#       t         start of each bin, s, shape (n_bins,), bins of P['BIN'] = 50 ms
#       bin       the bin width, s
#       est       the population's estimate of the stimulus in each bin, deg
#       var       the variance of that estimate, deg^2, shape (n_bins,)
#                 (in a bin with no spikes this stand-in gives var 0, as if
#                 it were certain: an edge to agree on in your contract)
#       counts    spike counts, shape (n_neurons, n_bins)
#       pool      each neuron's preferred side, +1 or -1, shape (n_neurons,)
#                 (only plot_timeline uses it, to order the rows)
#   core -> output:   dec = decide_standin(sens, core, P, seed), a dict with
#       choice    +1 (right target) or -1 (left)
#       t_dec     decision time, s
#       target_cm the chosen target, +10 or -10 cm
#       reached   True if a bound was reached, False if time ran out
#       t_x, x    the decision variable and its times, one value per 0.1 ms
#   inside output:    plan = plan_movement(dec, P, seed), a dict with
#       t_start   when the movement starts, s (t_dec + T0)
#       aim_cm    where the plan aims: the target plus the planning error, cm
#       t         time from movement start, s, one value per 0.1 ms
#       p_aim_cm  the planned path (with the planning error), cm
#       p_ref_cm  the path to the target itself, which feedback compares to, cm
#       q_aim, dq_aim, q_ref  planned velocities (cm/s) and acceleration (cm/s^2)
#   output (and back to core): move = move_arm(plan, P, seed_muscles, seed_feedback)
#       t         time from movement start, s; p_cm the hand, cm
#       endpoint_cm  where the hand is at the end of the movement, cm
#   output -> core:   outcome, a dict with
#       correct   1 if the chosen target was the right one, 0 if not
#       hit       1 if correct and the hand ended within WIN (1 cm) of it
#       error_cm  endpoint minus the chosen target, cm (+ is to the right)
#     and core = learn(core, outcome, P) returns the core's state with its
#     expected reward V and reward prediction error rpe (A9).
#   Time bases: the spikes are made on a 1 ms grid and counted into 50 ms
#   bins; the decision and the arm step every 0.1 ms. Converting at a
#   boundary uses spike_bin_counts (to a coarser step) and hold_values (to
#   a finer one).
#
# What it gives you:
#   - the parameters, in the dict P (seed, stimuli, every stage's numbers,
#     and P['NOISE'], a switch per noise source: parts, sensors, decision,
#     plan, muscles, feedback; the parts stand-in draws no random numbers,
#     so its switch is for a parts layer that does);
#   - the stand-ins, each a few lines built from the earlier starters:
#       parts_layer: a fixed failure rate (0.3) and jitter (2 ms), guesses;
#       sensory_input: two pools of 20 neurons whose rates rise or fall with
#         the stimulus (20 spikes/s at 0, 0.5 spikes/s per degree), spikes
#         on a 1 ms grid, jittered, thinned by release failures, counted in
#         50 ms bins and read by a plain difference of pool averages (A6);
#       decide_standin: a drift-diffusion decision (A7), x from a/2 to
#         0 or a, with the drift KAPPA x est held through each 50 ms bin;
#       learn: a Rescorla-Wagner update of the expected reward (A9);
#       plan_movement: a minimum-jerk reach (A10 to A12) aimed with a
#         planning error of 0.5 cm;
#       move_arm: the A12 hand, 1.2 kg moved by a 1 kg model of itself,
#         with signal-dependent muscle noise held for 10 ms and delayed
#         (100 ms), noisy feedback on position and velocity;
#   - run_system, which runs one trial through all of them, with one random
#     generator per noise source, seeded from stage_seeds (so any source
#     can be frozen by giving it the same seed on every run);
#   - check_boundary, which checks a value crossing a boundary against the
#     interfaces above;
#   - save_boundaries, load_boundaries and boundary_from_file, to pass a
#     run's values to your neighbors as a .mat file (saved with -v7 in
#     MATLAB, so either language reads either file): yours is saved as
#     a13_my_run.mat, and your neighbor's goes beside it as
#     a13_neighbor_run.mat;
#   - plot_timeline, one trial with every stage on a shared time axis;
#   - five checks: every boundary of a run, the system with all noise off
#     (right choice and on target every time), a run repeated with the same
#     seeds (identical), a new seed for one stage at a time (the run must
#     change), and evidence that starts late (no decision before it).
#
# What is left for you (the minimum): your layer, connected to its
# neighbors. TODO 1: set MY_LAYER. TODO 2: write your layer from your own
# Module work as functions with the same inputs and outputs as the
# stand-ins, and put them in LAYERS. TODO 3: test_my_layer, which feeds
# your layer a saved output of its real neighbor (their a13_my_run.mat,
# saved here as a13_neighbor_run.mat) and checks what comes back. Then run the whole file again: the one run end to end, the checks
# and the timeline now go through your layer. Write the contract for your
# boundaries in your README. The noise budget (the stretch) is yours too;
# the seeds and switches make it possible, but nothing here does it.
#
# How to run it: in Jupyter on Cheaha, put this file beside your notebook
# and run  %run a13_starter.py , or open it and run it cell by cell (each
# cell begins "# %%"). From a terminal: python3 a13_starter.py
# It takes a few seconds. It writes one file, a13_my_run.mat, in the
# folder you run it from (set SAVE_RUN = False to stop that), and reads
# a13_neighbor_run.mat if it is there.
#
# Data: none. Everything is simulated. Needs numpy, scipy and matplotlib.
# A MATLAB version, a13_starter.m, does the same thing with the same names
# (each function in its own .m file); its random numbers differ.

# %% Setup
import os
import numpy as np
import matplotlib.pyplot as plt
from scipy.io import savemat, loadmat

# %% Parameters
P = {
    'SEED': 20270415,     # seed for every generator, so a run can be repeated
    'STIM_HARD': 2.0,     # stimulus, deg from the boundary (+ means the right target is correct)
    'STIM_EASY': 10.0,
    # parts
    'P_FAIL': 0.3,        # release failure probability (A3), a guess until the parts layer is in
    'JITTER': 0.002,      # spike timing jitter, s (A1, A2), a guess too
    # inputs
    'N_POOL': 20,         # neurons in each of the two pools
    'R0': 20.0,           # rate at stimulus 0, spikes/s
    'R_GAIN': 0.5,        # change in rate per degree, spikes/s per deg (+ for the right pool, - for the left)
    'DT_SPIKE': 1e-3,     # grid the spikes are made on, s
    'BIN': 0.05,          # counting bin, s (as in the A11 decoder)
    'T_STIM': 2.0,        # how long the stimulus and the sensory response last, s
    # core
    'DT': 1e-4,           # step of the decision and the arm, s (0.1 ms, as in A7 and A12)
    'KAPPA': 0.06,        # drift per degree of estimated stimulus, per s
    'S': 0.1,             # decision noise, as in A7
    'A_BOUND': 0.2,       # bound a; x starts at a/2
    'ALPHA': 0.2,         # learning rate for the expected reward (A9)
    'V0': 0.5,            # starting expected reward
    # output
    'T0': 0.2,            # latency from the decision to the start of the movement, s
    'T_MOVE': 0.5,        # movement duration, s
    'TARGET': 10.0,       # targets at +-TARGET, cm
    'WIN': 1.0,           # half-width of a target, cm
    'PLAN_SD': 0.5,       # planning (aiming) error, cm
    'M_REAL': 1.2,        # real mass of the hand, kg
    'M_HAT': 1.0,         # the brain's estimate of the mass, kg
    'B': 5.0,             # damping, real and estimated, N s/m
    'K_NOISE': 0.2,       # signal-dependent muscle noise k
    'PIECE': 0.01,        # muscle noise held for PIECE s
    'KP': 30.0,           # feedback gain on position, N/m (A12's 100 and 10 overshoot by about 8 mm here)
    'KD': 5.0,            # feedback gain on velocity, N s/m
    'TAU': 0.1,           # sensory delay of the feedback, s
    'SIG_Y': 0.1,         # feedback sensor noise on position, cm
    'SIG_Q': 1.0,         # feedback sensor noise on velocity, cm/s
    'SENSE_PIECE': 0.005, # feedback sensor noise held for SENSE_PIECE s
    # one switch per noise source: 1 on, 0 off
    'NOISE': {'parts': 1, 'sensors': 1, 'decision': 1, 'plan': 1, 'muscles': 1, 'feedback': 1},
}
STAGES = ['parts', 'sensors', 'decision', 'plan', 'muscles', 'feedback']
SAVE_RUN = True
MY_RUN_FILE = 'a13_my_run.mat'              # this run, for your neighbors
NEIGHBOR_FILE = 'a13_neighbor_run.mat'      # your neighbor's run, for TODO 3


# %% Seeds: one generator per noise source
def stage_seeds(run, P):
    """Seeds for run number `run`, one per stage in STAGES, as a dict.
    Different runs get independent seeds; the same run number gives the same
    seeds. To freeze a stage, give it the seeds of one fixed run on every
    run. Each stage makes its own generator: np.random.default_rng(seed)."""
    kids = np.random.SeedSequence([P['SEED'], run]).spawn(len(STAGES))
    return dict(zip(STAGES, kids))


# %% Time-base helpers
def spike_bin_counts(neuron, times, n_neurons, bin_w, n_bins):
    """Count events into bins: neuron[i] fired at times[i] (s). Returns an
    array (n_neurons, n_bins) of counts in bins [k bin_w, (k+1) bin_w).
    Events outside 0 to n_bins bin_w are dropped. (Not the bin_counts of
    A7, which takes values and edges.)"""
    k = np.floor(np.asarray(times) / bin_w).astype(int)
    ok = (k >= 0) & (k < n_bins)
    flat = np.asarray(neuron)[ok] * n_bins + k[ok]
    return np.bincount(flat, minlength=n_neurons * n_bins).reshape(n_neurons, n_bins).astype(float)


def hold_values(values, step_in, step_out, n_out):
    """Go to a finer time step by holding: values[j] covers
    [j step_in, (j+1) step_in). Returns n_out values on the grid
    0, step_out, 2 step_out, ...; past the last value the last is held."""
    j = np.floor(np.arange(n_out) * step_out / step_in + 1e-9).astype(int)
    return np.asarray(values)[np.minimum(j, len(values) - 1)]


def min_jerk(D, T, t):
    """Minimum-jerk path of signed distance D over T at times t (from the
    start of the movement): position, velocity and acceleration, in D's
    units per s and per s^2. Held at D after T."""
    f = np.clip(t / T, 0, 1)
    on = t <= T
    p = D * (10 * f ** 3 - 15 * f ** 4 + 6 * f ** 5)
    q = D / T * (30 * f ** 2 - 60 * f ** 3 + 30 * f ** 4) * on
    dq = D / T ** 2 * (60 * f - 180 * f ** 2 + 120 * f ** 3) * on
    return p, q, dq


# %% The stand-ins, one per layer
def parts_layer(P, seed):
    """STAND-IN for the parts layer (A1 to A3). Returns what the parts do to
    the sensory neurons: p_fail and jitter_s. Here they are fixed guesses;
    the parts layer measures them from the A1 to A3 models."""
    return {'p_fail': P['P_FAIL'], 'jitter_s': P['JITTER']}


def sensory_input(stim_deg, parts, P, seed):
    """STAND-IN for the inputs layer (A4 to A6). Two pools of N_POOL neurons,
    rate R0 +- R_GAIN stim_deg, spikes on a DT_SPIKE grid, each spike moved
    by jitter_s and lost with probability p_fail, counted in BIN bins, read
    by the difference of the pool averages. See the interfaces at the top."""
    rng = np.random.default_rng(seed)
    n_pool, bw = P['N_POOL'], P['BIN']
    n_bins = int(round(P['T_STIM'] / bw))
    pool = np.concatenate([np.ones(n_pool), -np.ones(n_pool)])
    rate = np.maximum(P['R0'] + pool * P['R_GAIN'] * stim_deg, 0.0)     # spikes/s
    keep = 1 - parts['p_fail']
    if P['NOISE']['sensors']:
        n_grid = int(round(P['T_STIM'] / P['DT_SPIKE']))
        fired = rng.random((2 * n_pool, n_grid)) < (rate * P['DT_SPIKE'])[:, None]
        neuron, step = np.nonzero(fired)
        times = (step + 0.5) * P['DT_SPIKE'] + parts['jitter_s'] * rng.standard_normal(len(step))
        arrived = rng.random(len(step)) >= parts['p_fail']
        counts = spike_bin_counts(neuron[arrived], times[arrived], 2 * n_pool, bw, n_bins)
    else:
        counts = np.repeat((rate * keep * bw)[:, None], n_bins, axis=1)   # the expected counts
    m_r = counts[pool > 0].mean(axis=0)
    m_l = counts[pool < 0].mean(axis=0)
    scale = 2 * P['R_GAIN'] * keep * bw                                  # counts per degree
    est = (m_r - m_l) / scale
    var = (m_r + m_l) / n_pool / scale ** 2                              # Poisson variance of est
    return {'t': np.arange(n_bins) * bw, 'bin': bw, 'est': est, 'var': var,
            'counts': counts, 'pool': pool}


def decide_standin(sens, core, P, seed):
    """STAND-IN for the core layer's decision (A7). x starts at a/2 and steps
    x += KAPPA est dt + S sqrt(dt) xi until it reaches a (right) or 0 (left),
    with est held through each bin. If no bound is reached by the end of the
    stimulus, it chooses the side x is on. (core is the state that learn
    updates; this stand-in does not use it.)"""
    rng = np.random.default_rng(seed)
    dt, a = P['DT'], P['A_BOUND']
    n = int(round(len(sens['est']) * sens['bin'] / dt))
    v = P['KAPPA'] * hold_values(sens['est'], sens['bin'], dt, n)
    noise = P['S'] * P['NOISE']['decision'] * np.sqrt(dt) * rng.standard_normal(n)
    x = a / 2 + np.concatenate([[0.0], np.cumsum(v * dt + noise)])
    out = np.flatnonzero((x >= a) | (x <= 0))
    reached = len(out) > 0
    i = out[0] if reached else n
    choice = 1 if x[i] >= a / 2 else -1
    return {'choice': choice, 't_dec': i * dt, 'target_cm': choice * P['TARGET'],
            'reached': reached, 't_x': np.arange(i + 1) * dt, 'x': x[:i + 1]}


def learn(core, outcome, P):
    """STAND-IN for the core layer's use of the outcome (A9): a reward
    prediction error, rpe = hit - V, and V += ALPHA rpe."""
    rpe = outcome['hit'] - core['V']
    return {'V': core['V'] + P['ALPHA'] * rpe, 'rpe': rpe}


def plan_movement(dec, P, seed):
    """STAND-IN for the output layer's plan (A10 to A12): a minimum-jerk
    reach to the chosen target, aimed with a planning error of PLAN_SD cm,
    starting T0 after the decision."""
    rng = np.random.default_rng(seed)
    t = np.arange(int(round(P['T_MOVE'] / P['DT'])) + 1) * P['DT']
    aim = dec['target_cm'] + P['PLAN_SD'] * P['NOISE']['plan'] * rng.standard_normal()
    p_aim, q_aim, dq_aim = min_jerk(aim, P['T_MOVE'], t)
    p_ref, q_ref, _ = min_jerk(dec['target_cm'], P['T_MOVE'], t)
    return {'t_start': dec['t_dec'] + P['T0'], 't': t, 'aim_cm': aim,
            'p_aim_cm': p_aim, 'q_aim': q_aim, 'dq_aim': dq_aim,
            'p_ref_cm': p_ref, 'q_ref': q_ref}


def move_arm(plan, P, seed_muscles, seed_feedback):
    """STAND-IN for the output layer's body (A12). The hand is a point mass,
    M_REAL dq/dt = F - B q, driven through a 1 kg model of itself:
      u = M_HAT dq_aim/dt + B q_aim + KP (p_ref - y) + KD (q_ref - yq),
    where y and yq are the hand's position and velocity TAU ago plus sensor
    noise (held SENSE_PIECE s), compared with the reference TAU ago; the
    muscle gives F = u (1 + K_NOISE xi), xi held PIECE s. Computed in SI
    units inside, cm outside. Returns t, p_cm, q (cm/s) and endpoint_cm."""
    g_m = np.random.default_rng(seed_muscles)
    g_f = np.random.default_rng(seed_feedback)
    dt, m, b = P['DT'], P['M_REAL'], P['B']
    n = len(plan['t']) - 1
    per = max(1, int(round(P['PIECE'] / dt)))
    sper = max(1, int(round(P['SENSE_PIECE'] / dt)))
    d = int(round(P['TAU'] / dt))
    xi = P['K_NOISE'] * P['NOISE']['muscles'] * g_m.standard_normal(n // per + 1)
    ey = P['SIG_Y'] / 100 * P['NOISE']['feedback'] * g_f.standard_normal(n // sper + 1)
    eq = P['SIG_Q'] / 100 * P['NOISE']['feedback'] * g_f.standard_normal(n // sper + 1)
    u_ff = P['M_HAT'] * plan['dq_aim'] / 100 + b * plan['q_aim'] / 100
    p_ref, q_ref = plan['p_ref_cm'] / 100, plan['q_ref'] / 100
    p = np.zeros(n + 1)
    q = np.zeros(n + 1)
    for i in range(n):
        u = u_ff[i]
        j = i - d
        if j >= 0:      # nothing has come back from the senses for the first TAU
            u += P['KP'] * (p_ref[j] - p[j] - ey[i // sper]) + P['KD'] * (q_ref[j] - q[j] - eq[i // sper])
        F = u * (1 + xi[i // per])
        q[i + 1] = q[i] + dt / m * (F - b * q[i])
        p[i + 1] = p[i] + dt * q[i + 1]
    return {'t': plan['t'], 'p_cm': 100 * p, 'q': 100 * q, 'endpoint_cm': 100 * p[-1]}


# Which function plays each part. Replace the ones for your layer (TODO 2).
LAYERS = {'parts': parts_layer, 'inputs': sensory_input, 'decide': decide_standin,
          'learn': learn, 'plan': plan_movement, 'move': move_arm}


# %% The harness: one trial through the whole system
def run_system(stim_deg, seeds, core, P, LAYERS):
    """One trial, stimulus to reach to outcome. seeds is a dict from
    stage_seeds (or one you built, to freeze some stages). core is the
    core's state before the trial. Returns a dict with every stage's output
    (parts, sens, dec, plan, move, outcome) and the core's new state."""
    parts = LAYERS['parts'](P, seeds['parts'])
    sens = LAYERS['inputs'](stim_deg, parts, P, seeds['sensors'])
    dec = LAYERS['decide'](sens, core, P, seeds['decision'])
    plan = LAYERS['plan'](dec, P, seeds['plan'])
    move = LAYERS['move'](plan, P, seeds['muscles'], seeds['feedback'])
    right = 1 if stim_deg > 0 else -1                       # the correct side
    correct = int(dec['choice'] == right)
    hit = int(correct and abs(move['endpoint_cm'] - right * P['TARGET']) <= P['WIN'])
    outcome = {'correct': correct, 'hit': hit, 'error_cm': move['endpoint_cm'] - dec['target_cm']}
    core_after = LAYERS['learn'](core, outcome, P)
    return {'stim_deg': stim_deg, 'parts': parts, 'sens': sens, 'dec': dec, 'plan': plan,
            'move': move, 'outcome': outcome, 'core': core_after}


# %% Contracts: check what crosses each boundary
def check_boundary(name, S, P):
    """Check S against the interface for boundary `name`: 'parts->inputs',
    'inputs->core', 'core->output' or 'output->core'. Prints each problem
    and returns True if there are none. Add your own checks for the contract
    you agree with your neighbors. Each field that should be one number is
    checked for that first, since comparing an array gives an array and
    `if` stops with an error on that."""
    def one(v):
        return np.ndim(v) == 0 and np.asarray(v).dtype.kind in 'biuf'   # one bool, int or float
    bad = []
    need = {'parts->inputs': ['p_fail', 'jitter_s'],
            'inputs->core': ['t', 'bin', 'est', 'var', 'counts', 'pool'],
            'core->output': ['choice', 't_dec', 'target_cm', 'reached', 't_x', 'x'],
            'output->core': ['correct', 'hit', 'error_cm']}[name]
    missing = [k for k in need if k not in S]
    if missing:
        bad.append('missing ' + ', '.join(missing))
    elif name == 'parts->inputs':
        if not (one(S['p_fail']) and 0 <= S['p_fail'] < 1):
            bad.append('p_fail should be one number, from 0 up to (not including) 1')
        if not (one(S['jitter_s']) and 0 <= S['jitter_s'] < 0.05):
            bad.append('jitter_s should be one number, in s, 0 to 0.05')
    elif name == 'inputs->core':
        nb = len(S['t'])
        if not (one(S['bin']) and S['bin'] > 0):
            bad.append('bin should be one number, the bin width in s')
        if np.shape(S['est']) != (nb,) or np.shape(S['var']) != (nb,):
            bad.append('est and var need one value per bin')
        if np.ndim(S['counts']) != 2 or np.shape(S['counts'])[1] != nb:
            bad.append('counts should be (neurons, bins)')
        if not np.all(np.isfinite(S['est'])) or np.any(np.asarray(S['var']) < 0):
            bad.append('est must be finite and var not negative (a bin with no spikes needs an answer)')
        if nb > 1 and one(S['bin']) and not np.allclose(np.diff(S['t']), S['bin']):
            bad.append('t should step by bin (s)')
    elif name == 'core->output':
        if not (one(S['choice']) and S['choice'] in (1, -1)):
            bad.append('choice should be one number, +1 or -1')
        if not (one(S['t_dec']) and 0 <= S['t_dec'] <= 10):
            bad.append('t_dec should be one number, in s from stimulus onset')
        if (not (one(S['target_cm']) and one(S['choice'])) or abs(abs(S['target_cm']) - P['TARGET']) > 1e-9
                or np.sign(S['target_cm']) != S['choice']):
            bad.append('target_cm should be one number, choice x %g cm' % P['TARGET'])
    elif name == 'output->core':
        if not (one(S['hit']) and one(S['correct'])) or S['hit'] not in (0, 1) or S['correct'] not in (0, 1):
            bad.append('hit and correct should each be one number, 0 or 1')
        if not (one(S['error_cm']) and np.isfinite(S['error_cm'])) or abs(S['error_cm']) > 50:
            bad.append('error_cm should be one number, in cm')
    for b in bad:
        print('  %s: %s' % (name, b))
    return not bad


# %% Passing runs between layers (and languages)
def save_boundaries(trial, filename):
    """Save a trial from run_system as a .mat file of flat fields named
    <stage>_<field> (sens_est, dec_t_dec, move_endpoint_cm, ...)."""
    flat = {'stim_deg': trial['stim_deg']}
    for stage in ['parts', 'sens', 'dec', 'plan', 'move', 'outcome', 'core']:
        for k, v in trial[stage].items():
            flat[stage + '_' + k] = np.asarray(v, dtype=float) if isinstance(v, (bool, np.bool_)) else v
    savemat(filename, flat)


def load_boundaries(filename):
    """Read a file written by save_boundaries (in Python or MATLAB)."""
    raw = loadmat(filename, squeeze_me=True)
    return {k: v for k, v in raw.items() if not k.startswith('__')}


def boundary_from_file(flat, stage):
    """Rebuild one stage's output ('parts', 'sens', 'dec', 'plan', 'move',
    'outcome', 'core') from load_boundaries, as the dict that stage returns."""
    S = {}
    for k, v in flat.items():
        if k.startswith(stage + '_'):
            v = np.asarray(v)
            S[k[len(stage) + 1:]] = v.item() if v.ndim == 0 else v
    if stage == 'dec':
        S['choice'] = int(S['choice'])
        S['reached'] = bool(S['reached'])
    if stage == 'outcome':
        S['correct'], S['hit'] = int(S['correct']), int(S['hit'])
    return S


# %% Plotting helper
def plot_timeline(trial, P, fig=None):
    """One trial with every stage on a shared time axis (s from stimulus
    onset): the sensory spike counts, the decoded estimate with +-1 SD, the
    decision variable to its bound, and the hand with its plan. Dotted lines
    mark the decision and the start of the movement."""
    if fig is None:
        fig = plt.figure(figsize=(9, 9))
    ax = fig.subplots(4, 1, sharex=True)
    s, d, pl, mv = trial['sens'], trial['dec'], trial['plan'], trial['move']
    t_end = max(pl['t_start'] + P['T_MOVE'] + 0.1, d['t_dec'] + 0.3)
    order = np.argsort(-s['pool'], kind='stable')
    n_bins = len(s['t'])
    ax[0].imshow(s['counts'][order], aspect='auto', origin='upper', cmap='Greys', interpolation='nearest',
                 extent=[0, n_bins * s['bin'], len(order), 0])
    ax[0].axhline(np.sum(s['pool'] > 0), color='C0', lw=1)
    ax[0].set_ylabel('neuron\n(right pool on top)')
    ax[0].set_title('Sensors: spike counts per %d ms bin' % round(1000 * s['bin']))
    edges = np.append(s['t'], s['t'][-1] + s['bin'])
    sd = np.sqrt(s['var'])
    ax[1].stairs(s['est'] + sd, edges, baseline=s['est'] - sd, fill=True, color='C0', alpha=0.25, lw=0)
    ax[1].stairs(s['est'], edges, color='C0', label='estimate')
    ax[1].axhline(trial['stim_deg'], color='k', ls='--', lw=1, label='stimulus')
    ax[1].axhline(0, color='0.6', lw=0.8)
    ax[1].set_ylabel('estimate (deg)')
    ax[1].legend(loc='upper right', fontsize=8)
    ax[2].plot(d['t_x'], d['x'], color='C1', lw=0.8)
    ax[2].axhline(P['A_BOUND'], color='k', lw=1)
    ax[2].axhline(0, color='k', lw=1)
    ax[2].set_ylabel('decision variable x')
    ax[2].set_title('Core: choice %+d at %.3f s' % (d['choice'], d['t_dec']))
    tm = pl['t_start'] + mv['t']
    for side in (1, -1):
        c = side * P['TARGET']
        ax[3].axhspan(c - P['WIN'], c + P['WIN'], color='C2' if side * trial['stim_deg'] > 0 else '0.8', alpha=0.3, lw=0)
    ax[3].plot(tm, pl['p_aim_cm'], 'k--', lw=1, label='plan')
    ax[3].plot(tm, mv['p_cm'], color='C3', lw=1.2, label='hand')
    ax[3].set_ylabel('hand (cm)')
    ax[3].set_xlabel('time from stimulus onset (s)')
    o = trial['outcome']
    ax[3].set_title('Output: endpoint %.2f cm, %s' % (mv['endpoint_cm'], 'hit' if o['hit'] else ('miss' if o['correct'] else 'wrong target')))
    ax[3].legend(loc='center left', fontsize=8)
    for a_ in ax:
        a_.axvline(d['t_dec'], color='0.4', ls=':', lw=1)
        a_.axvline(pl['t_start'], color='0.4', ls=':', lw=1)
    ax[3].set_xlim(0, t_end)
    fig.tight_layout()
    return fig


# %% TODO 1: your layer
MY_LAYER = None   # TODO 1: 'parts', 'inputs', 'core' or 'output', as Dr. Bolding assigned


# %% TODO 2: put your layer in
# Write your layer from your own Module work as functions with the same
# inputs and outputs as the stand-ins (read the interfaces at the top), and
# put them in LAYERS, for example
#   def my_sensory_input(stim_deg, parts, P, seed): ...
#   LAYERS['inputs'] = my_sensory_input
# parts: LAYERS['parts']; inputs: LAYERS['inputs']; core: LAYERS['decide']
# and LAYERS['learn']; output: LAYERS['plan'] and LAYERS['move']. Make every
# random number in your layer come from the generator its seed makes, keep
# its noise behind its switch in P['NOISE'], and convert time bases at your
# boundaries with spike_bin_counts and hold_values. Add any parameters to
# P. Leave the other stand-ins in place until your neighbors' code replaces
# them. Copy only the functions your layer needs from your earlier work,
# and give each a new name (my_...), so nothing you bring in replaces a
# helper here: other starters have functions with the same names as these
# but different inputs (bin_counts in A7, decide in A12).


# %% TODO 3: test your layer against its real neighbor
def test_my_layer(filename, P, LAYERS):
    """TODO 3: feed your layer a saved output of its real neighbor and check
    what comes back. filename is the run your neighbor's starter saved as
    a13_my_run.mat, which you put in this folder as a13_neighbor_run.mat (so
    your own runs never overwrite it). Then:
      flat = load_boundaries(filename)
      take the stage that feeds your layer with boundary_from_file (inputs:
        'parts'; core: 'sens' for LAYERS['decide'], 'outcome' for
        LAYERS['learn']; output: 'dec'; parts: nothing feeds it, so test it
        against what the inputs layer needs instead, with no file),
      run your layer on it with fresh seeds from stage_seeds,
      and check its output with check_boundary for the boundary it feeds.
    A saved run holds every stage, so one file, from the neighbor before you
    in the chain, is enough (for the core, the inputs student). No boundary
    check covers learn: start it from {'V': P['V0'], 'rpe': 0.0}, give it a hit
    and a miss, and check that V and rpe go the way they should.
    Return True if it passes, False if not. Returns None until written."""
    return None


# %% Check the harness
core = {'V': P['V0'], 'rpe': 0.0}
seeds = stage_seeds(1, P)

# One run end to end, at the hard stimulus, with every boundary checked.
trial = run_system(P['STIM_HARD'], seeds, core, P, LAYERS)
ok = all([check_boundary('parts->inputs', trial['parts'], P),
          check_boundary('inputs->core', trial['sens'], P),
          check_boundary('core->output', trial['dec'], P),
          check_boundary('output->core', trial['outcome'], P)])
print('Boundaries of one run: %s' % ('all as the interfaces say' if ok else 'PROBLEMS above'))
o = trial['outcome']
print('One run, stimulus %+.1f deg: choice %+d at %.3f s, endpoint %.2f cm, %s, RPE %+.2f'
      % (trial['stim_deg'], trial['dec']['choice'], trial['dec']['t_dec'], trial['move']['endpoint_cm'],
         'hit' if o['hit'] else ('missed' if o['correct'] else 'wrong target'), trial['core']['rpe']))

# All noise off: the right target, on target, every time.
P_quiet = dict(P, NOISE={k: 0 for k in P['NOISE']})
quiet_ok = True
quiet_same = True
for stim in (P['STIM_HARD'], P['STIM_EASY'], -P['STIM_HARD']):
    tq = run_system(stim, seeds, core, P_quiet, LAYERS)
    quiet_ok = quiet_ok and bool(tq['outcome']['hit'])
    # Other seeds must change nothing once every noise switch is off.
    tr = run_system(stim, stage_seeds(2, P), core, P_quiet, LAYERS)
    quiet_same = (quiet_same and tr['dec']['t_dec'] == tq['dec']['t_dec']
                  and tr['move']['endpoint_cm'] == tq['move']['endpoint_cm'])
    print('Noise off, stimulus %+5.1f deg: choice %+d at %.3f s, endpoint %+.2f cm (%s)'
          % (stim, tq['dec']['choice'], tq['dec']['t_dec'], tq['move']['endpoint_cm'],
             'right target, on it' if tq['outcome']['hit'] else 'WRONG: look at your noise switch, units and signs'))
print('Noise off, other seeds, same run: %s'
      % ('yes' if quiet_same else "NO: a stage is still noisy with its switch in P['NOISE'] at 0"))

# The same seeds twice: identical runs (so each stage can be frozen).
again = run_system(P['STIM_HARD'], seeds, core, P, LAYERS)
same = (again['dec']['t_dec'] == trial['dec']['t_dec']
        and again['move']['endpoint_cm'] == trial['move']['endpoint_cm']
        and np.array_equal(again['sens']['counts'], trial['sens']['counts']))
print('Same seeds, same run: %s' % ('yes' if same else 'NO: a stage is using a random state it was not given'))

# A new seed for one stage at a time must change the run. (parts is left out:
# its stand-in draws no random numbers.)
ignored = []
for stage in STAGES[1:]:
    t2 = run_system(P['STIM_HARD'], dict(seeds, **{stage: stage_seeds(2, P)[stage]}), core, P, LAYERS)
    if (np.array_equal(t2['sens']['counts'], trial['sens']['counts'])
            and np.array_equal(t2['dec']['x'], trial['dec']['x'])
            and t2['move']['endpoint_cm'] == trial['move']['endpoint_cm']):
        ignored.append(stage)
print('A new seed gives new noise: %s' % ('yes' if not ignored else
      'NO for %s: it ignores its seed, unless you left its noise out on purpose' % ', '.join(ignored)))

# Evidence that arrives late: no signal for 0.5 s, then the easy stimulus.
late = run_system(P['STIM_EASY'], seeds, core, P_quiet, LAYERS)['sens']
late = dict(late, est=np.where(late['t'] < 0.5 - 1e-9, 0.0, late['est']))
t_late = LAYERS['decide'](late, core, P_quiet, seeds['decision'])['t_dec']
late_ok = t_late >= 0.5
print('Evidence starting at 0.5 s: decision at %.3f s (%s)'
      % (t_late, 'after it, as it should be' if late_ok else 'WRONG: before the evidence, look at your noise switch and your time base'))

if SAVE_RUN:
    save_boundaries(trial, MY_RUN_FILE)
    print('Saved this run for your neighbors: %s (they save it as %s)' % (MY_RUN_FILE, NEIGHBOR_FILE))

# %% The timeline of the run
fig1 = plot_timeline(trial, P)
fig1.suptitle('One trial through the class system (stand-ins: %s)'
              % ('all four layers' if MY_LAYER is None else 'all but the %s layer' % MY_LAYER), fontsize=10)
fig1.tight_layout()

# %% What is left
todo = []
if MY_LAYER is None:
    todo.append('set MY_LAYER and put your layer in LAYERS (TODO 1 and 2)')
else:
    mine = {'parts': ['parts'], 'inputs': ['inputs'], 'core': ['decide', 'learn'], 'output': ['plan', 'move']}[MY_LAYER]
    standins = ('parts_layer', 'sensory_input', 'decide_standin', 'learn', 'plan_movement', 'move_arm')
    if all(getattr(LAYERS[k], '__name__', '') in standins for k in mine):
        todo.append('put your own functions in LAYERS (TODO 2): your layer is still the stand-in')
if not (ok and quiet_ok and quiet_same and same and late_ok):
    todo.append('fix the checks marked PROBLEMS, WRONG or NO above')
# The parts layer has no neighbor feeding it, so its test needs no file.
if os.path.exists(NEIGHBOR_FILE) or MY_LAYER == 'parts':
    passed = test_my_layer(NEIGHBOR_FILE, P, LAYERS)
else:
    passed = None
    todo.append("copy your neighbor's %s from their folder in the class repository (or, until there is one, the one the untouched starter saves) and put it here as %s"
                % (MY_RUN_FILE, NEIGHBOR_FILE))
if passed is None:
    todo.append("write test_my_layer and run it on your neighbor's saved run (TODO 3)")
elif not passed:
    todo.append('make your layer pass test_my_layer')
if todo:
    print('Still to do: ' + '; '.join(todo) + '; then run the file again and write the contract in your README.')
else:
    print('Your layer is in and passes its test: this run went end to end through it.')
plt.show()
