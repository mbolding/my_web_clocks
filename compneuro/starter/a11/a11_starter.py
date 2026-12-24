# A11 starter: simulated motor cortex during reaches, and a linear decoder
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   A11 asks how well intended movement can be read out of a noisy population
#   of motor cortex neurons. You decode hand movement from spike counts with a
#   Kalman filter and compare it with a simpler decoder. This file builds the
#   data and the simpler decoder, so your week goes into the Kalman filter.
#
# What it gives you
#   - simulate_reaches: the recipe in "Building it" on the A11 background
#     page. 200 center-out reaches of 10 cm to 8 targets (minimum-jerk paths,
#     about 0.5 s each, with 0.3 s of stillness before and after), cut into
#     50 ms bins, and 100 cosine-tuned neurons whose rates follow hand
#     velocity 100 ms ahead of the hand. Counts are Poisson by default;
#     NOISE = 'gaussian' gives Gaussian counts with the same mean and variance.
#     The hand state in each bin is [p_x, p_y, v_x, v_y], in cm and cm/s.
#     The first 100 reaches are for training and the rest for testing.
#   - counts_at_lag: the counts paired with each bin of the hand state, taken
#     0, 1, 2, ... bins earlier.
#   - The simpler decoder from "The simpler decoder" on the page: linear
#     (ridge) regression from the counts of the current bin and the 4 before
#     it, plus a 1, to hand velocity (stack_lags, fit_ridge), with position
#     from the summed velocity (integrate_velocity). It is fit on the training
#     reaches and scored on the test reaches.
#   - r2_score, the page's R^2 for each dimension.
#   - Plots: the simulated population; decoded against true paths of 8 test
#     reaches, one per target; and decoded against true velocity over time.
#     The Kalman filter's panels stay empty until you write it.
#
# What is left for you (the minimum)
#   1. fit_kalman: fit the movement model (A, W) and the encoding model
#      (H, Q) from the training reaches. Until you write it, it returns None.
#   2. kalman_decode: run the filter over one reach. Until you write it, it
#      returns NaN, so nothing is drawn.
#   3. Compare it with the regression decoder on the test reaches (R^2 of
#      velocity, how close the paths come to the targets), and choose the
#      Kalman filter's lag on validation reaches you hold out from the
#      training reaches (the starter makes no validation set).
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a11_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a11_starter.py
#   It needs numpy, scipy and matplotlib only, and runs in a few seconds.
#
# Data it expects
#   None: everything is simulated, seeded so runs repeat. To use an open
#   reaching dataset from DANDI instead (the page names MC_Maze, MC_RTT and
#   MC_Maze_Small), bin the spikes and the hand yourself and replace
#   simulate_reaches with a loader that returns the same arrays: X with
#   shape (reaches, bins, 4) and Y with shape (reaches, bins + HIST, neurons),
#   where Y's first HIST bins come before the first bin of X.
#   A MATLAB version, a11_starter.m, does the same thing with the same names.

# %% Imports and parameters
import os
# One BLAS thread, set before numpy loads. The Kalman filter does thousands of
# small solves, and multithreaded OpenBLAS can make each one hundreds of times
# slower on a busy shared machine, such as a Cheaha login node.
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')
os.environ.setdefault('OMP_NUM_THREADS', '1')
import numpy as np
import matplotlib.pyplot as plt

SEED = 11            # change it for a new population and new reaches

# The simulation (the "Starting values" table on the background page)
DT = 0.05            # bin width, s
N_NEURONS = 100      # neurons simulated
TRIALS = 200         # reaches
N_TRAIN = 100        # the first N_TRAIN reaches train, the rest test
N_TARGETS = 8        # targets, evenly spaced around the circle
DIST = 10.0          # reach length, cm
REACH = 0.5          # mean reach duration, s (each is drawn from 0.45 to 0.55 s)
PRE, POST = 0.3, 0.3 # stillness before and after the reach, s
NB = int(round((PRE + REACH + POST) / DT))   # 22 bins of hand state a reach
HIST = 4             # extra bins of counts before the first state bin, for lags
LEAD = 0.1           # the neurons lead the hand by this much, s
B_RANGE = (5.0, 20.0)   # baseline rate b_i, spikes/s
M_RANGE = (0.2, 0.6)    # velocity gain m_i, (spikes/s) per (cm/s)
NOISE = 'poisson'    # 'poisson' or 'gaussian'

# The decoders
N_USE = 100          # neurons the decoders see (the first N_USE); fewer for the stretch goal
N_LAGS = 5           # regression: counts from the current bin and the 4 before (0 to 200 ms)
ALPHA = 100.0        # regression: ridge penalty
KF_LAG_BINS = 0      # Kalman filter: pair the state in bin k with the counts KF_LAG_BINS bins earlier
                     #   (0 is only a starting value: choosing it is part of your task)

