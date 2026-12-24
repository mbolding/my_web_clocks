# A10 starter: your own movement noise with a phone accelerometer
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   Harris and Wolpert (1998) assumed that the noise in a motor command grows
#   in proportion to the command. You test that on yourself. You move your
#   phone back and forth in time with a metronome at four or more sizes of
#   movement, holding it the same way throughout. The moving mass (hand and
#   phone) is then fixed, so the force behind each stroke is proportional to
#   its peak acceleration, and the idea predicts that the standard deviation
#   of the peaks grows in proportion to their mean: a straight line through
#   zero, whose slope k is the coefficient of variation.
#
# What it gives you
#   - load_motion: reads the CSV the A10 motion-logging page saves (one row
#     per motion reading: t_ms, block, size_label, tempo_bpm, ax, ay, az,
#     ax_g, ay_g, az_g) and checks its columns.
#   - block_trace: one recording resampled to an even 100 Hz grid, gravity
#     removed, projected onto the axis the phone moved along (the direction
#     of largest variance) and lightly smoothed, in m/s^2.
#   - split_cycles: the movement cycles in a trace, found where the smoothed
#     acceleration crosses zero going up, with the first few cycles dropped
#     while you settle into the rhythm. Each cycle holds one push at each end
#     of the movement: one positive and one negative lobe of acceleration.
#   - Plots: a few seconds of each recording with its cycles marked, and the
#     plot the brief asks for (spread against mean, one point per size),
#     which draws your points and fitted lines once you have them.
#
# What is left for you (the minimum)
#   1. cycle_peaks: the peak acceleration in each cycle. Until you write it,
#      it returns no peaks and the summary plot is empty.
#   2. summarize: the mean, the standard deviation and the standard error of
#      that standard deviation for each size of movement.
#   3. fit_lines: the line through zero (slope k) and the line with an
#      intercept, with 95% intervals.
#   Then decide whether your plot is a straight line through zero.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a10_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a10_starter.py
#   It needs numpy, scipy and matplotlib only, and runs in a few seconds.
#
# Data it expects (in the same folder as this file, or the folder you run it from)
#   - a10_motion.csv: your own recordings, saved by the A10 motion-logging
#     page (tasks/a10.html on the course site). Rename DATA_FILE if you
#     saved several sessions under other names.
#   - a10_sample_motion.csv: four 15 s recordings from a simulated phone,
#     used when your own file is not there, so the script runs before you
#     record. The metronome ran at 120 clicks a minute (one click at each end
#     of the movement, one cycle a second), at spans of 5, 10, 20 and 40 cm
#     end to end, in shuffled order. Each stroke's peak acceleration has a
#     standard deviation of 7% of its mean (k = 0.07), with an independent
#     0.03 m/s^2 that does not grow with it, and the trace carries a little
#     tremor and sensor noise, so your code should find k (the slope of the
#     line through zero) near 0.07 and an intercept near zero. Report results
#     from your own data.
#   Acceleration is in m/s^2. ax, ay, az exclude gravity (the phone's own
#   estimate; NaN where the phone gives none), ax_g, ay_g, az_g include it.
#   t_ms is milliseconds from the start of that block's logging, which begins
#   on a metronome click.

# %% Settings
import csv
import os

import numpy as np
import matplotlib.pyplot as plt

DATA_FILE = 'a10_motion.csv'            # your own recordings, from the motion-logging page
SAMPLE_FILE = 'a10_sample_motion.csv'   # the simulated phone, used if DATA_FILE is missing
USE_GRAVITY = False     # False: the columns without g; True: the columns with g, slow part removed
FS_GRID = 100.0         # Hz, the even grid each recording is resampled to
SMOOTH_HZ = 10.0        # Hz, the -3 dB point of the Gaussian smoothing
SKIP_CYCLES = 2         # cycles dropped at the start of each recording
SHOW_S = 6.0            # seconds of each recording to plot
N_BOOT = 1000           # bootstrap resamples, for your fit_lines
SEED = 1                # for your bootstrap

rng = np.random.default_rng(SEED)
COLUMNS = ['t_ms', 'block', 'size_label', 'tempo_bpm', 'ax', 'ay', 'az', 'ax_g', 'ay_g', 'az_g']


