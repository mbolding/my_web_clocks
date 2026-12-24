# %%
# A3 starter: a probabilistic synapse with short-term depression
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for: A3 asks how many unreliable synapses it takes to make
# transmission reliable. For this assignment, reliable means a failure (no
# vesicle released at any synapse) on no more than 1 percent of presynaptic
# spikes, judged at 5 Hz and at 50 Hz. This file gives you the model synapse
# and the spike trains to ask that with.
#
# What it gives you:
#   - the parameters in the table on the A3 background page (p = 0.5,
#     tau_rec = 500 ms, 5 and 50 Hz, the 1 percent tolerance);
#   - regular_train and poisson_train: presynaptic spike times in seconds;
#   - synapse: ONE release site with at most one docked vesicle, run event
#     by event as the page's "Building it" section describes (an empty site
#     refills with probability 1 - exp(-interval / tau_rec), a full site
#     releases with probability p). It returns, for each spike, whether the
#     site released and whether it held a vesicle when the spike arrived.
#     tau_rec = 0 turns depression off;
#   - three plotting helpers: plot_train_response (one synapse on one
#     train), plot_release_average (release per spike, simulated and
#     expected) and plot_failures (failure fraction against the number of
#     synapses on a log axis, with the 1 percent line);
#   - a check that, without depression, the synapse releases on about a
#     fraction p of spikes.
#
# What is left for you (the minimum):
#   1. One synapse's response to a regular 5 Hz train: plot it, average the
#      release over a few hundred trials, write expected_release (p x from
#      the Tsodyks-Markram equations on the page) and lay it on top, once
#      with depression and once without.
#   2. Many synapses on the same train: write release_counts (K, the number
#      of synapses that released on each spike) and failure_fraction (the
#      fraction of spikes with K = 0 after the pool settles, and its
#      standard error).
#   3. Failures against the number of synapses at 5 Hz and at 50 Hz, with
#      depression, with the curve (1 - p)^N for no depression on the same
#      plot, and the number of synapses needed for 1 percent failures.
#   The places to write code are marked TODO.
# Recommended checks, not required (marked "Check" in TODO 3): the points
# without depression, the formula (1 - p x*)^N over each set, and a Poisson
# train in place of the regular one. The comparison without depression is
# also where the stretch starts.
#
# How to run it: in Jupyter on Cheaha, put this file beside your notebook
# and run  %run a3_starter.py , or open it and run it cell by cell (each
# cell begins "# %%"). From a terminal: python3 a3_starter.py
#
# Data: none. Everything is simulated. Needs numpy and matplotlib.
# A MATLAB version, a3_starter.m, does the same thing with the same names.
# Times are in seconds and rates in Hz throughout.

# %% Setup
import numpy as np
import matplotlib.pyplot as plt

# %% Parameters (the table on the background page)
P_RELEASE = 0.5        # release probability of a site that holds a vesicle
TAU_REC = 0.5          # recovery time constant, s (500 ms)
TAU_REC_NONE = 0.0     # no depression: an empty site refills before the next spike
RATE_SLOW = 5.0        # Hz
RATE_FAST = 50.0       # Hz
EPS = 0.01             # the course's tolerance: failures on at most 1 percent of spikes
N_MAX = 200            # most synapses to try
N_LIST = np.array([1, 2, 3, 4, 5, 7, 10, 14, 17, 20, 25, 30, 40, 50, 70,
                   100, 110, 120, 130, 140, 170, 200])
T_SETTLE = 5 * TAU_REC  # s: drop the spikes before this, while the pool settles
N_COUNT = 10000        # spikes to count after T_SETTLE when measuring failures
N_TRIALS_AVG = 300     # trials of one synapse to average for TODO 1
SEED = 20270128        # seed for the random numbers, so a run can be repeated


# %% Presynaptic spike trains
def regular_train(rate, duration):
    """Spike times (s) of a regular train at rate (Hz), from 0 up to duration."""
    n = int(np.ceil(rate * duration - 1e-9))
    return np.arange(n) / rate


