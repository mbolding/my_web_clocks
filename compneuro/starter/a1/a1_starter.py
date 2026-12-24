# A1 starter: an integrate-and-fire neuron and spike-timing reliability
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   Repeating Mainen and Sejnowski (1995) on a model neuron: does a neuron
#   fire at the same moments every time it gets the same input? You compare a
#   constant input with a frozen, fluctuating input, 20 trials each.
#
# What it gives you
#   - The model parameters from the background page (the same as the demo).
#   - The two inputs: a constant current and a frozen noisy current (an
#     Ornstein-Uhlenbeck process with a 5 ms correlation time, made once from
#     a fixed seed). Inputs are in millivolts: current times membrane
#     resistance, R*I. Python, MATLAB and GNU Octave each draw different
#     random numbers from the same seed, so each makes a different frozen
#     input. Its sd comes out near SIGMA_IN but not exactly on it (9.27 mV
#     here, 10.37 mV in Octave), and your rates and reliability numbers will
#     differ a little from those of a classmate who uses another one.
#   - A loop that runs 20 trials of each input through your neuron.
#   - A spike raster plot, with the two conditions side by side, and a check
#     of your neuron against the firing-rate formula on the background page.
#
# What is left for you (the minimum)
#   1. simulate_lif: your own leaky integrate-and-fire neuron, with a small
#      intrinsic noise that is new on every trial. Until you write it, it
#      returns no spikes, so the rasters are empty.
#   2. reliability_corr: one number for how reliable the timing is. Until you
#      write it, it returns NaN. For A1 a simpler number is also accepted:
#      the spread (standard deviation) of the first spike's time across the
#      trials, which you can return from reliability_corr instead (a smaller
#      number then means more reliable). The background page explains both.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a1_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a1_starter.py
#   It needs numpy and matplotlib only.
#
# Data it expects
#   None. Both inputs are made here.

# %% Imports and parameters
import numpy as np
import matplotlib.pyplot as plt

E_L = -65.0        # resting (leak reversal) potential, mV
V_TH = -50.0       # threshold, mV
V_RESET = -65.0    # reset, mV
T_REF = 2.0        # refractory period, ms
TAU_M = 20.0       # membrane time constant, ms
SIGMA_INT = 0.4    # intrinsic (private) noise, mV; new on every trial

DT = 0.1           # time step, ms
T_MAX = 1000.0     # length of one trial, ms
N_STEPS = int(round(T_MAX / DT))
t = np.arange(N_STEPS) * DT   # time of each step, ms

N_TRIALS = 20
MU = 16.0          # mean input R*I, mV (threshold is reached at V_TH - E_L = 15 mV)
SIGMA_IN = 10.0    # size of the input fluctuation, mV
TAU_S = 5.0        # correlation time of the input fluctuation, ms
KERNEL_WIDTH = 2.0 # width (standard deviation) of the Gaussian bump for reliability, ms
NUMBER_NAME = 'R'  # the raster titles' name for your reliability number; if you use the
                   # first spike's spread, change it to 'first-spike SD in ms' (smaller is better)

SEED_INPUT = 20270114   # the frozen input: the same on every trial
SEED_INTRINSIC = 1      # the neuron's own noise: one generator, drawn from afresh on every trial


# %% The two inputs (given)
def make_constant_input(mu, n_steps):
    """A constant input of mu mV at every step."""
    return np.full(n_steps, mu)


def make_frozen_input(mu, sigma, tau_s, n_steps, dt, seed):
    """mu plus sigma times an Ornstein-Uhlenbeck process with unit variance and
    correlation time tau_s (ms). The seed fixes it, so calling this once and
    reusing the result gives the same input on every trial."""
    rng = np.random.default_rng(seed)
    a = np.exp(-dt / tau_s)
    b = np.sqrt(1.0 - a * a)
    x = np.empty(n_steps)
    v = rng.standard_normal()
    for i in range(n_steps):
        v = a * v + b * rng.standard_normal()
        x[i] = v
    return mu + sigma * x


I_const = make_constant_input(MU, N_STEPS)
I_frozen = make_frozen_input(MU, SIGMA_IN, TAU_S, N_STEPS, DT, SEED_INPUT)
print(f'Inputs made: constant {MU:.1f} mV; frozen noise mean {I_frozen.mean():.2f} mV, '
      f'sd {I_frozen.std():.2f} mV.')


# %% Your neuron
def simulate_lif(I, dt, tau_m, sigma_int, rng):
    """Run one trial of a leaky integrate-and-fire neuron.

    I          input R*I at every step, mV (an array of length n_steps)
    dt         time step, ms
    tau_m      membrane time constant, ms
    sigma_int  size of the intrinsic noise, mV
    rng        a numpy random generator for the intrinsic noise
               (rng.standard_normal() gives one standard normal number)

    Returns a 1-D numpy array of spike times in ms.
    """
    # TODO: write your leaky integrate-and-fire neuron here.
    #   Start at V = E_L. At each step, take one Euler step of
    #   tau_m dV/dt = -(V - E_L) + I, plus the intrinsic noise
    #   sigma_int * sqrt(2 dt / tau_m) * (a standard normal number).
    #   If V reaches V_TH, record the time, set V to V_RESET and hold it there
    #   for T_REF ms. The equations are on the background page.
    #   Test it first with sigma_int = 0 and the rate check below.
    spike_times = np.array([])   # placeholder: no spikes yet
    return spike_times


