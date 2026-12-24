# %%
# A2 starter: Hodgkin-Huxley with stochastic channels
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for: A2 asks how big a patch of membrane must be before its
# spikes come at dependable times when every ion channel opens and closes at
# random. This file gives you the model to ask that with.
#
# What it gives you:
#   - the squid-axon Hodgkin-Huxley model with rest at -65 mV, the parameters
#     and rate functions on the A2 background page (0/0 points caught);
#   - hh_deterministic: the smooth model, Euler-stepped at dt = 0.01 ms;
#   - hh_stochastic: the same patch with its gates replaced by a finite number
#     of random channels (5 potassium states, 8 sodium states), stepped with
#     binomial draws as the page's "Building it" section describes. It runs
#     several trials at once, each with its own random channels, and can make
#     both kinds of channel random or only one;
#   - step_input (the assignment's protocol: 50 ms at zero, then a step),
#     find_spikes (upward crossings of 0 mV), and two plotting helpers;
#   - a check that the deterministic model fires about 2 ms after the step,
#     and one stochastic trial drawn over it.
#
# What is left for you (the minimum): run a small patch and a large patch
# (say 100 and 1,000 square micrometers) through the same input, 20 trials
# each; plot a few voltage traces of each; find each trial's first spike
# after the step; and measure the jitter (its standard deviation across
# trials, and a robust spread, the interquartile range divided by 1.35).
# The places to write code are marked TODO.
#
# How to run it: in Jupyter on Cheaha, put this file beside your notebook and
# run  %run a2_starter.py , or open it and run it cell by cell (each cell
# begins "# %%"). From a terminal: python3 a2_starter.py
#
# Data: none. Everything is simulated. Needs numpy and matplotlib.
# A MATLAB version, a2_starter.m, does the same thing with the same names.

# %% Setup
import numpy as np
import matplotlib.pyplot as plt

# %% Parameters (the table on the background page)
CM = 1.0                  # membrane capacitance, uF/cm^2
G_NA, E_NA = 120.0, 50.0  # mS/cm^2, mV
G_K, E_K = 36.0, -77.0
G_L, E_L = 0.3, -54.4
RHO_NA, RHO_K = 60, 18    # channels per square micrometer
V_REST = -65.0            # mV
DT = 0.01                 # ms
T_HOLD, T_END = 50.0, 150.0   # ms: hold at zero current, then the step until T_END
I_STEP = 10.0             # uA/cm^2, the step current (per unit area, whatever the patch size)


# %% Rate functions, per ms, with V in mV. They take numbers or arrays.
def _ratio(x):
    """0.1 x / (1 - exp(-0.1 x)), which is 1 at x = 0 (the 0/0 point)."""
    x = np.asarray(x, dtype=float)
    small = np.abs(x) < 1e-7
    xs = np.where(small, 1.0, x)
    return np.where(small, 1.0, 0.1 * xs / (1.0 - np.exp(-0.1 * xs)))


def hh_rates(V):
    """Return alpha_n, beta_n, alpha_m, beta_m, alpha_h, beta_h at voltage V."""
    an = 0.1 * _ratio(V + 55)          # 0.01 (V+55) / (1 - exp(-0.1 (V+55))); 0.1 at -55 mV
    bn = 0.125 * np.exp(-0.0125 * (V + 65))
    am = _ratio(V + 40)                # 0.1 (V+40) / (1 - exp(-0.1 (V+40))); 1 at -40 mV
    bm = 4.0 * np.exp(-0.0556 * (V + 65))
    ah = 0.07 * np.exp(-0.05 * (V + 65))
    bh = 1.0 / (1.0 + np.exp(-0.1 * (V + 35)))
    return an, bn, am, bm, ah, bh


def hh_steady(V):
    """Steady-state gate values n, m, h at voltage V."""
    an, bn, am, bm, ah, bh = hh_rates(V)
    return an / (an + bn), am / (am + bm), ah / (ah + bh)


