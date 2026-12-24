# A7 starter: your own reaction times and a drift-diffusion model
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   Can one simple model explain both how fast and how accurately you decide?
#   The drift-diffusion model on the background page adds up noisy evidence,
#   dx = v dt + s dW, from a/2 until it reaches the correct bound a or the
#   error bound 0, then adds a non-decision time T_er. You fit it to your own
#   reaction times and accuracy at two or more levels of difficulty, with one
#   bound and one non-decision time shared by the levels and one drift per
#   level, and lay the fitted model over your reaction-time distributions.
#
# What it gives you
#   - load_rt: reads the CSV that the A7 task page saves (one row per trial:
#     block, instruction, level, stim_side, response, correct, rt_ms) and
#     drops the practice block.
#   - clean_trials: drops trials with no response and reaction times outside
#     RT_MIN to RT_MAX, and says how many went.
#   - summarize: accuracy, the mean and variance of the correct reaction
#     times and the mean error reaction time for every instruction and level,
#     printed as a table. These are the numbers EZ needs.
#   - The model: ddm_pc and ddm_tdec (the page's closed forms for the
#     probability correct and the mean decision time) and simulate_ddm (the
#     Euler simulation from "Building it", many trials at once), with a check
#     against the page's worked numbers.
#   - Plots: accuracy and mean reaction time against level for each
#     instruction, and each condition's reaction-time distribution (correct
#     up, errors down, as proportions of all trials) with a model drawn over
#     it. Until your fit works the model drawn is the page's starting values,
#     labeled as not fitted.
#
# What is left for you (the minimum)
#   1. ez_diffusion: the EZ estimates of v, a and T_er from one condition's
#      accuracy and correct reaction times. Until you write it, it returns
#      NaN.
#   2. fit_ddm: the quantile (chi-square) fit of the whole distributions, with
#      a and T_er shared across levels and one drift per level, started from
#      your EZ estimates. Until you write it, it returns NaN and the plots
#      show the starting values instead.
#   Then judge the fit: does one drift per level, with a shared bound and
#   non-decision time, capture both your speed and your accuracy?
#   For the stretch, run the task with speed and accuracy blocks; the script
#   already fits each instruction separately, so compare the parameters.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a7_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a7_starter.py
#   It needs numpy, scipy and matplotlib only. As given it runs in a few
#   seconds; your fit decides how long it takes after (a simulated fit
#   evaluates the model hundreds of times, so try a coarser DT_FIT first).
#   With these settings a working fit can take a few minutes, which is
#   normal, and parameter recovery repeats it for every simulated data set.
#
# Data it expects (in the same folder as this file, or the folder you run it from)
#   - a7_rt.csv: your own trials, saved by the A7 task page (tasks/a7.html on
#     the course site). Change DATA_FILE if you saved it under another name.
#   - a7_sample_rt.csv: 416 trials (16 practice, 400 main) from a simulated
#     observer that is exactly the drift-diffusion model, used when your own
#     file is not there, so the script runs before you collect data. It has
#     the task's stretch design: two levels (54% and 60% of the dots on the
#     correct side, mixed at random), 100 trials per level under speed
#     instructions and 100 under accuracy instructions, in alternating blocks
#     of 40. The true values are v = 0.10 (level 54) and 0.25 (level 60) per
#     s under both instructions; a = 0.08 and T_er = 0.30 s for speed; a =
#     0.16 and T_er = 0.35 s for accuracy; s = 0.1. About 1.5% of trials are
#     fast guesses (100 to 200 ms, a coin flip) and 1% are lapses (1 to 2.5 s
#     added), as in real data, so you can test your cutoffs and your fit
#     against known values. Expect close, not exact: the lapses that RT_MAX
#     keeps throw the EZ estimates off, and with 100 trials per level the
#     fitted bound is uncertain by up to about 0.01 and a drift by more: a
#     correct fit can put the easy drift under speed instructions 0.05 or
#     more from its true value, because it rests on a handful of errors.
#     Report results from your own data.
#   Columns: block (0 is practice), instruction (neutral, speed or accuracy),
#   level (percent of the dots on the correct side), stim_side and response
#   (left or right; response is none if you did not answer in time), correct
#   (1 or 0) and rt_ms (from the frame the dots appeared to your key press or
#   tap, NaN with no response).

# %% Settings
import csv
import os

import numpy as np
import matplotlib.pyplot as plt