def poisson_train(rate, duration, rng):
    """Spike times (s) of a Poisson train at rate (Hz), from 0 up to duration.

    The intervals are drawn from an exponential distribution with mean
    1 / rate. rng is a numpy random Generator (np.random.default_rng(seed)).
    """
    n_guess = int(rate * duration + 5 * np.sqrt(rate * duration + 1) + 10)
    times = np.cumsum(rng.exponential(1.0 / rate, n_guess))
    while times[-1] < duration:
        more = times[-1] + np.cumsum(rng.exponential(1.0 / rate, n_guess))
        times = np.concatenate([times, more])
    return times[times < duration]


# %% The model synapse: one release site
def synapse(spike_times, p, tau_rec, rng):
    """One release site with at most one docked vesicle, driven by a train.

    spike_times: presynaptic spike times (s), increasing.
    p: release probability of the site when it holds a vesicle.
    tau_rec: recovery time constant (s); 0 means the site always refills
      before the next spike (no depression).
    rng: a numpy random Generator.
    Returns two boolean arrays, one entry per spike:
      released: True where this spike released the vesicle;
      full: True where the site held a vesicle when the spike arrived.
    The site starts full. At each spike, as in "Building it": an empty site
    first refills with probability 1 - exp(-interval / tau_rec), which is
    exact because refilling has no memory; then a full site releases with
    probability p and is empty afterward.
    """
    t = np.asarray(spike_times, dtype=float)
    n = len(t)
    u_refill = rng.random(n)
    u_release = rng.random(n)
    released = np.zeros(n, dtype=bool)
    full = np.zeros(n, dtype=bool)
    has = True
    for j in range(n):
        if not has and j > 0:
            if tau_rec <= 0:
                p_refill = 1.0
            else:
                p_refill = 1.0 - np.exp(-(t[j] - t[j - 1]) / tau_rec)
            has = u_refill[j] < p_refill
        full[j] = has
        if has and u_release[j] < p:
            released[j] = True
            has = False
    return released, full


# %% Plotting helpers
def plot_train_response(ax, spike_times, released, full, window=None, title=''):
    """One synapse on one train, three rows: every presynaptic spike, the
    spikes that found the site full, and the spikes that released. window is
    (t0, t1) in s; None shows everything. The axis gets a small margin, so
    spikes at the ends of the window (such as one at t = 0) stay visible."""
    t = np.asarray(spike_times)
    released = np.asarray(released, dtype=bool)
    full = np.asarray(full, dtype=bool)
    if window is None:
        window = (0.0, t[-1] if len(t) else 1.0)
    sel = (t >= window[0]) & (t <= window[1])
    rows = [(2, np.ones(len(t), bool), '0.55', 'spike'),
            (1, full, 'C0', 'site full'),
            (0, released, 'k', 'released')]
    for y, mask, color, _ in rows:
        m = sel & mask if len(mask) == len(t) else np.zeros(len(t), bool)
        ax.vlines(t[m], y - 0.35, y + 0.35, color=color, lw=1.2)
    ax.set_yticks([0, 1, 2])
    ax.set_yticklabels(['released', 'site full', 'spike'])
    ax.set_ylim(-0.6, 2.6)
    pad = 0.02 * (window[1] - window[0])
    ax.set_xlim(window[0] - pad, window[1] + pad)
    ax.set_xlabel('time (s)')
    ax.set_title(title)


def plot_release_average(ax, spike_times, observed, expected=None, title=''):
    """Release probability per spike: observed (the average over trials, one
    value per spike) as dots, and expected (p x, one value per spike) as a
    line on top."""
    t = np.asarray(spike_times)
    if len(observed) == len(t):
        ax.plot(t, observed, '.', color='0.45', ms=4, label='simulated, trial average')
    if expected is not None and len(expected) == len(t) and np.any(np.isfinite(expected)):
        ax.plot(t, expected, '-', color='C1', lw=1.5, label='expected, p x')
    ax.set_ylim(0, 1)
    ax.set_xlabel('time (s)')
    ax.set_ylabel('release per spike')
    ax.set_title(title)
    if ax.get_legend_handles_labels()[0]:
        ax.legend(loc='upper right', fontsize=8)