# %% The input: the assignment's protocol
def step_input(t, t_on=T_HOLD, amp=I_STEP):
    """Zero current until t_on (ms), then amp (uA/cm^2)."""
    return np.where(t >= t_on, amp, 0.0)


# %% The deterministic model
def hh_deterministic(t, I):
    """Euler-step the smooth Hodgkin-Huxley model.

    t: time points (ms), evenly spaced; I: input current at each (uA/cm^2).
    Each step updates the gates first and then the voltage with the new
    gates, the same order hh_stochastic uses. Returns V (mV) at each t.
    """
    dt = t[1] - t[0]
    n, m, h = hh_steady(V_REST)
    V = np.empty(len(t))
    V[0] = V_REST
    for i in range(len(t) - 1):
        an, bn, am, bm, ah, bh = hh_rates(V[i])
        n += dt * (an * (1 - n) - bn * n)
        m += dt * (am * (1 - m) - bm * m)
        h += dt * (ah * (1 - h) - bh * h)
        I_ion = (G_NA * m**3 * h * (V[i] - E_NA) + G_K * n**4 * (V[i] - E_K)
                 + G_L * (V[i] - E_L))
        V[i + 1] = V[i] + dt * (I[i] - I_ion) / CM
    return V


# %% The stochastic model
def _start_counts(rng, N, probs, n_trials):
    """Channels per state at the start, drawn from the resting probabilities."""
    return rng.multinomial(N, probs / probs.sum(), size=n_trials)


def hh_stochastic(t, I, area, n_trials=1, seed=0, which='both'):
    """The same patch with a finite number of random channels.

    area: patch area in square micrometers, so it has round(60 area) sodium
      and round(18 area) potassium channels.
    n_trials: trials run side by side, each with its own random channels.
    seed: seed for the random numbers, so a run can be repeated.
    which: 'both' (both kinds random), 'na' (sodium random, potassium
      smooth) or 'k' (potassium random, sodium smooth).
    Returns V, an array of shape (n_trials, len(t)) in mV.

    Potassium channels are counted in 5 states, K[:, k] with k = 0 to 4 open
    n gates; only k = 4 conducts. Sodium channels are counted in 8 states,
    Na[:, h, k] with k = 0 to 3 open m gates and h = 0 or 1 for the h gate;
    only h = 1, k = 3 conducts. In each step a channel in a state moves to a
    neighbor with probability (rate at the voltage at the start of the step)
    times dt. The moves out of each state are one multinomial draw, done as a
    chain of binomial draws, all from the counts at the start of the step;
    then the voltage is stepped with the new open fractions.
    """
    rng = np.random.default_rng(seed)
    dt = t[1] - t[0]
    N_na = int(round(RHO_NA * area))
    N_k = int(round(RHO_K * area))
    n0, m0, h0 = hh_steady(V_REST)
    rand_na = which in ('both', 'na')
    rand_k = which in ('both', 'k')

    # Starting counts from the resting probabilities (binomial in each gate).
    kk = np.arange(5)
    pk = np.array([1, 4, 6, 4, 1], float) * n0**kk * (1 - n0)**(4 - kk)
    K = _start_counts(rng, N_k, pk, n_trials)                        # (trials, 5)
    km = np.arange(4)
    pm = np.array([1, 3, 3, 1], float) * m0**km * (1 - m0)**(3 - km)
    pna = np.concatenate([pm * (1 - h0), pm * h0])                    # h = 0, then h = 1
    Na = _start_counts(rng, N_na, pna, n_trials).reshape(n_trials, 2, 4)
    # The smooth gates, used for whichever kind is not random.
    n = np.full(n_trials, n0)
    m = np.full(n_trials, m0)
    h = np.full(n_trials, h0)

    up_k, dn_k = 4 - kk, kk          # how many n gates can open, can close
    up_m, dn_m = 3 - km, km          # the same for the m gates

    V = np.empty((n_trials, len(t)))
    V[:, 0] = V_REST
    for i in range(len(t) - 1):
        v = V[:, i]
        an, bn, am, bm, ah, bh = hh_rates(v)
        if rand_k:
            p_up = np.clip(up_k * (an * dt)[:, None], 0, 1)
            p_dn = np.clip(dn_k * (bn * dt)[:, None], 0, 1)
            go_up = rng.binomial(K, p_up)
            go_dn = rng.binomial(K - go_up, np.clip(p_dn / (1 - p_up), 0, 1))
            K = K - go_up - go_dn
            K[:, 1:] += go_up[:, :-1]
            K[:, :-1] += go_dn[:, 1:]
            frac_k = K[:, 4] / N_k if N_k > 0 else np.zeros(n_trials)
        else:
            n = n + dt * (an * (1 - n) - bn * n)
            frac_k = n**4
        if rand_na:
            a_m, b_m = (am * dt)[:, None, None], (bm * dt)[:, None, None]
            p_up = np.clip(up_m * a_m, 0, 1) * np.ones((1, 2, 1))
            p_dn = np.clip(dn_m * b_m, 0, 1) * np.ones((1, 2, 1))
            # h gate: opens at alpha_h when shut (h = 0), closes at beta_h when open (h = 1).
            p_h = np.stack([np.repeat((ah * dt)[:, None], 4, 1),
                            np.repeat((bh * dt)[:, None], 4, 1)], axis=1)
            go_up = rng.binomial(Na, p_up)
            left = Na - go_up
            go_dn = rng.binomial(left, np.clip(p_dn / (1 - p_up), 0, 1))
            left = left - go_dn
            go_h = rng.binomial(left, np.clip(p_h / (1 - p_up - p_dn), 0, 1))
            Na = left - go_h
            Na[:, :, 1:] += go_up[:, :, :-1]
            Na[:, :, :-1] += go_dn[:, :, 1:]
            Na += go_h[:, ::-1, :]
            frac_na = Na[:, 1, 3] / N_na if N_na > 0 else np.zeros(n_trials)
        else:
            m = m + dt * (am * (1 - m) - bm * m)
            h = h + dt * (ah * (1 - h) - bh * h)
            frac_na = m**3 * h
        I_ion = (G_NA * frac_na * (v - E_NA) + G_K * frac_k * (v - E_K)
                 + G_L * (v - E_L))
        V[:, i + 1] = v + dt * (I[i] - I_ion) / CM
    return V