DATA_FILE = 'a7_rt.csv'             # your own run, from the task page
SAMPLE_FILE = 'a7_sample_rt.csv'    # the simulated observer, used if DATA_FILE is missing
KEEP_PRACTICE = False               # the practice block (block 0) is dropped unless True

RT_MIN = 0.20       # s, faster than this is a guess (decide before you fit, and report it)
RT_MAX = 3.0        # s, slower than this is a lapse
S = 0.1             # noise, fixed by convention (Ratcliff's scaling, time in seconds)
DT = 1e-4           # s, Euler step for the plots and checks, as on the page
DT_FIT = 1e-3       # s, a coarser step you may use inside the fit (then check with DT)
N_SIM = 10000       # simulated trials per condition for the model lines
SEED = 1            # for every simulation, so runs repeat

# The page's starting values, used for the model lines until your fit works.
# The drifts follow the page (0.10 at 54%, 0.25 at 60%): v = 2.5 (p - 0.5).
A_START = 0.12
TER_START = 0.35


def v_start(level):
    """A starting drift for a level given as percent of dots on the correct side."""
    return max(0.02, 2.5 * (level / 100 - 0.5))


rng = np.random.default_rng(SEED)
COLUMNS = ['block', 'instruction', 'level', 'stim_side', 'response', 'correct', 'rt_ms']


# %% Load the trials (given)
def find_file(name):
    """The file in the folder you run from, or else beside this script."""
    if os.path.exists(name):
        return name
    here = os.path.dirname(os.path.abspath(globals().get('__file__', name)))
    path = os.path.join(here, name)
    return path if os.path.exists(path) else None


def load_rt(path, keep_practice=False):
    """Read the task's CSV into a dict of numpy arrays, one entry per column.

    instruction, stim_side and response are strings; block, level, correct
    and rt_ms are numbers (rt_ms is NaN when there was no response).
    """
    with open(path, newline='', encoding='utf-8') as f:
        reader = csv.reader(f)
        header = [h.strip() for h in next(reader)]
        if header != COLUMNS:
            raise ValueError(f'{path}: expected columns {COLUMNS}, found {header}')
        rows = [r for r in reader if r and any(c.strip() for c in r)]
    T = {}
    for j, name in enumerate(COLUMNS):
        col = [r[j].strip() for r in rows]
        if name in ('instruction', 'stim_side', 'response'):
            T[name] = np.array(col)
        else:
            T[name] = np.array([float(c) for c in col])
    if not keep_practice:
        keep = T['block'] > 0
        T = {k: v[keep] for k, v in T.items()}
    return T


def clean_trials(T, rt_min=RT_MIN, rt_max=RT_MAX):
    """A mask of the trials to analyze: answered, and RT_MIN <= rt <= RT_MAX."""
    rt = T['rt_ms'] / 1000
    none = T['response'] == 'none'
    fast = ~none & (rt < rt_min)
    slow = ~none & (rt > rt_max)
    keep = ~none & ~fast & ~slow
    print(f'Dropped {none.sum()} with no response, {fast.sum()} faster than {rt_min * 1000:.0f} ms '
          f'and {slow.sum()} slower than {rt_max:g} s; kept {keep.sum()} of {len(rt)}.')
    return keep


data_path = find_file(DATA_FILE)
if data_path is None:
    data_path = find_file(SAMPLE_FILE)
    print(f'{DATA_FILE} not found, so using the simulated observer in {SAMPLE_FILE}.')
if data_path is None:
    raise FileNotFoundError(f'Neither {DATA_FILE} nor {SAMPLE_FILE} is here. Put one beside this script.')
T = load_rt(data_path, KEEP_PRACTICE)
print(f'Loaded {len(T["block"])} trials from {os.path.basename(data_path)}.')
keep = clean_trials(T)

# The instructions in the file, in a fixed order, and the levels, hardest first.
instructions = [i for i in ('neutral', 'speed', 'accuracy') if np.any(T['instruction'] == i)]
instructions += sorted(set(T['instruction']) - set(instructions))
levels = np.unique(T['level'])