def plot_failures(ax, n_list, frac, se=None, style='o', label='', tol=EPS):
    """Failure fraction against the number of synapses, on a log axis, with
    the tolerance tol drawn as a dotted line. Points with no failures seen
    (frac = 0) cannot go on a log axis and are left out. style is a
    matplotlib format string: 'o' for points, '-' or '--' for a formula."""
    n_list = np.asarray(n_list, dtype=float)
    frac = np.asarray(frac, dtype=float)
    ok = np.isfinite(frac) & (frac > 0)
    if np.any(ok):
        if se is not None:
            se = np.asarray(se, dtype=float)
            lo = np.minimum(se[ok], frac[ok] * 0.999)   # keep the bar above zero
            ax.errorbar(n_list[ok], frac[ok], yerr=[lo, se[ok]], fmt=style,
                        ms=4, capsize=2, label=label)
        else:
            ax.plot(n_list[ok], frac[ok], style, label=label)
    ax.axhline(tol, color='0.5', ls=':', lw=1)
    ax.set_yscale('log')
    ax.set_xlim(0, N_MAX + 5)
    ax.set_ylim(1e-4, 1.2)
    ax.set_xlabel('number of synapses, N')
    ax.set_ylabel('failure fraction')
    if ax.get_legend_handles_labels()[0]:
        ax.legend(loc='upper right', fontsize=8)


# %% Check the model: without depression a spike releases with probability p
rng = np.random.default_rng(SEED)
t_check = regular_train(RATE_SLOW, 200.0)
rel_check, full_check = synapse(t_check, P_RELEASE, TAU_REC_NONE, rng)
print('Check, no depression: %d spikes, the site was full on %.3f of them and released on %.3f (p = %.2f)'
      % (len(t_check), full_check.mean(), rel_check.mean(), P_RELEASE))


# %% TODO 1: one synapse's response to a regular 5 Hz train
T_ONE = 10.0                          # s
t_one = regular_train(RATE_SLOW, T_ONE)


def expected_release(spike_times, p, tau_rec):
    """Expected release per spike, p x, with x the occupancy just before
    each spike from the Tsodyks-Markram equations on the background page
    (x starts at 1, recovers toward 1 between spikes with time constant
    tau_rec, and becomes (1 - p) x at each spike).

    TODO: write this. Return one value per spike. With tau_rec = 0 every
    value should be p.
    """
    return np.full(len(spike_times), np.nan)   # placeholder: replace with your code


# TODO 1a: run synapse on t_one once (with depression, TAU_REC) and keep
# what it returns in released_one and full_one.
released_one = np.zeros(0, dtype=bool)   # placeholder: replace with your run
full_one = np.zeros(0, dtype=bool)       # placeholder: replace with your run

# TODO 1b: run N_TRIALS_AVG trials of synapse on the same train t_one, each
# with new random numbers from rng, and average released over the trials to
# get the release probability at each spike.
observed_dep = np.full(len(t_one), np.nan)    # placeholder
# TODO 1c: do 1b again with TAU_REC_NONE (no depression).
observed_nodep = np.full(len(t_one), np.nan)  # placeholder

fig1, ax1 = plt.subplots(3, 1, figsize=(8, 8))
plot_train_response(ax1[0], t_one[:len(released_one)], released_one, full_one,
                    window=(0, T_ONE), title='One synapse, regular %g Hz train' % RATE_SLOW)
plot_release_average(ax1[1], t_one, observed_dep, expected_release(t_one, P_RELEASE, TAU_REC),
                     title='Average of %d trials, tau_rec = %g ms' % (N_TRIALS_AVG, 1000 * TAU_REC))
plot_release_average(ax1[2], t_one, observed_nodep, expected_release(t_one, P_RELEASE, TAU_REC_NONE),
                     title='Average of %d trials, no depression' % N_TRIALS_AVG)