# %% Run 20 trials of each input (given)
def run_trials(I, n_trials, rng):
    """The same input I on every trial; the intrinsic noise comes from rng,
    which keeps drawing new numbers, so it is different on every trial."""
    return [simulate_lif(I, DT, TAU_M, SIGMA_INT, rng) for _ in range(n_trials)]


rng_int = np.random.default_rng(SEED_INTRINSIC)
spikes_const = run_trials(I_const, N_TRIALS, rng_int)
spikes_frozen = run_trials(I_frozen, N_TRIALS, rng_int)


def mean_rate(spike_trains, t_max):
    """Mean firing rate over trials, in spikes per second."""
    return np.mean([len(s) for s in spike_trains]) / (t_max / 1000.0)


rate_const = mean_rate(spikes_const, T_MAX)
rate_frozen = mean_rate(spikes_frozen, T_MAX)
print(f'Mean rate: constant {rate_const:.1f} Hz, frozen noise {rate_frozen:.1f} Hz.')


# %% Check your neuron against the formula (given)
def rate_theory(RI, tau_m):
    """Firing rate (Hz) for a constant input RI with no noise, from the
    background page: T_ISI = t_ref + tau_m ln(RI / (RI - (V_th - E_L)))."""
    gap = V_TH - E_L
    if RI <= gap:
        return 0.0
    return 1000.0 / (T_REF + tau_m * np.log(RI / (RI - gap)))


rng_check = np.random.default_rng(0)
for RI in (16.0, 20.0, 30.0):
    s = simulate_lif(make_constant_input(RI, N_STEPS), DT, TAU_M, 0.0, rng_check)
    rate = 1000.0 / np.mean(np.diff(s)) if len(s) > 1 else 0.0   # from the mean interval, Hz
    print(f'  constant {RI:4.1f} mV, no noise: your neuron {rate:5.1f} Hz, '
          f'formula {rate_theory(RI, TAU_M):5.1f} Hz')


# %% Reliability
def reliability_corr(spike_trains, t_max, width, dt=DT):
    """One number for how reliable the spike timing is across trials.

    spike_trains  a list of arrays of spike times (ms), one per trial
    t_max         length of a trial, ms
    width         width of the Gaussian bump put at every spike, ms

    Returns a single number: 1 when every trial spikes at the same moments.
    """
    # TODO: compute the reliability here. The background page describes the
    #   measure of Schreiber and colleagues (2003): smooth each spike train
    #   with a Gaussian of standard deviation `width`, then average the cosine
    #   of the angle between every pair of trials. Decide what to do with a
    #   trial that has no spikes, and say so in your report.
    #   For A1 you may instead return a simpler number from here: the standard
    #   deviation (ms) of the first spike's time across the trials. Check on the
    #   raster that it is the same event on every trial, and say in your README
    #   which number you used.
    return np.nan   # placeholder: not computed yet


R_const = reliability_corr(spikes_const, T_MAX, KERNEL_WIDTH)
R_frozen = reliability_corr(spikes_frozen, T_MAX, KERNEL_WIDTH)
print(f'Reliability: constant {R_const:.3f}, frozen noise {R_frozen:.3f}.')


# %% Plot the inputs and the two rasters side by side (given)
def plot_raster(ax, spike_trains, title):
    """One row per trial, a tick at every spike."""
    for k, s in enumerate(spike_trains):
        ax.vlines(s, k + 0.6, k + 1.4, color='k', linewidth=0.8)
    ax.set_xlim(0, T_MAX)
    ax.set_ylim(0.4, len(spike_trains) + 0.6)
    ax.set_yticks([1] + list(range(5, len(spike_trains) + 1, 5)))
    ax.set_xlabel('Time (ms)')
    ax.set_ylabel('Trial')
    ax.set_title(title)


def label(name, rate, R):
    rtxt = 'R not computed yet' if np.isnan(R) else f'{NUMBER_NAME} = {R:.2f}'
    return f'{name}: {rate:.1f} Hz, {rtxt}'


fig, axes = plt.subplots(2, 2, figsize=(11, 6), sharex=True, sharey='row',
                         gridspec_kw={'height_ratios': [1, 2.2]})
for col, (I, name) in enumerate([(I_const, 'Constant input'), (I_frozen, 'Frozen noise')]):
    ax = axes[0, col]
    ax.plot(t, I, color='tab:blue', linewidth=0.7)
    ax.axhline(V_TH - E_L, color='gray', linestyle=':', linewidth=1)
    ax.set_ylabel('Input R*I (mV)')
    ax.set_title(name)
spikes = [(spikes_const, rate_const, R_const, 'Constant input'),
          (spikes_frozen, rate_frozen, R_frozen, 'Frozen noise')]
for col, (st, rate, R, name) in enumerate(spikes):
    plot_raster(axes[1, col], st, label(name, rate, R))
fig.tight_layout()
# To save the figure as a picture file, remove the # from the next line:
# fig.savefig('a1_rasters.png', dpi=150)
plt.show()


# %% What is left
todo = []
if sum(len(s) for s in spikes_const + spikes_frozen) == 0:
    todo.append('write simulate_lif (the rasters are empty)')
if np.isnan(R_const) or np.isnan(R_frozen):
    todo.append('write reliability_corr, or your own simpler number (no reliability number yet)')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('Both parts written. Check the rates against the formula, then compare the two rasters.')