# %% Summarize accuracy and reaction time by level (given)
def summarize(T, keep, instructions, levels):
    """One dict per (instruction, level): the kept correct and error reaction
    times in seconds, the number of kept trials n, the proportion correct pc,
    and the mean (mrt) and variance (vrt) of the correct reaction times, and
    the mean error reaction time (mrt_err)."""
    out = {}
    print(f'{"instruction":>11} {"level":>5} {"n":>4} {"% correct":>9} {"mean RT":>8} '
          f'{"sd RT":>6} {"mean error RT":>13}')
    for ins in instructions:
        for lv in levels:
            k = keep & (T['instruction'] == ins) & (T['level'] == lv)
            if not k.any():
                continue
            rt = T['rt_ms'][k] / 1000
            ok = T['correct'][k] == 1
            g = dict(rt_c=rt[ok], rt_e=rt[~ok], n=int(k.sum()), pc=ok.mean(),
                     mrt=rt[ok].mean() if ok.any() else np.nan,
                     vrt=rt[ok].var(ddof=1) if ok.sum() > 1 else np.nan,
                     mrt_err=rt[~ok].mean() if (~ok).any() else np.nan)
            out[(ins, lv)] = g
            print(f'{ins:>11} {lv:5g} {g["n"]:4d} {100 * g["pc"]:9.1f} {g["mrt"]:8.3f} '
                  f'{np.sqrt(g["vrt"]):6.3f} {g["mrt_err"]:13.3f}')
    return out


groups = summarize(T, keep, instructions, levels)
print('Reaction times in seconds. EZ uses % correct, mean RT and the variance (sd squared) of correct RTs.')


# %% The drift-diffusion model (given)
def ddm_pc(v, a, s=S):
    """Probability of the correct bound, starting at a/2: 1 / (1 + exp(-v a / s^2))."""
    return 1 / (1 + np.exp(-v * a / s ** 2))


def ddm_tdec(v, a, s=S):
    """Mean decision time, starting at a/2: (a / 2v) tanh(v a / 2 s^2); a^2 / 4 s^2 at v = 0."""
    v = np.asarray(v, float)
    small = np.abs(v) < 1e-9
    vv = np.where(small, 1.0, v)
    return np.where(small, a ** 2 / (4 * s ** 2), a / (2 * vv) * np.tanh(vv * a / (2 * s ** 2)))


def simulate_ddm(v, a, ter, n, rng, s=S, dt=DT, t_max=5.0):
    """n trials of dx = v dt + s dW from a/2, absorbing at a (correct) and 0
    (error), by Euler steps of dt. Returns rt (decision time + ter, in s) and
    correct (bool). A trial still undecided at t_max gives rt NaN, correct False.
    The bound is checked at the end of each step, so decision times run a
    little long (by a few ms at dt = 0.1 ms).
    """
    x = np.full(n, a / 2)
    idx = np.arange(n)                 # the trials still running
    rt = np.full(n, np.nan)
    correct = np.zeros(n, bool)
    drift, noise = v * dt, s * np.sqrt(dt)
    for step in range(1, int(round(t_max / dt)) + 1):
        x += drift + noise * rng.standard_normal(x.size)
        up, down = x >= a, x <= 0
        done = up | down
        if done.any():
            rt[idx[done]] = step * dt + ter
            correct[idx[up]] = True
            keep_running = ~done
            x, idx = x[keep_running], idx[keep_running]
            if idx.size == 0:
                break
    return rt, correct


# Check the simulation against the page's numbers: a = 0.12, T_er = 0.35 s,
# drift 0.25 gives 95% correct and a mean RT near 0.57 s; drift 0.1 gives 77%
# and about 0.67 s.
for v in (0.25, 0.10):
    rt, ok = simulate_ddm(v, 0.12, 0.35, N_SIM, np.random.default_rng(SEED))
    print(f'Check, v = {v:.2f}: simulated {100 * ok.mean():.1f}% correct, mean RT {np.nanmean(rt):.3f} s; '
          f'formulas {100 * ddm_pc(v, 0.12):.1f}%, {float(ddm_tdec(v, 0.12)) + 0.35:.3f} s.')


# %% Plot accuracy and mean reaction time by level (given)
def plot_summary(axes, groups, instructions, levels, params=None):
    """Percent correct and mean correct RT against level, one line per
    instruction, with the model's closed forms for each instruction's params
    (dict per instruction: v array per level, a, ter) drawn as open circles."""
    for j, ins in enumerate(instructions):
        col = f'C{j}'
        lv = [l for l in levels if (ins, l) in groups]
        pc = [100 * groups[(ins, l)]['pc'] for l in lv]
        mrt = [groups[(ins, l)]['mrt'] for l in lv]
        axes[0].plot(lv, pc, 'o-', color=col, label=ins)
        axes[1].plot(lv, mrt, 'o-', color=col, label=ins)
        if params is not None and ins in params:
            p = params[ins]
            v = np.array([p['v'][list(levels).index(l)] for l in lv])
            axes[0].plot(lv, 100 * ddm_pc(v, p['a']), 'o', mfc='none', color=col, ms=10)
            axes[1].plot(lv, ddm_tdec(v, p['a']) + p['ter'], 'o', mfc='none', color=col, ms=10)
    axes[0].set_ylabel('Percent correct')
    axes[1].set_ylabel('Mean correct RT (s)')
    for ax in axes:
        ax.set_xlabel('Level (% of dots on the correct side)')
        ax.set_xticks(levels)
    axes[0].legend(fontsize=8, title='filled: data; open: model', title_fontsize=8)


