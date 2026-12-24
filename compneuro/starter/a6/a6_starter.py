# %%
# A6 starter: decoding a direction of motion from a noisy population
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for: A6 asks how many noisy neurons it takes to read out a
# stimulus reliably. This file gives you a population of direction-tuned
# model neurons with Poisson spike counts and a simple decoder, the
# population vector, so you can ask how the decoding error falls as the
# population grows, and what stops it falling.
#
# What it gives you:
#   - the parameters in the table on the A6 background page (r0 = 2
#     spikes/s, rmax = 30 spikes/s, kappa = 2, T = 0.2 s, N = 1, 2, 4, ...
#     1,024, 500 trials per size) and the input noise to try, 2 degrees;
#   - preferred_directions: N preferred directions evenly spaced around
#     the circle;
#   - tuning_curves: the von Mises rates f_i(theta) of every neuron;
#   - draw_counts: one trial of Poisson spike counts, with mean f_i(theta) T,
#     for whatever direction you tell it the neurons encode;
#   - population_vector: the decoder, atan2(sum n_i sin theta_i,
#     sum n_i cos theta_i). It returns NaN when there is no answer (no
#     spikes at all, or arrows that cancel exactly);
#   - wrap_angle: an angle or error wrapped onto -pi to pi;
#   - fisher_information: T sum f_i'^2 / f_i for independent Poisson
#     neurons, for the Cramer-Rao bound 1 / sqrt(I_F);
#   - two plotting helpers: plot_trial (one trial's counts against
#     preferred direction, with the true direction and any estimates) and
#     plot_error_curve (one RMS error curve against N on log-log axes);
#   - one trial of 64 neurons, decoded and plotted, and a check that the
#     mean counts match f_i(theta) T.
#
# What is left for you (the minimum):
#   1. decode_trials: run many trials at one population size, each with a
#      fresh random true direction, decode each from that one trial, deal
#      with the trials the population vector cannot answer, and return
#      the wrapped errors. Give it input noise: on each trial, one shift
#      delta, drawn from a normal distribution with standard deviation
#      sigma_delta, moves the direction that EVERY neuron encodes. The
#      error is still measured from the true direction, and the decoder
#      never sees delta.
#   2. The sweep: RMS error for every N in N_LIST, first with independent
#      noise only (sigma_delta = 0) and then with SIGMA_DELTA_DEG.
#   3. The plot: both curves against N, with the Cramer-Rao bound and the
#      error to expect with input noise, sqrt(sigma_delta^2 + 1 / I_F),
#      and where and why that curve stops getting better.
#   The places to write code are marked TODO.
#
# How to run it: in Jupyter on Cheaha, put this file beside your notebook
# and run  %run a6_starter.py , or open it and run it cell by cell (each
# cell begins "# %%"). From a terminal: python3 a6_starter.py
#
# Data: none. Everything is simulated. Needs numpy and matplotlib.
# A MATLAB version, a6_starter.m, does the same thing with the same names.
# Angles are in radians inside the code and in degrees on the plots; rates
# are in spikes/s and times in seconds.

# %% Setup
import numpy as np
import matplotlib.pyplot as plt

# %% Parameters (the table on the background page)
R0 = 2.0               # baseline rate, spikes/s
RMAX = 30.0            # peak rate above baseline, spikes/s
KAPPA = 2.0            # von Mises concentration (about 98 degrees wide at half height)
T_COUNT = 0.2          # counting window, s
N_LIST = 2 ** np.arange(11)    # 1, 2, 4, ..., 1024 neurons
N_TRIALS = 500         # trials per population size
SIGMA_DELTA_DEG = 2.0  # input noise to try: SD of the shift every neuron sees, degrees
SEED = 20270218        # seed for the random numbers, so a run can be repeated
DEG = 180 / np.pi      # degrees per radian


# %% The population
def preferred_directions(n):
    """N preferred directions (radians), evenly spaced, 2 pi / N apart, from 0."""
    return np.arange(n) * 2 * np.pi / n


def tuning_curves(theta, prefs, kappa=KAPPA, r0=R0, rmax=RMAX):
    """Mean rates f_i(theta) in spikes/s, von Mises tuning.

    theta can be one direction or an array of them (radians). The result
    has one row per direction and one column per neuron.
    """
    theta = np.atleast_1d(np.asarray(theta, dtype=float))
    d = theta[:, None] - np.asarray(prefs)[None, :]
    return r0 + rmax * np.exp(kappa * (np.cos(d) - 1))