rng = np.random.default_rng(SEED)


# %% The simulated reaches and neurons
def minjerk(s):
    """Fraction of the reach covered at s = t / T_reach (0 before, 1 after)."""
    s = np.clip(s, 0.0, 1.0)
    return s ** 3 * (10 - 15 * s + 6 * s ** 2)


def simulate_reaches(rng, noise=NOISE):
    """Center-out reaches and cosine-tuned counts.

    Returns a dict with
      X       (TRIALS, NB, 4): hand state per bin, [p_x, p_y, v_x, v_y], position at
              the end of the bin (cm) and velocity averaged over it (cm/s)
      Y       (TRIALS, NB + HIST, N_NEURONS): spike counts; Y[:, HIST + k] is the bin
              at the same time as X[:, k]
      target  (TRIALS,): target index 0 to 7 (direction target * 45 degrees)
      b, m, theta (N_NEURONS,): baseline, gain and preferred direction of each neuron
    """
    b = rng.uniform(*B_RANGE, N_NEURONS)
    m = rng.uniform(*M_RANGE, N_NEURONS)
    theta = rng.uniform(0, 2 * np.pi, N_NEURONS)
    X = np.zeros((TRIALS, NB, 4))
    Y = np.zeros((TRIALS, NB + HIST, N_NEURONS))
    target = np.zeros(TRIALS, dtype=int)
    t_state = np.arange(NB) * DT                 # start of each state bin
    t_count = (np.arange(NB + HIST) - HIST) * DT  # start of each count bin
    for tr in range(TRIALS):
        if tr % N_TARGETS == 0:                  # every block of 8 reaches visits each target once
            order = rng.permutation(N_TARGETS)
        target[tr] = order[tr % N_TARGETS]
        ang = 2 * np.pi * target[tr] / N_TARGETS
        u = np.array([np.cos(ang), np.sin(ang)])
        T = REACH * (0.9 + 0.2 * rng.random())
        onset = PRE + 0.1 * (rng.random() - 0.5)
        dist = lambda t: DIST * minjerk((t - onset) / T)
        # hand state
        d0, d1 = dist(t_state), dist(t_state + DT)
        v = (d1 - d0) / DT
        X[tr, :, 0:2] = d1[:, None] * u
        X[tr, :, 2:4] = v[:, None] * u
        # rates from the velocity LEAD later, then counts
        tl = t_count + LEAD
        vl = (dist(tl + DT) - dist(tl)) / DT
        vel = vl[:, None] * u                     # (NB + HIST, 2)
        lam = b + m * (vel[:, 0:1] * np.cos(theta) + vel[:, 1:2] * np.sin(theta))
        lam = np.maximum(lam, 0.0)
        mu = lam * DT
        if noise == 'poisson':
            Y[tr] = rng.poisson(mu)
        else:
            Y[tr] = mu + np.sqrt(mu) * rng.standard_normal(mu.shape)
    return dict(X=X, Y=Y, target=target, b=b, m=m, theta=theta)


def counts_at_lag(Y, lag_bins):
    """Counts paired with each state bin, lag_bins bins earlier: (reaches, NB, neurons)."""
    if not 0 <= lag_bins <= HIST:
        raise ValueError('lag_bins must be from 0 to HIST')
    return Y[:, HIST - lag_bins:HIST - lag_bins + NB, :]


sim = simulate_reaches(rng)
X, Y = sim['X'], sim['Y'][:, :, :N_USE]
train = np.arange(N_TRAIN)
test = np.arange(N_TRAIN, TRIALS)
print(f'{TRIALS} reaches of {NB} bins, {N_USE} of {N_NEURONS} neurons, {NOISE} counts; '
      f'mean count {Y.mean():.2f} a bin, peak speed {np.abs(X[:, :, 2:]).max():.1f} cm/s')


