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
#     resistance, R*I.
#   - A neuron whose voltage already moves the way it should: it leaks, it
#     follows its input, and it has a little noise of its own. What it cannot
#     do yet is spike.
#   - A picture of its voltage, a check of its firing rate against the formula
#     on the background page, a loop that runs 20 trials of each input, and
#     the two rasters side by side.
#
# What is left for you (the minimum), in three steps
#   1. The spike: when the voltage reaches threshold, record the time and
#      reset the voltage.
#   2. The refractory period: after a spike, hold the voltage at reset for 2 ms.
#   3. first_spike_spread: one number for how reliable the timing is.
#   Do them in order, and run the file after each one. Every place you need to
#   write code is marked TODO, and the last line printed says what is left.
#   A slot marked STRETCH is for the stretch goal and can stay as it is.
#
# Python, MATLAB and GNU Octave each draw different random numbers from the
# same seed, so each makes a different frozen input, and your numbers will
# differ a little from those of a classmate who uses another one.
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
KERNEL_WIDTH = 2.0 # STRETCH: width (sd) of the bump in reliability_corr, ms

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


# %% Your neuron (steps 1 and 2)
def simulate_lif(I, dt, tau_m, sigma_int, rng):
    """Run one trial of a leaky integrate-and-fire neuron.

    I          input R*I at every step, mV (an array, one number per step)
    dt         time step, ms
    tau_m      membrane time constant, ms
    sigma_int  size of the neuron's own noise, mV (0 turns it off)
    rng        a numpy random generator, which makes that noise

    Returns the spike times (ms) and the voltage at every step (mV).
    """
    noise_size = sigma_int * np.sqrt(2 * dt / tau_m)   # explained on the background page
    n_ref = int(round(T_REF / dt))   # the refractory period, counted in steps
    V = E_L                          # start at rest
    wait = 0                         # steps still to wait after a spike (for step 2)
    spike_times = []                 # an empty list, to add spike times to
    V_trace = np.empty(len(I))       # the voltage at every step, for the picture

    for i in range(len(I)):
        # Given: one small step of tau_m dV/dt = -(V - E_L) + R*I, plus the noise.
        V = V + (dt / tau_m) * (-(V - E_L) + I[i]) + noise_size * rng.standard_normal()

        # TODO step 2, the refractory period. (Do step 1, below, first.)
        #   Here: if wait is more than 0, set V to V_RESET and take 1 off wait.
        #   Then, inside the if of step 1, also set wait to n_ref.

        # TODO step 1, the spike. If V is at or above V_TH:
        #   - add the time to the list, with spike_times.append((i + 1) * dt)
        #   - set V back to V_RESET

        V_trace[i] = V

    return np.array(spike_times), V_trace


# %% Look at one neuron, and check it against the formula (given)
def rate_theory(RI, tau_m):
    """Firing rate (Hz) for a constant input RI with no noise, from the
    background page: T_ISI = t_ref + tau_m ln(RI / (RI - (V_th - E_L)))."""
    gap = V_TH - E_L
    if RI <= gap:
        return 0.0
    return 1000.0 / (T_REF + tau_m * np.log(RI / (RI - gap)))


rng_check = np.random.default_rng(0)
rates_ok = True
for RI in (16.0, 20.0, 30.0):
    s, _ = simulate_lif(make_constant_input(RI, N_STEPS), DT, TAU_M, 0.0, rng_check)
    rate = 1000.0 / np.mean(np.diff(s)) if len(s) > 1 else 0.0   # from the mean interval, Hz
    print(f'  constant {RI:4.1f} mV, no noise: your neuron {rate:5.1f} Hz, '
          f'formula {rate_theory(RI, TAU_M):5.1f} Hz')
    if abs(rate - rate_theory(RI, TAU_M)) > 0.5:
        rates_ok = False

_, V_one = simulate_lif(make_constant_input(20.0, N_STEPS), DT, TAU_M, 0.0, rng_check)
fig_v, ax_v = plt.subplots(figsize=(8, 3))
ax_v.plot(t, V_one, color='tab:blue')
ax_v.axhline(V_TH, color='gray', linestyle='--')
ax_v.set_xlim(0, 200)
ax_v.set_xlabel('Time (ms)')
ax_v.set_ylabel('V (mV)')
ax_v.set_title('One neuron, constant 20 mV input, its own noise off (dashed: threshold)')
fig_v.tight_layout()


# %% Run 20 trials of each input (given)
def run_trials(I, n_trials, rng):
    """The same input I on every trial; the intrinsic noise comes from rng,
    which keeps drawing new numbers, so it is different on every trial."""
    return [simulate_lif(I, DT, TAU_M, SIGMA_INT, rng)[0] for _ in range(n_trials)]