def draw_counts(theta_encoded, prefs, rng, kappa=KAPPA, r0=R0, rmax=RMAX, t=T_COUNT):
    """One trial of Poisson spike counts, one per neuron, with mean f_i(theta) T.

    theta_encoded is the direction the neurons encode on this trial, in
    radians. Without input noise it is the true direction; with input
    noise it is the true direction plus that trial's shift delta.
    """
    if np.size(theta_encoded) != 1:
        raise ValueError('draw_counts makes one trial: give it one direction, and loop over trials.')
    rates = tuning_curves(theta_encoded, prefs, kappa, r0, rmax)[0]
    return rng.poisson(rates * t)


def population_vector(counts, prefs):
    """The population vector estimate (radians, 0 to 2 pi) from one trial.

    Returns NaN when the decoder has no answer: no spikes at all, or arrows
    that cancel exactly. What to do then is up to you (TODO 1).
    """
    counts = np.asarray(counts, dtype=float)
    x = np.sum(counts * np.cos(prefs))
    y = np.sum(counts * np.sin(prefs))
    tot = np.sum(counts)
    # cos and sin of 90 and 180 degrees are not exactly 0 in floating point,
    # so test "the arrows cancel" with a tolerance.
    if tot == 0 or (abs(x) < 1e-9 * tot and abs(y) < 1e-9 * tot):
        return np.nan
    return np.mod(np.arctan2(y, x), 2 * np.pi)


def wrap_angle(a):
    """An angle or error wrapped onto -pi to pi: atan2(sin a, cos a)."""
    return np.arctan2(np.sin(a), np.cos(a))


def fisher_information(theta, prefs, kappa=KAPPA, r0=R0, rmax=RMAX, t=T_COUNT):
    """Fisher information (per radian squared) of independent Poisson neurons.

    I_F(theta) = T sum_i f_i'(theta)^2 / f_i(theta), so the Cramer-Rao bound
    on the RMS error is 1 / sqrt(I_F) radians. With evenly spaced preferred
    directions and N of 8 or more it hardly depends on theta. theta is one
    direction: call it once for each direction.
    """
    if np.size(theta) != 1:
        raise ValueError('fisher_information takes one direction at a time.')
    d = theta - np.asarray(prefs)
    g = np.exp(kappa * (np.cos(d) - 1))
    f = r0 + rmax * g
    df = -rmax * kappa * np.sin(d) * g
    return t * np.sum(df ** 2 / f)


# %% Plotting helpers
def plot_trial(ax, counts, prefs, theta_true, estimates=None, kappa=KAPPA, r0=R0, rmax=RMAX, t=T_COUNT):
    """One trial: a bar per neuron at its preferred direction, the mean count
    the tuning curves predict for the true direction, a line at the true
    direction, and a dashed line at each estimate in the dict estimates
    (name -> radians; NaN estimates are skipped)."""
    prefs_deg = np.asarray(prefs) * DEG
    width = max(360 / len(prefs) * 0.8, 1.0)
    ax.bar(prefs_deg, counts, width=width, color='0.6', label='spike count')
    grid = np.linspace(0, 2 * np.pi, 721)
    # the mean count of a neuron whose preferred direction is at each grid point
    mean = r0 + rmax * np.exp(kappa * (np.cos(theta_true - grid) - 1))
    ax.plot(grid * DEG, mean * t, 'k-', lw=1, label='mean count, f(theta) T')
    ax.axvline(np.mod(theta_true, 2 * np.pi) * DEG, color='k', lw=1.5, label='true direction')
    styles = ['C0', 'C3', 'C2', 'C1']
    for k, (name, est) in enumerate((estimates or {}).items()):
        if np.isfinite(est):
            ax.axvline(est * DEG, color=styles[k % len(styles)], ls='--', lw=1.5, label=name)
    ax.set_xlim(0, 360)
    ax.set_xticks(np.arange(0, 361, 90))
    ax.set_xlabel('preferred direction (degrees)')
    ax.set_ylabel('spike count')
    ax.legend(fontsize=8, loc='upper right')


def plot_error_curve(ax, n_list, rms_deg, style='o-', label=None):
    """One RMS error curve (degrees) against the number of neurons, on
    log-log axes, with the error of guessing at random (360 / sqrt(12),
    about 104 degrees) as a dotted line. NaN points are left out, so a
    curve you have not computed yet draws nothing. Call it once per curve
    on the same axes; add ax.legend() at the end."""
    n_list = np.asarray(n_list, dtype=float)
    rms_deg = np.asarray(rms_deg, dtype=float)
    ok = np.isfinite(rms_deg) & (rms_deg > 0)
    if np.any(ok):
        ax.plot(n_list[ok], rms_deg[ok], style, ms=4, label=label)
    chance = 360 / np.sqrt(12)
    if not any(l.get_label() == 'random guess' for l in ax.get_lines()):
        ax.plot([0.8, 1300], [chance, chance], ':', color='0.5', label='random guess')
    ax.set_xscale('log')
    ax.set_yscale('log')
    ax.set_xlim(0.8, 1300)
    ax.set_ylim(0.3, 200)
    ax.set_xlabel('number of neurons, N')
    ax.set_ylabel('RMS error (degrees)')