# %% Load the recordings (given)
def find_file(name):
    """The file in the folder you run from, or else beside this script."""
    if os.path.exists(name):
        return name
    here = os.path.dirname(os.path.abspath(globals().get('__file__', name)))
    path = os.path.join(here, name)
    return path if os.path.exists(path) else None


def load_motion(path):
    """Read the logging page's CSV into a dict of numpy arrays, one per column.

    size_label is a string such as 's2_10cm' (size 2, about 10 cm end to end);
    every other column is a number, NaN where the phone gave no value.
    """
    with open(path, newline='', encoding='utf-8') as f:
        reader = csv.reader(f)
        header = [h.strip() for h in next(reader)]
        if header != COLUMNS:
            raise ValueError(f'{path}: expected columns {COLUMNS}, found {header}')
        rows = [r for r in reader if r and any(c.strip() for c in r)]
    M = {}
    for j, name in enumerate(COLUMNS):
        col = [r[j].strip() for r in rows]
        M[name] = np.array(col) if name == 'size_label' else np.array([float(c) if c else np.nan for c in col])
    return M


def size_number(label):
    """The size's rank, from a label such as 's2_10cm' (2), for sorting."""
    try:
        return int(label.split('_')[0].lstrip('s'))
    except ValueError:
        return 0


data_path = find_file(DATA_FILE)
if data_path is None:
    data_path = find_file(SAMPLE_FILE)
    print(f'{DATA_FILE} not found, so using the simulated phone in {SAMPLE_FILE}.')
if data_path is None:
    raise FileNotFoundError(f'Neither {DATA_FILE} nor {SAMPLE_FILE} is here. Put one beside this script.')
M = load_motion(data_path)
blocks = [int(b) for b in np.unique(M['block'])]
print(f'Loaded {len(M["t_ms"])} readings in {len(blocks)} blocks from {os.path.basename(data_path)}.')


# %% One recording as a trace along the axis of motion (given)
def gauss_smooth(x, fs, fc):
    """Gaussian smoothing whose gain is 1/sqrt(2) at fc Hz, zero phase, with
    the ends normalized so they are not pulled toward zero."""
    sd = np.sqrt(np.log(2) / 2) / (np.pi * fc) * fs        # kernel SD in samples
    h = int(np.ceil(4 * sd))
    k = np.exp(-0.5 * (np.arange(-h, h + 1) / sd) ** 2)
    num = np.convolve(x, k, mode='same')
    den = np.convolve(np.ones_like(x), k, mode='same')
    return num / den


def block_trace(M, block, use_gravity=False, fs=FS_GRID, smooth_hz=SMOOTH_HZ):
    """t (s), a (m/s^2 along the axis of motion), the axis (a unit vector in the
    phone's frame) and the phone's own rate (readings per second) for one block.

    The readings are put on an even grid by linear interpolation. With
    use_gravity, or when the phone gave no values without g, the columns with
    g are used and their slow part (below about 0.15 Hz) is subtracted. The
    axis is the direction of largest variance, with its largest component made
    positive, so the sign of a is arbitrary but repeatable.
    """
    k = M['block'] == block
    t = M['t_ms'][k] / 1000.0
    cols = ['ax_g', 'ay_g', 'az_g'] if use_gravity else ['ax', 'ay', 'az']
    X = np.column_stack([M[c][k] for c in cols])
    if not use_gravity and np.mean(np.isfinite(X).all(axis=1)) < 0.5:
        X = np.column_stack([M[c][k] for c in ['ax_g', 'ay_g', 'az_g']])
        use_gravity = True
    ok = np.isfinite(t) & np.isfinite(X).all(axis=1)
    t, X = t[ok], X[ok]
    order = np.argsort(t, kind='stable')
    t, X = t[order], X[order]
    keep = np.concatenate([[True], np.diff(t) > 0])     # drop repeated time stamps
    t, X = t[keep], X[keep]
    rate = (len(t) - 1) / (t[-1] - t[0]) if len(t) > 1 else np.nan
    tg = np.arange(np.ceil(t[0] * fs), np.floor(t[-1] * fs) + 1) / fs
    G = np.column_stack([np.interp(tg, t, X[:, j]) for j in range(3)])
    if use_gravity:
        G = G - np.column_stack([gauss_smooth(G[:, j], fs, 0.15) for j in range(3)])
    G = G - G.mean(axis=0)
    _, _, Vt = np.linalg.svd(G, full_matrices=False)
    axis = Vt[0]
    if axis[np.argmax(np.abs(axis))] < 0:
        axis = -axis
    a = gauss_smooth(G @ axis, fs, smooth_hz)
    return tg, a, axis, rate