# %% Spike detection
def find_spikes(t, V, threshold=0.0, rearm=-20.0):
    """Spike times (ms) in one voltage trace: upward crossings of threshold,
    interpolated between samples. After a spike, another is counted only once
    the voltage has fallen back below rearm."""
    times = []
    armed = True
    for i in range(len(V) - 1):
        if armed and V[i] < threshold <= V[i + 1]:
            times.append(t[i] + (threshold - V[i]) / (V[i + 1] - V[i]) * (t[i + 1] - t[i]))
            armed = False
        if V[i + 1] < rearm:
            armed = True
    return np.array(times)


# %% Plotting helpers
def plot_traces(ax, t, V, V_det=None, window=(40, 80), n_show=5, title=''):
    """Draw up to n_show trials of V (trials by time) in gray, and the
    deterministic trace V_det on top, between the times in window (ms)."""
    V = np.atleast_2d(V)
    sel = (t >= window[0]) & (t <= window[1])
    for k in range(min(n_show, V.shape[0])):
        ax.plot(t[sel], V[k, sel], color='0.6', lw=0.8)
    if V_det is not None:
        ax.plot(t[sel], V_det[sel], color='C0', lw=1.5, label='deterministic')
        ax.legend(loc='upper right', fontsize=8)
    ax.axvline(T_HOLD, color='0.8', ls=':', lw=1)
    ax.set_xlabel('time (ms)')
    ax.set_ylabel('V (mV)')
    ax.set_title(title)


def plot_raster(ax, spike_lists, t_on=T_HOLD, t_end=T_END, title=''):
    """One row per trial, a tick per spike. spike_lists is a list of arrays."""
    for k, s in enumerate(spike_lists):
        ax.plot(s, np.full(len(s), k + 1), '|', color='k', ms=6)
    ax.axvspan(0, t_on, color='0.92', lw=0)
    ax.set_xlim(0, t_end)
    ax.set_ylim(0.3, max(len(spike_lists), 1) + 0.7)
    ax.set_xlabel('time (ms)')
    ax.set_ylabel('trial')
    ax.set_title(title)