def hist_props(rt, edges, n_total):
    """Counts of rt in the bins given by edges, as proportions of n_total trials."""
    c, _ = np.histogram(rt, bins=edges)
    return c / max(1, n_total)


def plot_rt_distributions(axes, groups, instructions, levels, params, labels, edges, rng):
    """One panel per condition: the correct RTs as a histogram pointing up and
    the errors pointing down, as proportions of all kept trials, and the model
    at params[ins] (v per level, a, ter) simulated with the same seed and
    binned with the same edges, as a line."""
    centers = (edges[:-1] + edges[1:]) / 2
    width = edges[1] - edges[0]
    for r, ins in enumerate(instructions):
        for c, lv in enumerate(levels):
            ax = axes[r][c]
            g = groups.get((ins, lv))
            if g is None:
                ax.set_visible(False)
                continue
            up = hist_props(g['rt_c'], edges, g['n'])
            dn = hist_props(g['rt_e'], edges, g['n'])
            ax.bar(centers, up, width=width, color='0.75', edgecolor='0.55', linewidth=0.5)
            ax.bar(centers, -dn, width=width, color='0.85', edgecolor='0.55', linewidth=0.5)
            p = params.get(ins)
            if p is not None:
                v = p['v'][list(levels).index(lv)]
                rt, ok = simulate_ddm(v, p['a'], p['ter'], N_SIM, rng)
                n_ok = np.isfinite(rt).sum()
                ax.plot(centers, hist_props(rt[ok], edges, n_ok), color=f'C{r}', linewidth=1.8,
                        label=labels[ins])
                ax.plot(centers, -hist_props(rt[~ok & np.isfinite(rt)], edges, n_ok), color=f'C{r}',
                        linewidth=1.8)
                ax.legend(fontsize=7, loc='upper right')
            ax.axhline(0, color='k', linewidth=0.8)
            ax.set_title(f'{ins}, level {lv:g}: {100 * g["pc"]:.0f}% correct, n = {g["n"]}', fontsize=9)
            ax.set_xlabel('Reaction time (s)')
            if c == 0:
                ax.set_ylabel('Proportion (errors below 0)')


fig, axes = plt.subplots(1, 2, figsize=(10, 4))
plot_summary(axes, groups, instructions, levels)
fig.suptitle('Your accuracy and speed by level')
fig.tight_layout()


# %% EZ: a quick estimate for each condition (TODO, the minimum)
def ez_diffusion(pc, vrt, mrt, n, s=S):
    """v, a, ter from one condition by EZ-diffusion (Wagenmakers and colleagues, 2007).

    pc: proportion correct; vrt and mrt: variance and mean of the correct
    reaction times in seconds; n: the number of trials behind pc.
    TODO: write the three EZ formulas under "Fit it: a quick estimate" on
    the background page (ddm_tdec gives the mean decision time they need).
    Watch the edges: at pc = 1 the log odds are infinite, so nudge pc just
    below 1 by an amount that depends on n and say in your report that you
    did; and the formulas assume pc > 0.5. Return (v, a, ter).
    """
    return np.nan, np.nan, np.nan


ez = {}
for (ins, lv), g in groups.items():
    ez[(ins, lv)] = ez_diffusion(g['pc'], g['vrt'], g['mrt'], g['n'])
    v, a, ter = ez[(ins, lv)]
    print(f'EZ, {ins}, level {lv:g}: v = {v:.3f} per s, a = {a:.3f}, T_er = {ter:.3f} s')