# %% Split a trace into movement cycles (given)
def split_cycles(t, a, tempo_bpm, skip=SKIP_CYCLES):
    """starts, ends: sample indices of whole cycles, each from one upward zero
    crossing of a to the next.

    The metronome clicks at each end of the movement, so one cycle takes two
    clicks, 120 / tempo_bpm seconds. Crossings closer together than 0.6 of a
    cycle (noise near zero) are merged into the first, cycles shorter than
    0.6 or longer than 1.6 cycles (a pause or a missed stroke) are dropped, and
    so are the first `skip` cycles.
    """
    period = 120.0 / tempo_bpm
    up = np.flatnonzero((a[:-1] < 0) & (a[1:] >= 0)) + 1
    kept = []
    for i in up:
        if not kept or t[i] - t[kept[-1]] >= 0.6 * period:
            kept.append(i)
    kept = np.array(kept, dtype=int)
    if len(kept) < 2:
        return np.array([], dtype=int), np.array([], dtype=int)
    starts, ends = kept[:-1], kept[1:]
    dur = t[ends] - t[starts]
    good = (dur >= 0.6 * period) & (dur <= 1.6 * period)
    starts, ends = starts[good], ends[good]
    return starts[skip:], ends[skip:]


traces = []
for b in blocks:
    k = M['block'] == b
    label, tempo = M['size_label'][k][0], float(M['tempo_bpm'][k][0])
    t, a, axis, rate = block_trace(M, b, USE_GRAVITY)
    starts, ends = split_cycles(t, a, tempo)
    traces.append(dict(block=b, label=label, tempo=tempo, t=t, a=a, axis=axis, rate=rate,
                       starts=starts, ends=ends))
    print(f'  block {b}: size {label} at {tempo:g} per minute, {t[-1] - t[0]:.1f} s at about '
          f'{rate:.0f} readings/s, axis ({axis[0]:.2f}, {axis[1]:.2f}, {axis[2]:.2f}), {len(starts)} cycles kept.')
traces.sort(key=lambda r: (size_number(r['label']), r['tempo'], r['block']))


# %% Plot the recordings with their cycles (given)
def plot_block(ax, r, show_s=SHOW_S):
    """The first show_s seconds after the dropped cycles, with each kept cycle
    shaded in turn, and any peaks your cycle_peaks found."""
    t, a = r['t'], r['a']
    t0 = t[r['starts'][0]] if len(r['starts']) else t[0]
    w = (t >= t0) & (t <= t0 + show_s)
    ax.plot(t[w] - t0, a[w], color='C0', linewidth=1)
    for j, (i0, i1) in enumerate(zip(r['starts'], r['ends'])):
        if t[i0] - t0 > show_s:
            break
        if j % 2 == 0:
            ax.axvspan(t[i0] - t0, min(t[i1], t0 + show_s) - t0, color='0.85', zorder=0)
    pk = r.get('peaks_t')
    if pk is not None and len(pk):
        s = (pk >= t0) & (pk <= t0 + show_s)
        # Drawn on the side of zero the trace is on, so pooled magnitudes sit on their lobes.
        v = np.abs(r['peaks_v'][s]) * np.sign(np.interp(pk[s], t, a))
        ax.plot(pk[s] - t0, v, 'k.', markersize=6)
    ax.axhline(0, color='gray', linewidth=0.8)
    ax.set_title(f'Block {r["block"]}: {r["label"]}, {len(r["starts"])} cycles', fontsize=9)
    ax.set_xlabel('Time from the first kept cycle (s)')
    ax.set_ylabel('Acceleration (m/s²)')


