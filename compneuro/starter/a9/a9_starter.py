# A9 starter: a temporal-difference learning agent and the dopamine prediction error
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   A tone (the cue) comes on, and 1.5 s later a drop of juice arrives, but
#   only on 75 percent of trials. A temporal-difference (TD) learner has to
#   predict the reward from that unreliable experience. You write the TD
#   rule and measure its prediction error at the cue and at the reward,
#   before and after learning, to compare with what dopamine neurons do.
#
# What it gives you
#   - The parameters from the table on the A9 background page: steps of
#     DT = 0.1 s, the reward D = 15 steps (1.5 s) after the cue, gamma = 0.98,
#     alpha = 0.2, and the reward on a fraction P_REWARD = 0.75 of trials.
#   - make_session: one long session of N_TRIALS trials on a single time
#     line, with a random interval between trials (from the end of one trial
#     to the next cue, 1 to 3 s), so nothing before a cue predicts it. It
#     returns the reward on every step, the step of every cue and whether
#     each trial was rewarded. The random numbers come from park_miller, a
#     small generator written out in both languages, so the Python and the
#     MATLAB versions run exactly the same session.
#   - delay_line: the tapped delay line (complete serial compound). Feature
#     k is 1 on the step exactly k steps after the most recent cue, for k = 0
#     to K - 1, and every feature is 0 in the interval between trials.
#   - run_td: the loop over the steps of the session, with the feature
#     vectors at this step and the one before, and the weights, all ready.
#     The TD rule inside it is yours.
#   - trial_windows: cuts the session's errors into one row per trial, from
#     1 s before the cue to 2.9 s after it, so the cue is column CUE_COL and
#     the reward column REW_COL, as in the background page's demo.
#   - Plots: a heat map of the error on every trial (trial down, time
#     across, the color clipped at +-0.2 and grown as the square root, so the
#     faint middle of the walk shows), single-trial traces, and the error at
#     the cue and at the reward time against trial number.
#
# What is left for you (the minimum)
#   1. run_td: the TD error delta_t = r_t + gamma V_t - V_(t-1) and the
#      weight update. Until you write it, every error is 0 and the plots
#      are flat.
#   2. The prediction error at the cue and at the reward before and after
#      learning, with the reward on 75 percent of trials: pick the trials,
#      plot them, and report the numbers (on rewarded and on unrewarded
#      trials apart) beside what the background page predicts.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a9_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a9_starter.py
#   It needs numpy and matplotlib only, and runs in a second or two.
#
# Data it expects
#   None. The session is made here.

# %% Imports and parameters
import numpy as np
import matplotlib.pyplot as plt

DT = 0.1             # time step, s
D = 15               # steps from the cue to the reward (1.5 s); keep D below K, raising K if you need to
K = 30               # features in the delay line: steps 0 to 29 after the cue (3 s)
R_SIZE = 1.0         # reward size (arbitrary units)
P_REWARD = 0.75      # fraction of trials with the reward
GAMMA = 0.98         # discount per step
ALPHA = 0.2          # learning rate
N_TRIALS = 500       # trials in the session
ITI_MIN = 10         # shortest interval between trials, steps (1 s), from the
ITI_MAX = 30         #   end of the delay line to the next cue; longest is 3 s
PRE = 10             # steps before the cue kept in each trial's window (1 s)
WIN = PRE + K        # steps in a window: 40, so 4 s
CUE_COL = PRE        # the cue's column in a window (index 10)
REW_COL = PRE + D    # the reward's column in a window (index 25)
N_LATE = 200         # the last N_LATE trials count as "after learning"
CLIP = 0.2           # heat map color limit
SEED = 20270311      # seed for park_miller; with this one trial 1 is rewarded and trial 2 is not


# %% The task and the delay line (given)
def park_miller(n, seed):
    """n uniform numbers in (0, 1) from the Park-Miller generator,
    x <- 16807 x mod (2^31 - 1). Small, and written the same way in the
    MATLAB version, so both make the same session. Use numpy's generators
    for anything else you add."""
    m = 2147483647.0
    x = float(seed % 2147483647) or 1.0
    u = np.empty(n)
    for i in range(n):
        x = (16807.0 * x) % m
        u[i] = x / m
    return u