# %% Plot the simulated population
def plot_population(sim, trial=0):
    fig, axes = plt.subplots(1, 3, figsize=(14, 4.2))
    ax = axes[0]
    for tr in range(2 * N_TARGETS):
        ax.plot(sim['X'][tr, :, 0], sim['X'][tr, :, 1], color='k', linewidth=1)
    ax.set_aspect('equal')
    ax.set_xlabel('x (cm)')
    ax.set_ylabel('y (cm)')
    ax.set_title('Hand paths, 16 training reaches')
    ax = axes[1]
    order = np.argsort(sim['theta'])
    t0 = (np.arange(NB + HIST) - HIST) * DT
    ax.imshow(sim['Y'][trial][:, order].T, aspect='auto', origin='lower', cmap='Greys',
              extent=[t0[0], t0[-1] + DT, 0, sim['Y'].shape[2]])
    ax.set_xlabel('Time from start of reach record (s)')
    ax.set_ylabel('Neuron, sorted by preferred direction')
    ang = 360 * sim['target'][trial] / N_TARGETS
    ax.set_title(f'Counts in one reach (target at {ang:.0f} deg)')
    ax = axes[2]
    moving = np.linalg.norm(sim['X'][:, :, 2:], axis=2) > 10    # bins where the hand moves fast
    Yk = counts_at_lag(sim['Y'], int(round(LEAD / DT)))
    dirs = np.arange(N_TARGETS) * 360 / N_TARGETS
    for i in range(4):
        mean_rate = [Yk[sim['target'] == d][moving[sim['target'] == d]][:, i].mean() / DT
                     for d in range(N_TARGETS)]
        ax.plot(dirs, mean_rate, 'o-', label=f'neuron {i + 1}, PD {np.degrees(sim["theta"][i]):.0f} deg')
    ax.set_xticks(dirs)
    ax.set_xlabel('Reach direction (deg)')
    ax.set_ylabel('Mean rate while moving (spikes/s)')
    ax.set_title('Cosine tuning of 4 neurons')
    ax.legend(fontsize=8)
    fig.tight_layout()
    plt.show()


plot_population(sim)


# %% The simpler decoder: ridge regression from lagged counts to velocity
def stack_lags(Y, n_lags):
    """A 1 and the counts of each state bin and the n_lags - 1 bins before it.

    Y is (reaches, NB + HIST, neurons); returns (reaches, NB, 1 + neurons * n_lags).
    """
    if n_lags - 1 > HIST:
        raise ValueError('n_lags - 1 must be at most HIST')
    parts = [np.ones(Y.shape[:1] + (NB, 1))]
    for lag in range(n_lags):
        parts.append(counts_at_lag(Y, lag))
    return np.concatenate(parts, axis=2)


def fit_ridge(F, V, alpha):
    """B with V close to F @ B: B = (F'F + alpha I)^-1 F'V, the page's formula with rows as bins."""
    D = F.shape[1]
    return np.linalg.solve(F.T @ F + alpha * np.eye(D), F.T @ V)


def integrate_velocity(V, dt=DT):
    """Position from velocity, starting at the center: p_k = p_(k-1) + v_k dt."""
    return np.cumsum(V, axis=-2) * dt


def r2_score(true, est):
    """R^2 of each column, over all rows: 1 - sum (v - v_hat)^2 / sum (v - mean v)^2."""
    true = true.reshape(-1, true.shape[-1])
    est = est.reshape(-1, est.shape[-1])
    return 1 - ((true - est) ** 2).sum(0) / ((true - true.mean(0)) ** 2).sum(0)


F = stack_lags(Y, N_LAGS)                       # (TRIALS, NB, 1 + N_USE * N_LAGS)
B = fit_ridge(F[train].reshape(-1, F.shape[2]), X[train, :, 2:].reshape(-1, 2), ALPHA)
v_reg = F @ B                                   # (TRIALS, NB, 2), decoded velocity
p_reg = integrate_velocity(v_reg)               # decoded position
reg_est = np.concatenate([p_reg, v_reg], axis=2)
r2_reg_train = r2_score(X[train, :, 2:], v_reg[train])
r2_reg_test = r2_score(X[test, :, 2:], v_reg[test])
print(f'Regression: {B.shape[0]} weights per velocity component; velocity R^2 '
      f'train {r2_reg_train.mean():.3f}, test {r2_reg_test.mean():.3f} '
      f'(x {r2_reg_test[0]:.3f}, y {r2_reg_test[1]:.3f})')


# %% The Kalman filter (yours to write)
def fit_kalman(X_train, Yk_train):
    """Fit the Kalman filter on training reaches.

    X_train  (reaches, NB, 4): hand states [p_x, p_y, v_x, v_y]
    Yk_train (reaches, NB, neurons): the counts paired with each state (counts_at_lag)
    Returns whatever kalman_decode needs, for example a dict with A, W, H, Q and the means.
    """
    # TODO: fit the movement model x_k = A x_(k-1) + w_k, w_k ~ N(0, W), and the
    #   encoding model y_k = H x_k + q_k, q_k ~ N(0, Q), by least squares as in
    #   "Fitting it" on the A11 page. Subtract the training means first, pair
    #   bins within each reach only, and consider a diagonal Q, np.diag(np.diag(Q)). The page puts
    #   bins in columns; these arrays are (reaches, bins, variables), so pick
    #   the bins to pair first, then flatten and transpose. Print the shapes: from
    #   the 100 training reaches X should be 4 by 2200 and Y neurons by 2200.
    #   In NumPy @ is the matrix product and .T the transpose; "Singular matrix"
    #   here usually means rows and columns are swapped.
    return None