def plot_sd_vs_mean(ax, labels, means, sds, ses, fit=None):
    """Spread against mean, one point per size, with standard-error bars, and
    the fitted lines if fit holds them. Points or lines that are NaN are skipped."""
    means, sds, ses = np.asarray(means, float), np.asarray(sds, float), np.asarray(ses, float)
    ok = np.isfinite(means) & np.isfinite(sds)
    if ok.any():
        yerr = np.where(np.isfinite(ses[ok]), ses[ok], 0)
        ax.errorbar(means[ok], sds[ok], yerr=yerr, fmt='o', color='k', capsize=4, label='one size of movement')
        for x, y, lab in zip(means[ok], sds[ok], np.asarray(labels)[ok]):
            ax.annotate(lab, (x, y), textcoords='offset points', xytext=(6, -10), fontsize=8)
        xmax = 1.1 * means[ok].max()
    else:
        ax.text(0.5, 0.5, 'No points yet: write cycle_peaks and summarize', transform=ax.transAxes,
                ha='center', va='center', color='gray')
        xmax = 10.0
    xs = np.linspace(0, xmax, 50)
    if fit is not None and np.isfinite(fit.get('k', np.nan)):
        ax.plot(xs, fit['k'] * xs, color='C2', linewidth=2, label=f'through zero, k = {fit["k"]:.3f}')
    if fit is not None and np.isfinite(fit.get('slope', np.nan)):
        ax.plot(xs, fit['intercept'] + fit['slope'] * xs, '--', color='C1',
                label=f'with intercept {fit["intercept"]:.3f} m/s²')
    ax.set_xlim(0, xmax)
    ax.set_ylim(bottom=0)
    ax.set_xlabel('Mean peak acceleration (m/s²)')
    ax.set_ylabel('SD of peak acceleration (m/s²)')
    ax.set_title('Does the spread grow in proportion to the mean?')
    if ok.any():
        ax.legend(fontsize=8, loc='upper left')


n = len(traces)
ncol = min(4, n)
nrow = int(np.ceil(n / ncol))
fig, axes = plt.subplots(nrow, ncol, figsize=(4.2 * ncol, 3.2 * nrow), squeeze=False)
for ax, r in zip(axes.flat, traces):
    plot_block(ax, r)
for ax in list(axes.flat)[n:]:
    ax.axis('off')
fig.tight_layout()


# %% Your analysis: peaks, spread against mean, and the lines (TODO, the minimum)
def cycle_peaks(t, a, starts, ends):
    """times, values: the peak acceleration in each cycle.

    TODO: for each cycle (a[starts[j]:ends[j]]) find its peak. Each cycle has
    two, a positive one at one end of the movement and a negative one at the
    other. Keep both, as the brief asks. If the two ends have nearly the same
    mean, pool them as magnitudes; if not, return one end, then the other,
    in two runs of this file, and report both. Taking the larger of the two
    in each cycle biases the mean up and the spread down.
    A peak caught between samples reads low: fit a parabola through the
    sample at the peak and its two neighbors to refine it. Return the
    peaks' times (s) and values (m/s^2) as arrays; return the values as
    magnitudes (positive) if you pool the two ends.
    """
    return np.array([]), np.array([])


def summarize(peaks):
    """mean, sd, se_sd, n for the peaks of one size of movement.

    TODO: the mean and the sample standard deviation of the peaks, and the
    standard error of that standard deviation: "Your part" under "Building
    it" on the A10 page gives an approximation for n independent peaks, or
    bootstrap it. Return NaNs when there are fewer than three peaks.
    """
    n = len(peaks)
    return np.nan, np.nan, np.nan, n


def fit_lines(means, sds, peaks_by_size, n_boot, rng):
    """A dict with k (the slope of the line through zero), intercept and slope
    (the line with an intercept), and a 95% interval for each.

    TODO: fit SD against mean by least squares, once as a line through the
    origin (one parameter, k: minimize the squared error to find it) and once
    as a line with an intercept; "The model" on the A10 page sets out both.
    For the intervals, bootstrap. Repeat n_boot times: draw as many peaks as
    each size has from its own peaks, with replacement (with rng), recompute
    each size's mean and SD, refit, and keep the results. Then take the 2.5th
    and 97.5th percentiles of each (bootstrap_cis in the A8 starter shows the
    pattern). Is zero inside the intercept's interval?
    """
    nan2 = np.array([np.nan, np.nan])
    return {'k': np.nan, 'intercept': np.nan, 'slope': np.nan,
            'k_ci': nan2, 'intercept_ci': nan2, 'slope_ci': nan2}


# %% Run the analysis (given loop)
for r in traces:
    pt, pv = cycle_peaks(r['t'], r['a'], r['starts'], r['ends'])
    r['peaks_t'], r['peaks_v'] = np.asarray(pt, float), np.asarray(pv, float)