def make_session(n_trials, p_reward, seed):
    """One session on a single time line. Each trial is a random interval
    (ITI_MIN to ITI_MAX steps, every feature off), then the cue and the K
    steps of the delay line, with the reward D steps after the cue on the
    rewarded trials. Returns
      r          reward on every step of the session (length n_steps)
      since_cue  steps since the most recent cue, or -1 in an interval
      cue_steps  the step of each trial's cue (length n_trials)
      rewarded   True on the trials with the reward"""
    u = park_miller(2 * n_trials, seed)
    rewarded = u[0::2] < p_reward
    iti = ITI_MIN + np.floor(u[1::2] * (ITI_MAX - ITI_MIN + 1)).astype(int)
    n_steps = int(np.sum(iti)) + n_trials * K
    r = np.zeros(n_steps)
    since_cue = -np.ones(n_steps, dtype=int)
    cue_steps = np.zeros(n_trials, dtype=int)
    s = 0
    for i in range(n_trials):
        s += iti[i]                      # the interval, every feature off
        cue_steps[i] = s
        since_cue[s:s + K] = np.arange(K)
        if rewarded[i]:
            r[s + D] = R_SIZE
        s += K
    return r, since_cue, cue_steps, rewarded


def delay_line(since_cue, k_features):
    """The tapped delay line: X[t, k] = 1 when exactly k steps have passed
    since the most recent cue, and 0 otherwise (all 0 between trials)."""
    X = np.zeros((len(since_cue), k_features))
    on = since_cue >= 0
    X[np.flatnonzero(on), since_cue[on]] = 1.0
    return X


def trial_windows(delta, cue_steps):
    """One row per trial: the errors from PRE steps before the cue to K - 1
    steps after it. Column CUE_COL is the cue, REW_COL the reward time."""
    idx = cue_steps[:, None] + np.arange(-PRE, K)[None, :]
    return delta[idx]


# %% The TD learner (TODO)
def run_td(X, r, alpha, gamma):
    """TD(0) with a linear value V_t = X[t] @ w, learned online over the
    whole session. Returns delta, the TD error on every step, and w, the
    final weights (w[k] is the value k steps after the cue)."""
    n_steps, k_features = X.shape
    w = np.zeros(k_features)
    delta = np.zeros(n_steps)
    x_prev = np.zeros(k_features)    # features on the step before (none before the first step)
    for t in range(n_steps):
        x = X[t]
        # TODO 1: the TD rule, from the equations on the background page.
        #   - the value now, V_t, and a step ago, V_(t-1), from the features and w
        #   - the TD error, stored in delta[t]
        #   - the weight update, applied to the features that were on at step t - 1
        # Until you do, every error stays 0.
        x_prev = x
    return delta, w


# %% Plotting helpers (given)
def window_time():
    """Time of each column of a window, s from the cue."""
    return (np.arange(WIN) - PRE) * DT


def plot_error_heatmap(ax, delta_trials, title):
    """The error on every trial: trial down, time from the cue across. The
    color is clipped at +-CLIP and grows as the square root of the error."""
    shown = np.sign(delta_trials) * np.sqrt(np.minimum(np.abs(delta_trials) / CLIP, 1.0))
    tt = window_time()
    n = delta_trials.shape[0]
    im = ax.imshow(shown, aspect='auto', cmap='PuOr_r', vmin=-1, vmax=1,
                   extent=(tt[0] - DT / 2, tt[-1] + DT / 2, n + 0.5, 0.5),
                   interpolation='nearest')
    for x0 in (0.0, D * DT):
        ax.axvline(x0, color='k', lw=0.8, ls=':')
    cb = plt.colorbar(im, ax=ax, ticks=[-1, -0.5, 0, 0.5, 1])
    cb.set_ticklabels(['%+.2f' % (np.sign(v) * v * v * CLIP) for v in (-1, -0.5, 0, 0.5, 1)])
    cb.set_label('error, clipped at %.1f' % CLIP)
    ax.set_xlabel('Time from the cue (s)')
    ax.set_ylabel('Trial')
    ax.set_title(title)


def plot_trial_errors(ax, delta_trials, rows, labels):
    """Error against time from the cue for the trials in rows (0-based),
    one line each. Pass a mean over trials as a 2-D array of one row and
    rows = [0] to plot an average."""
    tt = window_time()
    for i, lab in zip(rows, labels):
        ax.plot(tt, delta_trials[i], marker='.', ms=3, label=lab)
    ax.axhline(0, color='0.6', lw=0.8)
    for x0 in (0.0, D * DT):
        ax.axvline(x0, color='k', lw=0.8, ls=':')
    ax.set_xlabel('Time from the cue (s)')
    ax.set_ylabel('TD error')
    if labels:
        ax.legend(fontsize=8)


def plot_cue_reward(ax, cue_err, rew_err, rewarded):
    """Error at the cue and at the reward time against trial number, the
    reward time split into rewarded and unrewarded trials."""
    trial = np.arange(1, len(cue_err) + 1)
    ax.plot(trial[rewarded], rew_err[rewarded], 'o', ms=2.5, color='tab:orange', alpha=0.6, label='reward time, rewarded')
    ax.plot(trial[~rewarded], rew_err[~rewarded], 'x', ms=3, color='tab:red', label='reward time, no reward')
    ax.plot(trial, cue_err, '-', color='tab:green', lw=1.5, label='cue')
    ax.axhline(0, color='0.6', lw=0.8)
    ax.set_xlabel('Trial')
    ax.set_ylabel('TD error')
    ax.legend(fontsize=8)