# %% Fit the whole distributions (TODO, the minimum)
def fit_ddm(conds, start, seed=SEED, s=S, dt=DT_FIT):
    """Fit one instruction's levels together: one drift per level, a and ter shared.

    conds: list of dicts, one per level in order, each with rt_c and rt_e
      (correct and error reaction times in s) and n (kept trials).
    start: dict with v (array, one per level), a and ter, the place to start
      the search (your EZ estimates, or the page's starting values).
    TODO, following "Fit it: the whole distribution" on the background page:
      1. For each level, the observed proportions in the page's quantile
         bins, for the correct trials and for the errors.
      2. A score for one set of parameters: simulate every level with
         simulate_ddm and compare its bin proportions with yours by the
         chi-square score on the page. Decide how to keep the score from
         jumping between calls with the same parameters, and what to do
         when the model puts nothing in a bin. Before you search, call the
         score twice with the same parameters: the two must be identical.
      3. Minimize it with a simplex search, keeping every parameter in a
         sensible range, and do not trust a single starting point.
    Return dict(v=array per level, a=..., ter=..., chi2=...). Until you write
    it, it returns NaN and the plots show the starting values.
    """
    nlev = len(conds)
    return dict(v=np.full(nlev, np.nan), a=np.nan, ter=np.nan, chi2=np.nan)


fits, shown, labels = {}, {}, {}
for ins in instructions:
    lv = [l for l in levels if (ins, l) in groups]
    conds = [groups[(ins, l)] for l in lv]
    ez_v = np.array([ez[(ins, l)][0] for l in lv])
    ez_a = np.nanmean([ez[(ins, l)][1] for l in lv]) if np.isfinite(ez_v).any() else np.nan
    ez_t = np.nanmean([ez[(ins, l)][2] for l in lv]) if np.isfinite(ez_v).any() else np.nan
    if np.all(np.isfinite(ez_v)) and np.isfinite(ez_a) and np.isfinite(ez_t):
        start = dict(v=ez_v, a=ez_a, ter=ez_t)
    else:
        start = dict(v=np.array([v_start(l) for l in lv]), a=A_START, ter=TER_START)
    fit = fit_ddm(conds, start)
    fits[ins] = fit
    full_v = np.array([fit['v'][lv.index(l)] if l in lv else np.nan for l in levels])
    if np.all(np.isfinite(fit['v'])) and np.isfinite(fit['a']) and np.isfinite(fit['ter']):
        shown[ins] = dict(v=full_v, a=fit['a'], ter=fit['ter'])
        labels[ins] = 'model, fitted'
        print(f'Fit, {ins}: v = ' + ', '.join(f'{x:.3f}' for x in fit['v'])
              + f' per s; a = {fit["a"]:.3f}; T_er = {fit["ter"]:.3f} s; chi2 = {fit["chi2"]:.1f}')
    else:
        shown[ins] = dict(v=np.array([v_start(l) for l in levels]), a=A_START, ter=TER_START)
        labels[ins] = 'starting values, not fitted'


# %% Your distributions with the model laid over them (given; this is the plot to show)
all_rt = np.concatenate([np.concatenate([g['rt_c'], g['rt_e']]) for g in groups.values()])
edges = np.arange(np.floor(np.min(all_rt) * 20) / 20, np.quantile(all_rt, 0.995) + 0.05, 0.05)
fig, axes = plt.subplots(len(instructions), len(levels), figsize=(4.2 * len(levels), 3.4 * len(instructions)),
                         squeeze=False, sharex=True)
plot_rt_distributions(axes, groups, instructions, levels, shown, labels, edges, np.random.default_rng(SEED))
fig.suptitle('Reaction-time distributions: correct up, errors down; lines are the model')
fig.tight_layout()

fig, axes = plt.subplots(1, 2, figsize=(10, 4))
plot_summary(axes, groups, instructions, levels, shown)
fig.suptitle('Data (filled) and model (open): ' + '; '.join(f'{i}: {labels[i]}' for i in instructions))
fig.tight_layout()


# %% Speed against accuracy (the stretch)
# With speed and accuracy blocks in the file, each instruction was fitted on
# its own above. Compare the parameters: which moved, and by more than your
# parameter recovery says is noise? (Fit simulated data with known values and
# as many trials as yours to find out how much they scatter.)
if len(instructions) > 1 and all(np.isfinite(fits[i]['a']) for i in instructions):
    for i in instructions:
        f = fits[i]
        print(f'{i:>9}: a = {f["a"]:.3f}, T_er = {f["ter"]:.3f} s, v = ' + ', '.join(f'{x:.3f}' for x in f['v']))


# %% What still needs doing
todo = []
if not all(np.all(np.isfinite(e)) for e in ez.values()):
    todo.append('ez_diffusion (EZ estimates)')
if not all(np.isfinite(f['a']) for f in fits.values()):
    todo.append('fit_ddm (the quantile fit; the plots show the starting values, not a fit)')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('Everything runs. Now check the fit: see where the model misses your data. '
          'For the stretch, add parameter recovery.')

plt.show()