def kalman_decode(kf, Yk):
    """Decode one reach. Yk (NB, neurons): its counts at the filter's lag.

    Returns (NB, 4): the estimated state [p_x, p_y, v_x, v_y] in every bin.
    """
    if kf is None:
        return np.full((Yk.shape[0], 4), np.nan)   # not written yet: nothing to draw
    # TODO: subtract the training mean counts from Yk, as fit_kalman did, then
    #   run the filter as in "Running it" on the A11 page: start from the
    #   training mean state with a small P0, and in each bin predict with the
    #   movement model, then correct with the counts through the encoding model.
    #   Add the state means back before returning.
    return np.full((Yk.shape[0], 4), np.nan)


Yk = counts_at_lag(Y, KF_LAG_BINS)
kf = fit_kalman(X[train], Yk[train])
kf_est = np.stack([kalman_decode(kf, Yk[tr]) for tr in range(TRIALS)])
r2_kf_test = r2_score(X[test, :, 2:], kf_est[test, :, 2:])
print(f'Kalman filter (lag {KF_LAG_BINS * DT * 1000:.0f} ms): velocity R^2 test '
      + ('not computed yet' if np.isnan(r2_kf_test).all() else
         f'{r2_kf_test.mean():.3f} (x {r2_kf_test[0]:.3f}, y {r2_kf_test[1]:.3f})'))

# TODO: compare the two decoders on the test reaches: velocity R^2, the mean
#   distance between decoded and true hand, and how far from the target each
#   decoded reach ends. Choose KF_LAG_BINS (0 to 4) on validation reaches, not
#   on the test reaches: the starter has no validation set, so hold some of
#   the training reaches out as one (the last 20, say), fit on the rest for
#   each lag, keep the lag that scores best there, then refit on all the
#   training reaches with it.


# %% Plots: decoded against true
def show_reaches(target, trials):
    """The first reach to each target among trials, in target order."""
    return [trials[np.flatnonzero(target[trials] == d)[0]] for d in range(N_TARGETS)]


def plot_paths(ax, X, est, shown, title):
    for tr in shown:
        ax.plot(X[tr, :, 0], X[tr, :, 1], color='0.6', linewidth=3)
        ax.plot(est[tr, :, 0], est[tr, :, 1], color='C0', linewidth=1.2)
    ang = 2 * np.pi * np.arange(N_TARGETS) / N_TARGETS
    ax.plot(DIST * np.cos(ang), DIST * np.sin(ang), 'o', mfc='none', color='k', ms=10)
    ax.set_aspect('equal')
    ax.set_xlim(-14, 14)
    ax.set_ylim(-14, 14)
    ax.set_xlabel('x (cm)')
    ax.set_ylabel('y (cm)')
    ax.set_title(title)


def plot_velocity(axes, X, ests, labels, shown):
    t = np.arange(NB * len(shown)) * DT
    for j, ax in enumerate(axes):
        ax.plot(t, np.concatenate([X[tr, :, 2 + j] for tr in shown]), color='0.6', linewidth=3, label='true')
        for est, lab in zip(ests, labels):
            ax.plot(t, np.concatenate([est[tr, :, 2 + j] for tr in shown]), linewidth=1.2, label=lab)
        for i in range(1, len(shown)):
            ax.axvline(i * NB * DT, color='0.85', linewidth=0.8)
        ax.set_ylabel(('x', 'y')[j] + ' velocity (cm/s)')
    axes[-1].set_xlabel('Time (s), 8 test reaches one after another')
    axes[0].legend(loc='upper right', fontsize=8)


shown = show_reaches(sim['target'], test)
fig, axes = plt.subplots(1, 2, figsize=(10, 5))
plot_paths(axes[0], X, reg_est, shown, f'Regression, test R$^2$ = {r2_reg_test.mean():.2f}')
plot_paths(axes[1], X, kf_est, shown, 'Kalman filter' + (' (not written yet)' if kf is None else
           f', test R$^2$ = {r2_kf_test.mean():.2f}'))
fig.tight_layout()
plt.show()

fig, axes = plt.subplots(2, 1, figsize=(12, 5.5), sharex=True)
plot_velocity(axes, X, [reg_est, kf_est], ['regression', 'Kalman filter'], shown)
fig.tight_layout()
plt.show()


# %% What is left
todo = []
if kf is None:
    todo.append('write fit_kalman (it returns None)')
if np.isnan(kf_est).all():
    todo.append('write kalman_decode (it returns NaN)')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('The filter runs. This file cannot check the last two parts: choosing the lag on '
          'validation reaches, and comparing the two decoders on the test reaches.')