# %% Check the deterministic model
t = np.arange(0, T_END + DT / 2, DT)
I = step_input(t)
V_det = hh_deterministic(t, I)
s_det = find_spikes(t, V_det)
print('Deterministic model: V at 49.99 ms = %.2f mV (rest should be near -65)' % V_det[int(round(49.99 / DT))])
if len(s_det):
    after = s_det[s_det > T_HOLD]
    rate = (len(after) - 1) / (after[-1] - after[0]) * 1000 if len(after) > 1 else 0
    print('  first spike %.2f ms after the step (about 2 ms expected), then %.0f spikes/s (about 70 expected)'
          % (after[0] - T_HOLD, rate))

# %% One stochastic trial, as a check that the option works
AREA_EXAMPLE = 300.0   # square micrometers: 18,000 sodium and 5,400 potassium channels
V_one = hh_stochastic(t, I, AREA_EXAMPLE, n_trials=1, seed=1)
s_one = find_spikes(t, V_one[0])
print('One stochastic trial at %g um^2: %d spikes, the first at %.2f ms'
      % (AREA_EXAMPLE, len(s_one), s_one[0] if len(s_one) else np.nan))

fig, ax = plt.subplots(2, 1, figsize=(8, 6))
plot_traces(ax[0], t, V_one, V_det, window=(0, T_END),
            title='One stochastic trial at %g $\\mu$m$^2$ over the deterministic model' % AREA_EXAMPLE)
plot_traces(ax[1], t, V_one, V_det, window=(40, 80), title='Zoomed in on the step')
fig.tight_layout()


# %% TODO 1: the first spike after the step
def first_spike_after(spikes, t_on=T_HOLD):
    """Return the time (ms) of the first spike at or after t_on, or nan if none.

    TODO: write this. spikes is an array of spike times from find_spikes.
    Decide what to do with a trial that fired on its own just before t_on
    (see "What to watch for" on the background page), and say so in your report.
    """
    return np.nan   # placeholder: replace with your code


# %% TODO 2: a small patch and a large patch under the same input
SMALL_AREA = 100.0    # square micrometers (6,000 sodium, 1,800 potassium channels)
LARGE_AREA = 1000.0
N_TRIALS = 20
# TODO: run hh_stochastic for SMALL_AREA and for LARGE_AREA, N_TRIALS trials
# each, with the same input I and different seeds. With n_trials=20 all 20
# trials run together; expect a few seconds per patch size.
V_small = np.full((0, len(t)), np.nan)   # placeholder: replace with your run
V_large = np.full((0, len(t)), np.nan)   # placeholder: replace with your run

# TODO: plot a few traces of each, small above large, with plot_traces
# (deterministic on top).

# %% TODO 3: the jitter
# TODO: for each patch size, find the spikes in each trial (find_spikes) and
# draw them as a raster (plot_raster). Then find the first spike after the
# step (first_spike_after), and then the jitter: the standard deviation of
# those times across trials (np.std(..., ddof=1)) and the robust spread, the
# interquartile range divided by 1.35. If you marked a trial as left out
# with nan, remove the nans first, x = x[~np.isnan(x)], and report how many
# trials are left. Count the trials that fired during the hold, too.
jitter_small = np.nan   # placeholder
jitter_large = np.nan   # placeholder
print('Jitter (SD of first spike after the step): small %s ms, large %s ms'
      % (jitter_small, jitter_large))

if np.isnan(jitter_small) or np.isnan(jitter_large):
    print('Still to do: first_spike_after (TODO 1), the small and large patch runs '
          'and their plots (TODO 2), and the jitter of each (TODO 3).')
else:
    print('Both jitters measured. Compare them with the ranges under "Measuring jitter" on the background page.')
plt.show()