# %% One trial, decoded with the population vector
rng = np.random.default_rng(SEED)
n_show = 64
prefs = preferred_directions(n_show)
theta_true = 90 / DEG
counts = draw_counts(theta_true, prefs, rng)
est_pv = population_vector(counts, prefs)
print('One trial of %d neurons: %d spikes, true direction %.1f deg, population vector %.1f deg (error %+.1f deg)'
      % (n_show, counts.sum(), theta_true * DEG, est_pv * DEG, wrap_angle(est_pv - theta_true) * DEG))
print('Cramer-Rao bound with %d neurons: %.1f deg' % (n_show, DEG / np.sqrt(fisher_information(theta_true, prefs))))

fig, ax = plt.subplots(figsize=(7, 3.5))
plot_trial(ax, counts, prefs, theta_true, {'population vector': est_pv})
ax.set_title('One trial, %d neurons' % n_show)
fig.tight_layout()

# %% Check: the mean counts match f_i(theta) T
# Many trials at one direction; each neuron's average count should sit on
# its mean, and its variance should equal its mean (Poisson).
many = np.array([draw_counts(theta_true, prefs, rng) for _ in range(2000)])
expected = tuning_curves(theta_true, prefs)[0] * T_COUNT
print('Check: largest gap between mean count and f(theta) T is %.3f spikes (counts up to %.1f); '
      'variance / mean = %.2f on average'
      % (np.max(np.abs(many.mean(0) - expected)), expected.max(), np.mean(many.var(0) / expected)))


# %% TODO 1: decode many trials at one population size
def decode_trials(n, n_trials, sigma_delta, rng):
    """Wrapped decoding errors (radians), one per trial, at population size n.

    TODO: write this. For each of n_trials trials:
      - draw a fresh true direction uniformly from 0 to 2 pi;
      - draw one shift delta from a normal distribution with standard
        deviation sigma_delta (radians; 0 means no input noise) and let
        the whole population encode theta + delta (draw_counts);
      - decode with population_vector. It returns NaN on trials it cannot
        answer (with 1 neuron about 3 trials in 10 have no spikes): decide
        what to do, for example guess at random, and count these trials;
      - keep the error wrap_angle(estimate - theta), measured from the
        TRUE direction, not from theta + delta.
    Return the n_trials errors, and print the count of trials with no answer.
    Until it is written it returns NaN, so the curves below stay empty.
    """
    return np.full(n_trials, np.nan)   # placeholder


# %% TODO 2: the error against the number of neurons
rms_indep = np.full(len(N_LIST), np.nan)   # RMS error (degrees), independent noise only
rms_input = np.full(len(N_LIST), np.nan)   # RMS error (degrees), with input noise
# TODO: for each N in N_LIST, call decode_trials with N_TRIALS trials, once
# with sigma_delta = 0 and once with SIGMA_DELTA_DEG / DEG, and store the
# root-mean-square of the errors, in degrees, in rms_indep and rms_input.
# Use the generator rng made above, so the run repeats. This takes a few
# seconds.


# %% TODO 3: the plot
fig, ax = plt.subplots(figsize=(6, 4.5))
plot_error_curve(ax, N_LIST, rms_indep, 'o-', 'independent noise')
plot_error_curve(ax, N_LIST, rms_input, 's-', 'input noise, %.0f deg' % SIGMA_DELTA_DEG)
# TODO: add the Cramer-Rao bound, 1 / sqrt(I_F) in degrees, for every N
# (fisher_information), and the error you expect with input noise,
# sqrt(sigma_delta^2 + 1 / I_F), which flattens toward the floor,
# sigma_delta. I_F is per radian squared, so keep sigma_delta in radians
# until the end and convert the result to degrees. For N of 8 or more I_F barely depends on
# the direction; below that it does, and at 0 deg it is 0 (or about 1e-33,
# from rounding) for N = 1 and 2, which makes the bound infinite or absurdly large. Decide what to use there. Then mark where
# the curve with input noise stops getting better, and say in your report
# why no number of neurons gets below it.
ax.set_title('Decoding error against population size')
ax.legend(fontsize=8, loc='lower left')
fig.tight_layout()

if np.all(np.isnan(rms_indep)):
    print('Still to do: decode_trials with input noise (TODO 1), the sweep over N with and '
          'without input noise (TODO 2), and the plot with the bound and the floor (TODO 3).')
else:
    for n, a, b in zip(N_LIST, rms_indep, rms_input):
        print('N = %4d: RMS error %.2f deg independent, %.2f deg with input noise' % (n, a, b))

plt.show()