fig1.tight_layout()


# %% TODO 2: many synapses on the same train
def release_counts(spike_times, n_syn, p, tau_rec, rng):
    """K, the number of the n_syn synapses that released on each spike.

    TODO: write this. Every synapse sees the same spike_times, and each
    has its own random numbers (they are independent). You can call
    synapse once per synapse, or, faster, write the same steps for all
    n_syn sites at once with arrays, as "Building it" suggests. Read the
    faster route in TODO 3 first: it needs to know which synapses released
    on each spike, so you may want a function of your own that returns
    that, for release_counts to add up.
    """
    return np.zeros(len(spike_times), dtype=int)   # placeholder: no releases counted yet


def failure_fraction(K, spike_times, t_settle=T_SETTLE):
    """The fraction of spikes after t_settle with K = 0, and its standard
    error sqrt(f (1 - f) / M) over the M spikes counted.

    TODO: write this. Return (f, se).
    """
    return np.nan, np.nan   # placeholder


# %% TODO 3: failures against the number of synapses, at 5 Hz and at 50 Hz
# TODO: for each rate in (RATE_SLOW, RATE_FAST), make a regular train long
# enough to count N_COUNT spikes after T_SETTLE, and for each N in N_LIST
# measure the failure fraction with depression (TAU_REC). Below the
# placeholder loop, store it in results[(rate, 'depression')]['f'][i], and its
# standard error in ...['se'][i], for the i-th N in N_LIST. (Faster: one run of
# N_MAX synapses gives every N at once, if you keep which synapses released
# on each spike.)
# Check (recommended, not required): do the same without depression
# (TAU_REC_NONE) into results[(rate, 'none')], and then with a Poisson train.
# At 50 Hz a Poisson train needs more than N_MAX synapses, so its curve will
# not reach EPS unless you go past N_MAX.
results = {}
for rate in (RATE_SLOW, RATE_FAST):
    for dep in ('depression', 'none'):
        results[(rate, dep)] = {'f': np.full(len(N_LIST), np.nan),   # placeholder
                                'se': np.full(len(N_LIST), np.nan)}  # placeholder

# Check (recommended, not required): the formula. Compute p x* for a regular
# train (the equation for x*_reg on the page) and draw (1 - p x*)^N over each
# set of points with plot_failures(..., style='-'). For a Poisson train the
# points should sit above it.

# TODO: the number of synapses needed: the smallest N whose failure fraction
# with depression is at most EPS, at each rate. Read it from every N if you
# have them, since N_LIST is coarse at large N. (Check: the formula gives
# N >= ln(EPS) / ln(1 - p x*).)
n_needed = {RATE_SLOW: np.nan, RATE_FAST: np.nan}   # placeholder

fig3, ax3 = plt.subplots(1, 2, figsize=(10, 4), sharey=True)
for k, rate in enumerate((RATE_SLOW, RATE_FAST)):
    r_dep = results[(rate, 'depression')]
    r_none = results[(rate, 'none')]
    plot_failures(ax3[k], N_LIST, r_dep['f'], r_dep['se'], style='o', label='with depression')
    plot_failures(ax3[k], N_LIST, r_none['f'], r_none['se'], style='s', label='no depression')
    # TODO: draw (1 - p)^N, the curve for no depression, here on ax3[k]. The
    # formula check goes here too.
    ax3[k].set_title('Regular train at %g Hz' % rate)
fig3.tight_layout()

print('Synapses needed for 1 percent failures: %s at %g Hz, %s at %g Hz'
      % (n_needed[RATE_SLOW], RATE_SLOW, n_needed[RATE_FAST], RATE_FAST))
if np.any(np.isnan(list(n_needed.values()))):
    print('Still to do: one synapse\'s response and expected_release (TODO 1), '
          'release_counts and failure_fraction (TODO 2), and the failures against N '
          'with depression, the curve for no depression and the synapses needed at '
          '5 and 50 Hz (TODO 3).')
else:
    print('Both counts filled in. Check them against the formula on the background page.')
plt.show()
