# %%
# A12 starter: closing the loop from a decision to a simulated arm
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for: A12 asks whether a decision model can drive a simulated
# body to act reliably, with noise at every stage. A drift-diffusion
# decision picks one of two targets, a hand reaches for it, and the outcome
# of each reach changes the next trial. This file gives you the body and
# the pieces around it; the loop that joins them is yours.
#
# What it gives you:
#   - the parameters from the A12 background page, its table and its text
#     (time step 0.1 ms, s = 0.1, T0 = 0.2 s, a 1.2 kg real hand against a 1 kg model
#     of it, b = 5 N s/m, targets at +-10 cm with a 1 cm half-width,
#     T = 0.5 s, motor noise k = 0.2 held for 10 ms, and the between-trial
#     values beta, rho and delta a);
#   - decide: a PLACEHOLDER drift-diffusion decision, a few lines so the
#     rest runs. Replace it with your A7 model (your own function, your
#     fitted drift and bound, divided by 10 if your fit used s = 1), keeping
#     what it returns: the choice (+1 right, -1 left), the decision time and
#     the path of x;
#   - min_jerk_plan: the minimum-jerk path p*, q* and dq*/dt for a reach of
#     signed distance D over T seconds;
#   - feedforward_command: u = m^ dq*/dt + b^ q*, from the brain's
#     estimates of mass and damping;
#   - simulate_arm: the point-mass hand, m d2p/dt2 = F - b dp/dt, stepped
#     with semi-implicit Euler, with the muscle delivering F = u (1 + k xi),
#     xi drawn once per 10 ms piece and held (signal-dependent noise);
#   - trial_rngs: three random generators for one trial (target, decision,
#     arm), seeded by the trial number, so a run with the update and a run
#     without it see the same targets and the same noise;
#   - checks of those pieces: the decision against the A7 formulas, and the
#     hand landing on target with no noise and a correct model of itself,
#     short with the heavier hand, and spread out with the noise;
#   - plotting helpers: plot_decisions, plot_reaches, plot_trial (one trial
#     in time: x to its bound, then the hand), replay_trial (the same,
#     redrawn every 15 ms of simulated time, for the live demo),
#     plot_endpoints (every reach's error, colored by outcome), plot_run
#     (the quantity your feedback updates, and the success rate in blocks
#     of 20 trials, with and without the update) and block_rate.
#
# What is left for you (the minimum): the body of the loop. The file runs
# N_TRIALS trials twice, once with your between-trial update and once
# without it, and leaves each trial empty. On each trial, pick the correct
# target, let the decision choose, reach toward the chosen target, score
# the trial (wrong choice, correct but missed, or hit) and feed the
# outcome back with one or both of the update rules on the background
# page ("Closing the loop between trials"), filling the arrays the plots
# read. The places to write code are marked TODO. (The stretch, feedback
# during the reach, goes inside simulate_arm; KP, KD, TAU, SIG_Y and SIG_Q
# are there for it.)
#
# Run time: the checks take a few seconds. A loop of 200 trials, twice,
# takes about 5 s in Python (the arm's 5000 steps per reach are the slow
# part).
#
# How to run it: in Jupyter on Cheaha, put this file beside your notebook
# and run  %run a12_starter.py , or open it and run it cell by cell (each
# cell begins "# %%"). From a terminal: python3 a12_starter.py
#
# Data: none. Everything is simulated. Needs numpy and matplotlib.
# A MATLAB version, a12_starter.m, does the same thing with the same names.
# Units are SI throughout: seconds, meters, kilograms, newtons.

# %% Setup
import numpy as np
import matplotlib.pyplot as plt