rng_int = np.random.default_rng(SEED_INTRINSIC)
spikes_const = run_trials(I_const, N_TRIALS, rng_int)
spikes_frozen = run_trials(I_frozen, N_TRIALS, rng_int)


def mean_rate(spike_trains, t_max):
    """Mean firing rate over trials, in spikes per second."""
    return np.mean([len(s) for s in spike_trains]) / (t_max / 1000.0)


rate_const = mean_rate(spikes_const, T_MAX)
rate_frozen = mean_rate(spikes_frozen, T_MAX)
print(f'Mean rate: constant {rate_const:.1f} Hz, frozen noise {rate_frozen:.1f} Hz.')


# %% Step 3: one number for reliability
def first_spike_spread(spike_trains):
    """How much the first spike moves from trial to trial: the standard
    deviation of its time, in ms. Smaller means more reliable.

    spike_trains  a list with one array of spike times (ms) for each trial
    """
    # TODO step 3:
    #   - make a list of the first spike time of every trial. If s is one
    #     trial's spike times, s[0] is its first. Skip a trial with no
    #     spikes (len(s) is 0).
    #   - return the standard deviation of that list (np.std)
    #   Then look at the raster: is the first spike the same event on every trial?
    return np.nan   # placeholder: replace this line


spread_const = first_spike_spread(spikes_const)
spread_frozen = first_spike_spread(spikes_frozen)
print(f'First-spike spread: constant {spread_const:.2f} ms, frozen noise {spread_frozen:.2f} ms.')


# %% STRETCH: a number that uses every spike (optional)
def reliability_corr(spike_trains, t_max, width, dt=DT):
    """The correlation measure of Schreiber and colleagues (2003).

    spike_trains  a list of arrays of spike times (ms), one per trial
    t_max         length of a trial, ms
    width         width of the Gaussian bump put at every spike, ms

    Returns a single number: 1 when every trial spikes at the same moments.
    """
    # STRETCH: the background page describes the measure. Smooth each spike
    #   train with a Gaussian of standard deviation `width`, then average the
    #   cosine of the angle between every pair of trials. Decide what to do
    #   with a trial that has no spikes, and say so in your report.
    return np.nan   # placeholder: not computed


R_const = reliability_corr(spikes_const, T_MAX, KERNEL_WIDTH)
R_frozen = reliability_corr(spikes_frozen, T_MAX, KERNEL_WIDTH)
if not np.isnan(R_const):
    print(f'Correlation measure: constant {R_const:.3f}, frozen noise {R_frozen:.3f}.')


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
    ax.set_title(title, fontsize=10)


def label(name, rate, spread, R):
    text = f'{name}: {rate:.1f} Hz'
    if not np.isnan(spread):
        text += f', first-spike spread {spread:.2f} ms'
    if not np.isnan(R):
        text += f', R = {R:.2f}'
    return text


fig, axes = plt.subplots(2, 2, figsize=(11, 6), sharex=True, sharey='row',
                         gridspec_kw={'height_ratios': [1, 2.2]})
for col, (I, name) in enumerate([(I_const, 'Constant input'), (I_frozen, 'Frozen noise')]):
    ax = axes[0, col]
    ax.plot(t, I, color='tab:blue', linewidth=0.7)
    ax.axhline(V_TH - E_L, color='gray', linestyle=':', linewidth=1)
    ax.set_ylabel('Input R*I (mV)')
    ax.set_title(name)
spikes = [(spikes_const, rate_const, spread_const, R_const, 'Constant input'),
          (spikes_frozen, rate_frozen, spread_frozen, R_frozen, 'Frozen noise')]
for col, (st, rate, spread, R, name) in enumerate(spikes):
    plot_raster(axes[1, col], st, label(name, rate, spread, R))
fig.tight_layout()
# To save this figure as a picture file, remove the # from the next line:
#plt.savefig('a1.png', dpi=150)
plt.show()


# %% What is left
todo = []
if sum(len(s) for s in spikes_const + spikes_frozen) == 0:
    todo.append('step 1, the spike (no spike times are recorded yet)')
    todo.append('step 2, the refractory period')
elif rate_const > 1000:
    todo.append('step 1, the reset (your neuron spikes at every time step: set the voltage back after a spike)')
    todo.append('step 2, the refractory period')
elif not rates_ok:
    todo.append('step 2, the refractory period (your rates do not match the formula yet)')
if np.isnan(spread_const) or np.isnan(spread_frozen):
    todo.append('step 3, first_spike_spread')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('All three steps done. Now compare the two rasters: what is different, and why?')