# %% Make the session and the delay line
r, since_cue, cue_steps, rewarded = make_session(N_TRIALS, P_REWARD, SEED)
X = delay_line(since_cue, K)
print('Session: %d trials, %d steps (%.0f s), reward on %d trials (%.2f; P_REWARD = %.2f)'
      % (N_TRIALS, len(r), len(r) * DT, rewarded.sum(), rewarded.mean(), P_REWARD))

# %% Run the learner and cut the session into trials
delta, w = run_td(X, r, ALPHA, GAMMA)
E = trial_windows(delta, cue_steps)     # N_TRIALS x WIN
cue_err = E[:, CUE_COL]
rew_err = E[:, REW_COL]

# Checks. On the first rewarded trial (trial 1 with this seed) every weight
# is still 0, so the error must be exactly 1 at the reward and 0 everywhere
# else. On the trial after it, the weight learned there gives an error of
# gamma x alpha x r one step before the reward time, whether or not that
# trial is rewarded.
i1 = int(np.argmax(rewarded))           # the first rewarded trial (0-based)
if rewarded[i1] and i1 + 1 < N_TRIALS:
    others = np.delete(E[i1], REW_COL)
    ok1 = abs(E[i1, REW_COL] - R_SIZE) < 1e-12 and np.max(np.abs(others)) < 1e-12
    print('Check, trial %d (the first rewarded): error %.3f at the reward, largest elsewhere %.3f: %s'
          % (i1 + 1, E[i1, REW_COL], np.max(np.abs(others)), 'right' if ok1 else 'not right yet (write or check run_td)'))
    step_before = E[i1 + 1, REW_COL - 1]
    ok2 = abs(step_before - GAMMA * ALPHA * R_SIZE) < 1e-12
    print('Check, trial %d (the next): error %.3f one step before the reward time, should be %.3f: %s'
          % (i1 + 2, step_before, GAMMA * ALPHA * R_SIZE, 'right' if ok2 else 'not right yet (write or check run_td)'))
else:
    print('Checks skipped: they need a rewarded trial before the last one, and this session has none.')

# %% Plots of the whole session
fig1, ax1 = plt.subplots(1, 2, figsize=(11, 4.5))
plot_error_heatmap(ax1[0], E, 'TD error on every trial (P_REWARD = %.2f)' % P_REWARD)
plot_cue_reward(ax1[1], cue_err, rew_err, rewarded)
ax1[1].set_title('Error at the cue and at the reward time')
fig1.tight_layout()

# %% TODO 2: before and after learning
# TODO: choose the trials that show the error before learning (the first
# rewarded trial, and the first unrewarded trial after it: trials 1 and 2
# with this seed) and after it (the last N_LATE trials), and plot them with
# plot_trial_errors: single early trials, and the late average of
# the rewarded and of the unrewarded trials apart (each as a 1 x WIN array).
# Then fill in the numbers below: the mean error at the cue and at the reward
# time over the late trials, rewarded and unrewarded apart, with the trial to
# trial standard deviation, and set the predicted values from the page
# (gamma^D p at the cue, 1 - p and -p at the reward time). That SD is the
# spread from trial to trial within this one run, not the spread across
# independent runs that the page's Going deeper works out.
fig2, ax2 = plt.subplots(1, 2, figsize=(11, 4), sharey=True)
plot_trial_errors(ax2[0], E, [0], ['trial 1'])        # placeholder: add your early trials
ax2[0].set_title('Before learning')
ax2[1].set_title('After learning (last %d trials)' % N_LATE)  # TODO: plot the late averages here
fig2.tight_layout()

after = {'cue': np.nan, 'cue_sd': np.nan,           # placeholders: replace with your numbers
         'rew_yes': np.nan, 'rew_no': np.nan}
predicted = {'cue': np.nan, 'rew_yes': np.nan, 'rew_no': np.nan}   # placeholders
print('After learning: cue %.3f (sd %.3f, predicted %.3f), reward time %.3f when rewarded '
      '(predicted %.3f) and %.3f when not (predicted %.3f)'
      % (after['cue'], after['cue_sd'], predicted['cue'], after['rew_yes'],
         predicted['rew_yes'], after['rew_no'], predicted['rew_no']))

if np.isnan(after['cue']) or np.any(np.isnan(list(predicted.values()))):
    print('Still to do: the TD rule in run_td (TODO 1), and the error at the cue and '
          'the reward before and after learning, plotted and compared with the '
          'predictions (TODO 2).')
else:
    print('All the numbers are filled in. Compare each with its prediction, and with the checks above.')
plt.show()