# %% Parameters (the table on the background page)
DT = 1e-4           # time step, s (0.1 ms)
S = 0.1             # decision noise, as in A7
V = 0.2             # drift rate, per s (0.1 to 0.3); its sign says which target is correct
A_BOUND = 0.12      # resting bound a0 (0.08 to 0.16); x starts at a/2
T0 = 0.2            # latency from the decision to the start of the movement, s
T_ITI = 1.0         # time between trials, s
M_REAL = 1.2        # real mass of hand and tool, kg
M_HAT = 1.0         # the brain's estimate of the mass, kg
B_REAL = 5.0        # real damping, N s/m
B_HAT = 5.0         # the brain's estimate of the damping, N s/m
TARGET = 0.10       # targets at +-TARGET, m
WIN = 0.01          # half-width of a target, m
T_MOVE = 0.5        # movement duration T, s (0.2 to 0.8)
K_NOISE = 0.2       # motor noise k
PIECE = 0.01        # the motor noise is held for PIECE seconds (10 ms)
A_START = 0.10      # starting reach amplitude A, m
BETA = 0.2          # learning rate for the amplitude (0.1 to 0.5)
RHO = 0.2           # how fast a raised bound relaxes back to A_BOUND
DELTA_A = 0.01      # how much the bound jumps after a wrong choice
N_TRIALS = 200      # trials in a run
BLOCK = 20          # trials per block for the success rate
# For the stretch (feedback during the reach), not used yet:
KP = 100.0          # N/m
KD = 10.0           # N s/m
TAU = 0.1           # sensory delay, s
SIG_Y = 0.001       # sensory noise on position, m (hold it for a few ms)
SIG_Q = 0.01        # sensory noise on velocity, m/s
SEED = 20270408     # seed for the random numbers, so a run can be repeated


# %% The decision: PLACEHOLDER, replace with your A7 model
def decide(v, a, rng, dt=DT, s=S, t_max=5.0):
    """PLACEHOLDER: replace with your A7 model.

    A drift-diffusion decision: x starts at a/2 and takes steps
    x += v dt + s sqrt(dt) xi until it reaches a (choose the right-hand
    target) or 0 (the left). v is signed: +V when the right-hand target is
    correct, -V when the left is. rng is a numpy random Generator.
    Returns (choice, t_dec, x): choice is +1 (right) or -1 (left), t_dec
    the decision time in s, x the path, one value per time step from the
    start. If no bound is reached by t_max, it chooses the side x is on.
    """
    n_max = int(round(t_max / dt))
    x = a / 2 + np.concatenate([[0.0], np.cumsum(v * dt + s * np.sqrt(dt) * rng.standard_normal(n_max))])
    out = np.flatnonzero((x >= a) | (x <= 0))
    i = out[0] if len(out) else n_max
    choice = 1 if x[i] >= a / 2 else -1
    return choice, i * dt, x[:i + 1]


def ddm_formulas(v, a, s=S):
    """The A7 formulas for a start at a/2: the probability of reaching the
    bound the drift points to, and the mean decision time."""
    z = abs(v) * a / s ** 2
    if z < 1e-9:
        return 0.5, a ** 2 / (4 * s ** 2)
    return 1 / (1 + np.exp(-z)), a / (2 * abs(v)) * np.tanh(z / 2)


# %% The body: plan, command and arm
def min_jerk_plan(D, T, dt=DT):
    """The minimum-jerk reach of signed distance D (m) over T (s).
    Returns (t, p_star, q_star, dq_star), each sampled at t = 0, dt, ..., T
    from the start of the movement."""
    n = int(round(T / dt))
    t = np.arange(n + 1) * dt
    f = t / T
    p_star = D * (10 * f ** 3 - 15 * f ** 4 + 6 * f ** 5)
    q_star = D / T * (30 * f ** 2 - 60 * f ** 3 + 30 * f ** 4)
    dq_star = D / T ** 2 * (60 * f - 180 * f ** 2 + 120 * f ** 3)
    return t, p_star, q_star, dq_star


def feedforward_command(q_star, dq_star, m_hat=M_HAT, b_hat=B_HAT):
    """u = m^ dq*/dt + b^ q*: the plan put through the brain's model of the
    arm. One value per sample of the plan."""
    return m_hat * dq_star + b_hat * q_star