# Pool the blocks that share a size and a tempo.
groups = {}
for r in traces:
    groups.setdefault((size_number(r['label']), r['label'], r['tempo']), []).append(r)
labels, means, sds, ses, peaks_by_size = [], [], [], [], []
for key in sorted(groups):
    _, label, tempo = key
    peaks = np.concatenate([r['peaks_v'] for r in groups[key]])
    if len(groups[key]) > 1 and len(peaks):
        # Two recordings of one size are never quite the same size. Shift each to
        # their shared mean, so the difference is not counted as noise.
        for r in groups[key]:
            if len(r['peaks_v']):
                print(f'    block {r["block"]}, size {label}: mean peak {np.mean(r["peaks_v"]):.3f} m/s²')
        peaks = np.concatenate([r['peaks_v'] - np.mean(r['peaks_v']) + np.mean(peaks)
                                for r in groups[key] if len(r['peaks_v'])])
    m, s, se, npk = summarize(peaks)
    labels.append(label if len({k[2] for k in groups}) == 1 else f'{label} at {tempo:g}')
    means.append(m); sds.append(s); ses.append(se); peaks_by_size.append(peaks)
    print(f'  {labels[-1]}: {npk} peaks, mean {m:.3f} m/s², SD {s:.3f} m/s².')
fit = fit_lines(np.array(means), np.array(sds), peaks_by_size, N_BOOT, rng)
if np.isfinite(fit['k']):
    print(f'Line through zero: k = {fit["k"]:.3f} (95% interval {fit["k_ci"][0]:.3f} to {fit["k_ci"][1]:.3f}).')
if np.isfinite(fit['slope']):
    print(f'Line with an intercept: {fit["intercept"]:.3f} m/s² (95% interval {fit["intercept_ci"][0]:.3f} '
          f'to {fit["intercept_ci"][1]:.3f}), slope {fit["slope"]:.3f}.')


# %% The plot the brief asks for (given)
fig, axes = plt.subplots(1, 2, figsize=(11, 4.5))
plot_sd_vs_mean(axes[0], labels, means, sds, ses, fit)
# The same points as a coefficient of variation: flat if the noise is purely signal dependent.
m_, s_ = np.array(means, float), np.array(sds, float)
ok = np.isfinite(m_) & np.isfinite(s_) & (m_ > 0)
if ok.any():
    axes[1].plot(m_[ok], s_[ok] / m_[ok], 'ko')
    if np.isfinite(fit['k']):
        axes[1].axhline(fit['k'], color='C2', linewidth=2, label='k, the line through zero')
        axes[1].legend(fontsize=8)
    axes[1].set_ylim(bottom=0)
else:
    axes[1].text(0.5, 0.5, 'No points yet', transform=axes[1].transAxes, ha='center', va='center', color='gray')
axes[1].set_xlabel('Mean peak acceleration (m/s²)')
axes[1].set_ylabel('SD / mean')
axes[1].set_title('Coefficient of variation at each size')
fig.tight_layout()

# With peaks found, the recordings again, now with the peaks marked.
if any(len(r['peaks_v']) for r in traces):
    fig, axes = plt.subplots(nrow, ncol, figsize=(4.2 * ncol, 3.2 * nrow), squeeze=False)
    for ax, r in zip(axes.flat, traces):
        plot_block(ax, r)
    for ax in list(axes.flat)[n:]:
        ax.axis('off')
    fig.tight_layout()
plt.show()


# %% What is left
todo = []
if not any(len(r['peaks_v']) for r in traces):
    todo.append('write cycle_peaks (no peaks yet)')
if not np.isfinite(np.array(sds, float)).any():
    todo.append('write summarize (no mean or SD for any size yet)')
if not np.isfinite(fit['k']) or not np.all(np.isfinite(fit['k_ci'])):
    todo.append('write fit_lines (no lines or intervals yet)')
if len(groups) < 4:
    todo.append(f'record at least four sizes of movement (this file has {len(groups)})')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('All three parts written. On the sample file k should come out between about 0.065 and 0.08 '
          '(95% interval from about 0.05 to 0.09), with '
          f'zero inside the interval for the intercept (the sample is read when {DATA_FILE} is not in the '
          'folder). Then run your code on your own recordings.')