def simulate_arm(u, rng, m=M_REAL, b=B_REAL, k=K_NOISE, dt=DT, piece=PIECE):
    """The hand as a point mass on a line, m d2p/dt2 = F - b dp/dt, starting
    at rest at 0, driven by the command u (one value per step) through a
    noisy muscle, F = u (1 + k xi), with xi a standard normal number drawn
    once per piece seconds and held. Semi-implicit Euler: the velocity is
    updated first and the new velocity moves the position.
    Returns (p, q): position and velocity, one more sample than steps, so
    p[-1] is where the hand is at the end of u.
    (For the stretch, the feedback term is added to u step by step, so the
    line that makes F moves inside the loop.)
    """
    n = len(u) - 1                       # steps: the last sample of u ends the plan
    per = max(1, int(round(piece / dt)))
    xi = rng.standard_normal(n // per + 1)
    F = u[:n] * (1 + k * xi[np.arange(n) // per])   # the force on each step
    p = np.zeros(n + 1)
    q = np.zeros(n + 1)
    c = dt / m
    for i in range(n):
        q[i + 1] = q[i] + c * (F[i] - b * q[i])
        p[i + 1] = p[i] + dt * q[i + 1]
    return p, q


# %% Random numbers for one trial
def trial_rngs(n, seed=SEED):
    """Three numpy random Generators for trial n: one for picking the
    target, one for decide and one for simulate_arm. Each is seeded from
    seed and n alone, so trial n gets the same numbers in every run, and a
    change in one stage (a slower decision, say) does not shift the noise
    of another."""
    return tuple(np.random.default_rng([seed, n, k]) for k in (1, 2, 3))


# %% Plotting helpers
OUTCOME_NAMES = {1: 'hit', 2: 'correct choice, missed', 3: 'wrong choice'}
OUTCOME_COLORS = {1: 'C2', 2: 'C1', 3: 'C3'}


def plot_decisions(ax, paths, a, dt=DT):
    """Decision paths x(t), each a 1-D array from decide, with the bounds."""
    for x in paths:
        ax.plot(np.arange(len(x)) * dt, x, lw=0.8)
    ax.axhline(a, color='k', lw=1)
    ax.axhline(0, color='k', lw=1)
    ax.axhline(a / 2, color='0.6', lw=0.8, ls=':')
    ax.set_xlabel('time from the stimulus (s)')
    ax.set_ylabel('decision variable x')
    ax.set_title('Decisions')


def plot_reaches(ax, t, paths, target=TARGET, w=WIN, title=''):
    """Hand paths p(t) in cm against time from the start of the movement,
    with the target window shaded."""
    ax.axhspan(100 * (target - w), 100 * (target + w), color='C2', alpha=0.15, lw=0)
    for p in paths:
        ax.plot(t, 100 * p, lw=0.8)
    ax.set_xlabel('time from movement start (s)')
    ax.set_ylabel('hand position (cm)')
    ax.set_title(title)


def plot_trial(ax_x, ax_p, rec, upto=None):
    """One trial in time. rec is a dict with keys
      'x' (decision path, one value per DT), 'a' (bound), 't_dec',
      'p' (hand path from movement start, one value per DT), 'choice',
      'correct_side' (+1 or -1);
    an empty dict draws empty axes. upto (s) draws only up to that time,
    for replay_trial."""
    ax_x.cla()
    ax_p.cla()
    if rec:
        t_dec = rec['t_dec']
        t_x = np.arange(len(rec['x'])) * DT
        t_p = t_dec + T0 + np.arange(len(rec['p'])) * DT
        t_end = t_p[-1] if len(t_p) else t_dec
        lim = t_end if upto is None else upto
        sel = t_x <= lim
        ax_x.plot(t_x[sel], rec['x'][sel], 'C0', lw=0.8)
        ax_x.axhline(rec['a'], color='k', lw=1)
        ax_x.axhline(0, color='k', lw=1)
        ax_x.set_xlim(0, t_end)
        ax_x.set_ylim(-0.1 * rec['a'], 1.1 * rec['a'])
        ax_p.axvspan(t_dec, t_dec + T0, color='0.93', lw=0)   # the latency T0
        for side in (1, -1):
            color = 'C2' if side == rec['correct_side'] else '0.7'
            ax_p.axhspan(100 * (side * TARGET - WIN), 100 * (side * TARGET + WIN), color=color, alpha=0.25, lw=0)
        sel = t_p <= lim
        ax_p.plot(t_p[sel], 100 * rec['p'][sel], 'k', lw=1.2)
        ax_p.set_xlim(0, t_end)
        ax_p.set_ylim(-100 * (TARGET + 3 * WIN), 100 * (TARGET + 3 * WIN))
        ax_x.set_title('One trial: chose %s, correct was %s'
                       % ('right' if rec['choice'] > 0 else 'left',
                          'right' if rec['correct_side'] > 0 else 'left'))
    else:
        ax_x.set_title('One trial (fill trial_rec in the loop)')
    ax_x.set_ylabel('x')
    ax_p.set_ylabel('hand (cm)')
    ax_p.set_xlabel('time from the stimulus (s)')


def replay_trial(fig, ax_x, ax_p, rec, step=0.015, pause=0.001):
    """Redraw one trial every step seconds of simulated time, for the live
    demo. It works in an ordinary Jupyter notebook (no %matplotlib widget
    needed) and in a window from the terminal. In a cell of its own:
      fig, ax = plt.subplots(2, 1, sharex=True)
      replay_trial(fig, ax[0], ax[1], trial_rec)"""
    if not rec:
        return
    handle = None
    if 'inline' in plt.get_backend().lower():      # an ordinary notebook
        from IPython.display import display
        handle = display(fig, display_id=True)
        step = max(step, 0.05)                     # each redraw takes about 0.1 s
    t_end = rec['t_dec'] + T0 + (len(rec['p']) - 1) * DT
    for upto in np.arange(step, t_end + step, step):
        plot_trial(ax_x, ax_p, rec, upto)
        if handle is not None:
            handle.update(fig)
        else:
            fig.canvas.draw_idle()
            plt.pause(pause)
    if handle is not None:
        plt.close(fig)                             # or the notebook draws it a second time


def plot_endpoints(ax, err, outcome):
    """Every reach's error along its direction (m; positive is an
    overshoot) against the trial number, colored by outcome: 1 hit, 2
    correct choice that missed, 3 wrong choice, 0 not run."""
    err = np.asarray(err, dtype=float)
    outcome = np.asarray(outcome)
    n = np.arange(1, len(err) + 1)
    for code in (1, 2, 3):
        sel = (outcome == code) & np.isfinite(err)
        ax.plot(n[sel], 1000 * err[sel], 'o', ms=3, color=OUTCOME_COLORS[code], label=OUTCOME_NAMES[code])
    ax.axhspan(-1000 * WIN, 1000 * WIN, color='0.9', lw=0)
    ax.axhline(0, color='0.5', lw=0.8)
    ax.set_xlim(0, len(err) + 1)
    ax.set_xlabel('trial')
    ax.set_ylabel('endpoint error (mm)')
    if ax.get_legend_handles_labels()[0]:
        ax.legend(loc='lower right', fontsize=8)


def block_rate(ok, block=BLOCK):
    """The fraction of successes in each block of trials. ok holds 1, 0, or
    NaN for a trial not run; a block with any NaN gives NaN."""
    ok = np.asarray(ok, dtype=float)
    nb = len(ok) // block
    return ok[:nb * block].reshape(nb, block).mean(axis=1)


def plot_run(ax_u, ax_r, upd, upd_label, ok_with, ok_without, block=BLOCK):
    """Top: the quantity the outcome feedback updates (one value per trial,
    for example A in m or the bound a). Bottom: the success rate in blocks,
    with the update (solid) and without it (dashed)."""
    upd = np.asarray(upd, dtype=float)
    n = np.arange(1, len(upd) + 1)
    if np.any(np.isfinite(upd)):
        ax_u.plot(n, upd, 'C0', lw=1)
    ax_u.set_ylabel(upd_label)
    ax_u.set_xlim(0, len(upd) + 1)
    r_with = block_rate(ok_with, block)
    r_without = block_rate(ok_without, block)
    mid = (np.arange(len(r_with)) + 0.5) * block
    if np.any(np.isfinite(r_with)):
        ax_r.plot(mid, r_with, 'o-', color='C0', label='with the update')
    if np.any(np.isfinite(r_without)):
        ax_r.plot(mid, r_without, 's--', color='0.5', label='without')
    ax_r.set_ylim(0, 1.05)
    ax_r.set_xlim(0, len(upd) + 1)
    ax_r.set_xlabel('trial')
    ax_r.set_ylabel('success rate, blocks of %d' % block)
    if ax_r.get_legend_handles_labels()[0]:
        ax_r.legend(loc='lower right', fontsize=8)


# %% Check the pieces
rng = np.random.default_rng(SEED)

# The decision against the A7 formulas (with your A7 model in place, this
# should still agree).
N_CHECK = 1000
choices = np.zeros(N_CHECK)
t_decs = np.zeros(N_CHECK)
paths = []
for j in range(N_CHECK):
    choices[j], t_decs[j], x = decide(V, A_BOUND, rng)
    if j < 8:
        paths.append(x)
pc, td = ddm_formulas(V, A_BOUND)
print('Decision check: P(right) = %.3f (formula %.3f), mean decision time = %.3f s (formula %.3f s)'
      % (np.mean(choices > 0), pc, np.mean(t_decs), td))

# The arm: with no noise and a correct model of itself it lands on target;
# the 1.2 kg hand with the 1 kg model falls short; with noise it spreads.
t_m, p_star, q_star, dq_star = min_jerk_plan(TARGET, T_MOVE)
u = feedforward_command(q_star, dq_star)
p_match, _ = simulate_arm(u, rng, m=M_HAT, k=0.0)
p_heavy, _ = simulate_arm(u, rng, m=M_REAL, k=0.0)
print('Arm check, no noise: endpoint %.2f mm from the target with m = m^, %.2f mm with the %.1f kg hand'
      % (1000 * (p_match[-1] - TARGET), 1000 * (p_heavy[-1] - TARGET), M_REAL))
noisy = [simulate_arm(u, rng)[0] for _ in range(40)]
ends = np.array([p[-1] for p in noisy])
print('Arm check, k = %.2f: 40 reaches end %.2f mm from the target on average, standard deviation %.2f mm'
      % (K_NOISE, 1000 * (ends.mean() - TARGET), 1000 * ends.std(ddof=1)))

fig1, ax1 = plt.subplots(1, 2, figsize=(10, 4))
plot_decisions(ax1[0], paths, A_BOUND)
plot_reaches(ax1[1], t_m, noisy[:15], title='Reaches to +10 cm, %.1f kg hand, k = %.2f' % (M_REAL, K_NOISE))
ax1[1].plot(t_m, 100 * p_star, 'k--', lw=1, label='plan')
ax1[1].legend(loc='lower right', fontsize=8)
fig1.tight_layout()


# %% TODO: the loop
# Arrays the plots read, one entry per trial. The run with the update fills
# the *_with arrays and the histories; the run without it fills ok_without.
amp_hist = np.full(N_TRIALS, np.nan)     # A before each trial (m), if you learn the amplitude
bound_hist = np.full(N_TRIALS, np.nan)   # a before each trial, if you move the bound
err_with = np.full(N_TRIALS, np.nan)     # endpoint error along the reach, m (+ overshoot)
outcome_with = np.zeros(N_TRIALS, dtype=int)   # 1 hit, 2 correct but missed, 3 wrong choice
ok_with = np.full(N_TRIALS, np.nan)      # 1 success, 0 failure
ok_without = np.full(N_TRIALS, np.nan)   # the same, from the run without the update
t_dec_with = np.full(N_TRIALS, np.nan)   # decision times, s
trial_rec = {}                           # one trial for plot_trial (see its docstring)

for update in (True, False):     # the run with your update, then the same trials without it
    A = A_START                  # the amplitude the brain plans
    a = A_BOUND                  # the bound the decision uses
    for n in range(N_TRIALS):
        rng_target, rng_decide, rng_arm = trial_rngs(n)
        # TODO 1, target: pick the correct side at random with rng_target.
        # TODO 2, decide: run decide (your A7 model, once it replaces the
        #   placeholder) with rng_decide.
        # TODO 3, reach: plan, command and arm, toward the chosen target,
        #   with rng_arm.
        # TODO 4, score: the endpoint error along the reach (negative when
        #   the hand stops short, on the left as on the right) and the
        #   outcome code, then fill this trial's entries in the arrays above.
        # TODO 5, feed back, only when update is True: one or both of the
        #   page's rules, with each kind of failure sent to the part it
        #   should fix.
        # TODO 6, keep a trial in trial_rec for the figure (and replay it
        #   with replay_trial for the live demo).
        pass

# %% Figures for the run
fig2, ax2 = plt.subplots(2, 1, figsize=(8, 5), sharex=True)
plot_trial(ax2[0], ax2[1], trial_rec)
fig2.tight_layout()

fig3, ax3 = plt.subplots(3, 1, figsize=(8, 9), sharex=True)
plot_endpoints(ax3[0], err_with, outcome_with)
# If your update moves the bound, plot bound_hist (label 'bound a') in place of 100 * amp_hist.
plot_run(ax3[1], ax3[2], 100 * amp_hist, 'amplitude A (cm)', ok_with, ok_without)
ax3[0].set_title('The run, %d trials' % N_TRIALS)
fig3.tight_layout()

n_run = int(np.sum(np.isfinite(ok_with)))
print('Trials run in the loop: %d of %d.' % (n_run, N_TRIALS))
if n_run == 0:
    print('Still to do: the body of the loop (TODO 1 to 6): pick the target, decide, reach, score and '
          'feed the outcome back; then replace decide with your A7 model.')
else:
    print('If decide is still the placeholder, replace it with your own A7 model.')
plt.show()
