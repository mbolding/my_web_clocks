# A8 starter: a Bayesian observer for vision and hearing
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   When a light and a sound come from slightly different places, where do
#   you hear and see the event? The Bayesian (maximum-likelihood) observer on
#   the background page averages the two senses, each weighted by its
#   reliability, 1 / sigma^2. You measure how noisy your own vision and
#   hearing are alone, predict from those two numbers, with nothing left to
#   fit, how you should combine them, and compare the prediction with what
#   you did when both were present.
#
# What it gives you
#   - load_trials: reads the CSV that the A8 task page saves (one row per
#     trial: block, condition, blur, visual_deg, audio_deg, response_deg,
#     rt_ms) and drops the practice block.
#   - The Bayesian observer from the page: bayes_weights (the visual weight
#     w_V and the combined sigma_VA from sigma_V and sigma_A), bayes_predict
#     (the predicted mean response on each trial) and simulate_observer (one
#     simulated response per trial, for checking your analysis on data whose
#     answer you know).
#   - The prediction from GIVEN single-sense noise levels, SIGMA_V_GIVEN and
#     SIGMA_A_GIVEN (the page's worked example, 1 and 4 degrees), until your
#     own estimates replace them.
#   - Plots: your raw responses in each condition, the spread of responses
#     (vision, hearing, both, predicted) and the conflict plot (mean response
#     from the sound against the conflict, with the predicted slope), one
#     panel per blur level, plus measured against predicted weights when the
#     data have more than one blur level (the stretch).
#   - bootstrap_cis: a 95% interval for every number, the prediction
#     included, once your two functions work.
#
# What is left for you (the minimum)
#   1. estimate_sigma: sigma_V and sigma_A from your vision-alone and
#      hearing-alone trials. Until you write it, it returns NaN and the
#      prediction uses the given placeholder values.
#   2. measure_combined: from the trials with both, the mean response
#      (measured from the sound) at each conflict, the combined sigma_VA and
#      the conflict slope, your empirical visual weight. Until you write it,
#      it returns NaN.
#   Then compare the measured combined sigma and slope with the prediction.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a8_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a8_starter.py
#   It needs numpy, scipy and matplotlib only, and runs in a second or two,
#   or a few seconds once your functions work and the bootstrap runs.
#
# Data it expects (in the same folder as this file, or the folder you run it from)
#   - a8_localization.csv: your own trials, saved by the A8 task page
#     (tasks/a8.html on the course site). Rename DATA_FILE if you saved
#     several runs under other names.
#   - a8_sample_localization.csv: 548 trials (8 practice, 540 main) from a
#     simulated observer that combines optimally, used when your own file is
#     not there, so the script runs before you collect data. It is the task's
#     full design with the stretch: three blur levels (0.3, 3 and 6 degrees),
#     60 vision-alone trials at each, 60 hearing-alone trials, and 20 trials
#     with both at each of five conflicts (-4 to 4 degrees) and each blur.
#     The observer's true values are sigma_V = 1, 2.5 and 5 degrees, sigma_A
#     = 4 degrees, and click noise 0.5 degrees, so you can check that your
#     code finds them: with the click noise added, the single-sense spreads
#     should come out near 1.1, 2.5, 5.0 and 4.0 degrees. Report results
#     from your own data.
#   Positions are in degrees from the center of the screen, positive to the
#   right. A missing value (no light on a hearing-alone trial, no sound on a
#   vision-alone trial, no blur when there is no light) is NaN.

# %% Settings
import csv
import os

import numpy as np
import matplotlib.pyplot as plt

DATA_FILE = 'a8_localization.csv'          # your own run, from the task page
SAMPLE_FILE = 'a8_sample_localization.csv'  # the simulated observer, used if DATA_FILE is missing
KEEP_PRACTICE = False                       # the practice block (block 0) is dropped unless True

SIGMA_V_GIVEN = 1.0     # deg, placeholder visual noise (the page's sharp dot)
SIGMA_A_GIVEN = 4.0     # deg, placeholder auditory noise (the page's worked example)
N_BOOT = 1000           # bootstrap resamples, for bootstrap_cis
SEED = 1                # for simulate_observer and the bootstrap

rng = np.random.default_rng(SEED)
COLUMNS = ['block', 'condition', 'blur', 'visual_deg', 'audio_deg', 'response_deg', 'rt_ms']


# %% Load the trials (given)
def find_file(name):
    """The file in the folder you run from, or else beside this script."""
    if os.path.exists(name):
        return name
    here = os.path.dirname(os.path.abspath(globals().get('__file__', name)))
    path = os.path.join(here, name)
    return path if os.path.exists(path) else None


def load_trials(path, keep_practice=False):
    """Read the task's CSV into a dict of numpy arrays, one entry per column.

    condition is 'V' (light alone), 'A' (sound alone) or 'VA' (both); blur is
    the standard deviation of the light's Gaussian blob in degrees; the rest
    are numbers, NaN where there was no light or no sound.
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
        T[name] = np.array(col) if name == 'condition' else np.array([float(c) for c in col])
    if not keep_practice:
        keep = T['block'] > 0
        T = {k: v[keep] for k, v in T.items()}
    return T


data_path = find_file(DATA_FILE)
if data_path is None:
    data_path = find_file(SAMPLE_FILE)
    print(f'{DATA_FILE} not found, so using the simulated observer in {SAMPLE_FILE}.')
if data_path is None:
    raise FileNotFoundError(f'Neither {DATA_FILE} nor {SAMPLE_FILE} is here. Put one beside this script.')
T = load_trials(data_path, KEEP_PRACTICE)

is_v, is_a, is_va = T['condition'] == 'V', T['condition'] == 'A', T['condition'] == 'VA'
blurs = np.unique(T['blur'][is_va | is_v])
blurs = blurs[np.isfinite(blurs)]
print(f'Loaded {len(T["block"])} trials from {os.path.basename(data_path)}: '
      f'{is_v.sum()} light alone, {is_a.sum()} sound alone, {is_va.sum()} both.')
for b in blurs:
    conf = np.round(T['visual_deg'] - T['audio_deg'], 1)[is_va & (T['blur'] == b)]
    lv, nv = np.unique(conf, return_counts=True)
    print(f'  blur {b:g} deg: {np.sum(is_v & (T["blur"] == b))} light alone; both at conflicts '
          + ', '.join(f'{l:g} ({n})' for l, n in zip(lv, nv)))


# %% The Bayesian observer (given)
def bayes_weights(sigma_v, sigma_a):
    """Visual weight w_V = sigma_A^2 / (sigma_V^2 + sigma_A^2) and the combined
    sigma_VA = sqrt(sigma_V^2 sigma_A^2 / (sigma_V^2 + sigma_A^2))."""
    vv, aa = sigma_v ** 2, sigma_a ** 2
    return aa / (vv + aa), np.sqrt(vv * aa / (vv + aa))


def bayes_predict(visual_deg, audio_deg, sigma_v, sigma_a):
    """The predicted mean response, w_V s_V + w_A s_A, for each trial with both."""
    w_v, _ = bayes_weights(sigma_v, sigma_a)
    return w_v * np.asarray(visual_deg) + (1 - w_v) * np.asarray(audio_deg)


def simulate_observer(visual_deg, audio_deg, sigma_v, sigma_a, rng, sigma_click=0.0):
    """One response per trial from the Bayesian observer: x_V and x_A are the
    positions plus independent Gaussian noise, the estimate is their weighted
    average, and click noise (which does not combine) is added last."""
    s_v, s_a = np.asarray(visual_deg, float), np.asarray(audio_deg, float)
    w_v, _ = bayes_weights(sigma_v, sigma_a)
    x_v = s_v + sigma_v * rng.standard_normal(s_v.shape)
    x_a = s_a + sigma_a * rng.standard_normal(s_a.shape)
    return w_v * x_v + (1 - w_v) * x_a + sigma_click * rng.standard_normal(s_v.shape)


w_given, s_given = bayes_weights(SIGMA_V_GIVEN, SIGMA_A_GIVEN)
print(f'Given sigma_V = {SIGMA_V_GIVEN:g} deg and sigma_A = {SIGMA_A_GIVEN:g} deg: '
      f'w_V = {w_given:.2f}, predicted sigma_VA = {s_given:.2f} deg.')

# A check of the model on your own trial list: run the observer once through
# every trial with both, and compare the spread of its responses around the
# predicted means with the formula.
sim = simulate_observer(T['visual_deg'][is_va], T['audio_deg'][is_va], SIGMA_V_GIVEN, SIGMA_A_GIVEN, rng)
resid = sim - bayes_predict(T['visual_deg'][is_va], T['audio_deg'][is_va], SIGMA_V_GIVEN, SIGMA_A_GIVEN)
print(f'Simulated observer on your {is_va.sum()} trials with both: spread {np.std(resid, ddof=1):.2f} deg '
      f'(formula {s_given:.2f} deg).')


# %% Plot your raw data (given)
def blur_colors(blurs):
    cmap = plt.get_cmap('viridis')
    return {b: cmap(0.15 + 0.7 * i / max(1, len(blurs) - 1)) for i, b in enumerate(blurs)}


def plot_raw(axes, T, blurs, sigma_v, sigma_a):
    """Responses against the true position, alone; and with both, the response
    measured from the sound against the conflict, with the prediction for the
    given sigma_V and sigma_A."""
    cols = blur_colors(blurs)
    is_v, is_a, is_va = T['condition'] == 'V', T['condition'] == 'A', T['condition'] == 'VA'
    ax = axes[0]
    for b in blurs:
        k = is_v & (T['blur'] == b)
        ax.plot(T['visual_deg'][k], T['response_deg'][k], '.', color=cols[b], alpha=0.6, label=f'blur {b:g} deg')
    ax.set_title('Light alone')
    ax.set_xlabel('Light position (deg)')
    ax = axes[1]
    ax.plot(T['audio_deg'][is_a], T['response_deg'][is_a], '.', color='C3', alpha=0.6)
    ax.set_title('Sound alone')
    ax.set_xlabel('Sound position (deg)')
    for ax in axes[:2]:
        lim = np.nanmax(np.abs(np.concatenate([T['response_deg'], T['visual_deg'], T['audio_deg']]))) * 1.05
        ax.plot([-lim, lim], [-lim, lim], color='gray', linewidth=1)
        ax.set_ylabel('Response (deg)')
        ax.set_aspect('equal', adjustable='box')
    if len(blurs):
        axes[0].legend(fontsize=8, loc='upper left')
    ax = axes[2]
    conf = T['visual_deg'] - T['audio_deg']
    jit = 0.12 * np.linspace(-1, 1, max(1, len(blurs))) if len(blurs) > 1 else [0.0]
    for j, b in enumerate(blurs):
        k = is_va & (T['blur'] == b)
        ax.plot(conf[k] + jit[j], T['response_deg'][k] - T['audio_deg'][k], '.', color=cols[b], alpha=0.5)
    c = np.nanmax(np.abs(conf[is_va])) + 1 if is_va.any() else 5
    w_v, _ = bayes_weights(sigma_v, sigma_a)
    ax.plot([-c, c], [-c, c], ':', color='gray', linewidth=1, label='vision wins')
    ax.plot([-c, c], [0, 0], '--', color='gray', linewidth=1, label='hearing wins')
    ax.plot([-c, c], [-c * w_v, c * w_v], color='k', linewidth=1.5, label=f'given sigmas, w_V = {w_v:.2f}')
    ax.set_title('Both: response from the sound')
    ax.set_xlabel('Conflict, light minus sound (deg)')
    ax.set_ylabel('Response minus sound position (deg)')
    ax.legend(fontsize=8, loc='upper left')


fig, axes = plt.subplots(1, 3, figsize=(14, 4.5))
plot_raw(axes, T, blurs, SIGMA_V_GIVEN, SIGMA_A_GIVEN)
fig.tight_layout()


# %% Your analysis: the noise in each sense and in both (TODO, the minimum)
def estimate_sigma(stim_deg, resp_deg):
    """sigma, slope, intercept for one single-sense condition.

    TODO: regress the responses on the true positions (np.polyfit with degree
    1 is enough). The slope says whether you compress or stretch space; the
    standard deviation of the residuals divided by the slope is the
    condition's sigma in stimulus units (see "Estimate each sense's noise" on
    the background page). Return (sigma, slope, intercept).
    When the positions span not much more than the noise, as they often do
    for sound alone, the slope itself is uncertain and so is this ratio:
    compare it with the standard deviation of response minus position, and
    on a narrow screen (a phone held upright) expect it to fail.
    """
    return np.nan, np.nan, np.nan


def measure_combined(conflict, from_sound):
    """levels, means, sigma_va, slope for the trials with both.

    conflict: light minus sound position on each trial (deg).
    from_sound: the response minus the sound position on each trial (deg).
    The positions are saved to 0.01 deg, so the levels are the conflicts
    rounded to 0.1 deg; group the trials with the same rounding.
    TODO: for each conflict level, the mean of from_sound (means, one per
    level); sigma_va, the standard deviation of from_sound after subtracting
    each level's own mean (pool the squared deviations over the levels and
    divide by the number of trials minus the number of levels); and slope,
    the least-squares slope of the means against the levels, your empirical
    visual weight. If your clicks compress space (a slope g below 1 for
    response against position on the no-conflict trials), this slope is
    g w_V + (1 - g) / 2, so correct it before comparing (see "What to watch
    for" on the background page). This function sees only the conflict and
    the response from the sound, so it cannot find g: return the slope as
    measured and make the correction outside it. Compression biases
    sigma_va from this function too: if g is well below 1, compare the
    prediction with estimate_sigma run on the no-conflict trials instead
    (fewer trials, so a wider interval).
    """
    levels = np.unique(np.round(conflict, 1))
    return levels, np.full(len(levels), np.nan), np.nan, np.nan


# %% Error bars for every number, by the bootstrap (given)
def bootstrap_cis(v_stim, v_resp, a_stim, a_resp, conflict, from_sound, n_boot, rng):
    """95% percentile intervals, each a [low, high] pair, by bootstrapping.

    Each of the n_boot repeats draws a new data set from your own trials, with
    replacement and within its own group (vision alone, hearing alone, and
    each conflict level of the trials with both), then runs your two functions
    on it. The 2.5th and 97.5th percentiles of the answers are the interval.
    The prediction is recomputed too, so it gets an interval of its own: it
    inherits the noise of your single-sense estimates. The intervals are NaN
    until estimate_sigma and measure_combined work. You write a bootstrap
    yourself in A10, so read how this one works.

    If the script stops with an error in here, check what your own functions
    return first: sigma, sigma_va and slope must each be a single number, and
    means one value per conflict level, with the levels rounded to 0.1 deg.
    """
    group = np.round(conflict, 1)
    levels = np.unique(group)
    n_v, n_a = len(v_stim), len(a_stim)
    draws = {k: np.full(n_boot, np.nan) for k in
             ('sigma_v', 'sigma_a', 'sigma_va', 'sigma_va_pred', 'w_pred', 'slope')}
    means = np.full((n_boot, len(levels)), np.nan)
    written = (np.isfinite(estimate_sigma(v_stim, v_resp)[0])
               or np.isfinite(measure_combined(conflict, from_sound)[2]))
    for i in range(n_boot if written else 0):
        # One index picks a whole trial, so its position and response stay together.
        iv = rng.integers(0, n_v, n_v)
        ia = rng.integers(0, n_a, n_a)
        ib = np.concatenate([rng.choice(np.flatnonzero(group == lvl), np.sum(group == lvl)) for lvl in levels])
        s_v = estimate_sigma(v_stim[iv], v_resp[iv])[0]
        s_a = estimate_sigma(a_stim[ia], a_resp[ia])[0]
        w, s_pred = bayes_weights(s_v, s_a)
        _, means[i], s_va, slope = measure_combined(conflict[ib], from_sound[ib])
        for k, value in zip(draws, (s_v, s_a, s_va, s_pred, w, slope)):
            draws[k][i] = value
    ci = {k: np.percentile(d, [2.5, 97.5]) for k, d in draws.items()}
    ci['means'] = np.percentile(means, [2.5, 97.5], axis=0).T
    return ci


# %% Run the analysis for each blur level (given loop)
# The hearing-alone trials are shared by every blur level.
sig_a, slope_a, _ = estimate_sigma(T['audio_deg'][is_a], T['response_deg'][is_a])
results = []
for b in blurs:
    kv = is_v & (T['blur'] == b)
    kb = is_va & (T['blur'] == b)
    sig_v, slope_v, _ = estimate_sigma(T['visual_deg'][kv], T['response_deg'][kv])
    # The prediction uses your estimates once estimate_sigma works, the given values until then.
    use_v = sig_v if np.isfinite(sig_v) else SIGMA_V_GIVEN
    use_a = sig_a if np.isfinite(sig_a) else SIGMA_A_GIVEN
    w_pred, sva_pred = bayes_weights(use_v, use_a)
    conflict = T['visual_deg'][kb] - T['audio_deg'][kb]
    from_sound = T['response_deg'][kb] - T['audio_deg'][kb]
    levels, means, sig_va, slope = measure_combined(conflict, from_sound)
    ci = bootstrap_cis(T['visual_deg'][kv], T['response_deg'][kv], T['audio_deg'][is_a], T['response_deg'][is_a],
                       conflict, from_sound, N_BOOT, rng)
    results.append(dict(blur=b, sigma_v=sig_v, sigma_a=sig_a, sigma_va=sig_va, sigma_va_pred=sva_pred,
                        w_pred=w_pred, slope=slope, levels=levels, means=means, ci=ci,
                        given=not (np.isfinite(sig_v) and np.isfinite(sig_a))))
    print(f'Blur {b:g} deg: sigma_V {sig_v:.2f}, sigma_A {sig_a:.2f}, both {sig_va:.2f} deg measured, '
          f'{sva_pred:.2f} predicted; slope {slope:.2f} measured, w_V {w_pred:.2f} predicted'
          + (' (from the given sigmas)' if results[-1]['given'] else '') + '.')
    for name, key in [('sigma_V', 'sigma_v'), ('sigma_A', 'sigma_a'), ('both, measured', 'sigma_va'),
                      ('both, predicted', 'sigma_va_pred'), ('slope', 'slope'), ('w_V', 'w_pred')]:
        if np.all(np.isfinite(ci[key])):
            print(f'  95% interval for {name}: {ci[key][0]:.2f} to {ci[key][1]:.2f}')


# %% Plots for the minimum and the stretch (given)
def errbar(ax, x, y, ci, **kw):
    """A point with an asymmetric error bar from a [low, high] interval (no bar if NaN)."""
    lo, hi = ci
    yerr = None if not (np.isfinite(lo) and np.isfinite(hi)) else [[max(y - lo, 0)], [max(hi - y, 0)]]
    ax.errorbar([x], [y], yerr=yerr, capsize=4, **kw)


def plot_spreads(ax, results):
    """sigma_V, sigma_A, measured and predicted sigma_VA, grouped by blur level."""
    names = [('sigma_v', 'vision', 'C0', 'o'), ('sigma_a', 'hearing', 'C3', 'o'),
             ('sigma_va', 'both', 'k', 'o'), ('sigma_va_pred', 'predicted', 'C2', 's')]
    for i, r in enumerate(results):
        for j, (key, label, col, mk) in enumerate(names):
            errbar(ax, i + (j - 1.5) * 0.16, r[key], r['ci'][key], color=col, marker=mk,
                   label=label if i == 0 else None)
    ax.set_xticks(range(len(results)))
    ax.set_xticklabels([f'blur {r["blur"]:g} deg' for r in results])
    ax.set_xlim(-0.6, len(results) - 0.4)
    ax.set_ylim(bottom=0)
    ax.set_ylabel('sigma, spread of responses (deg)')
    ax.set_title('Spread of responses, with 95% intervals')
    ax.legend(fontsize=8)


def plot_conflict(ax, r):
    """Mean response from the sound against the conflict, with the predicted line."""
    c = np.max(np.abs(r['levels'])) + 1 if len(r['levels']) else 5
    ax.plot([-c, c], [-c, c], ':', color='gray', linewidth=1, label='vision wins')
    ax.plot([-c, c], [0, 0], '--', color='gray', linewidth=1, label='hearing wins')
    ax.plot([-c, c], [-c * r['w_pred'], c * r['w_pred']], color='C2', linewidth=2,
            label=f'predicted, slope {r["w_pred"]:.2f}')
    for k, lvl in enumerate(r['levels']):
        errbar(ax, lvl, r['means'][k], r['ci']['means'][k], color='k', marker='o',
               label='mean response' if k == 0 else None)
    ax.set_xlabel('Conflict, light minus sound (deg)')
    ax.set_ylabel('Mean response from the sound (deg)')
    ax.set_title(f'Blur {r["blur"]:g} deg: measured slope {r["slope"]:.2f}')
    ax.legend(fontsize=8, loc='upper left')


def plot_weights(ax, results):
    """The stretch: measured slope against predicted w_V, one point per blur."""
    ax.plot([0, 1], [0, 1], color='gray', linewidth=1, label='identity')
    for r in results:
        x, y = r['w_pred'], r['slope']
        xe, ye = r['ci']['w_pred'], r['ci']['slope']
        ax.errorbar([x], [y],
                    xerr=None if not np.all(np.isfinite(xe)) else [[max(x - xe[0], 0)], [max(xe[1] - x, 0)]],
                    yerr=None if not np.all(np.isfinite(ye)) else [[max(y - ye[0], 0)], [max(ye[1] - y, 0)]],
                    marker='o', capsize=4, label=f'blur {r["blur"]:g} deg')
    ax.set_xlim(0, 1.05)
    ax.set_ylim(-0.1, 1.15)
    ax.set_xlabel('Predicted visual weight w_V')
    ax.set_ylabel('Measured visual weight (conflict slope)')
    ax.set_title('Does the weighting follow the blur?')
    ax.legend(fontsize=8, loc='upper left')


n = len(results)
fig, axes = plt.subplots(1, n + 1 + (n > 1), figsize=(4.6 * (n + 1 + (n > 1)), 4.5), squeeze=False)
axes = axes[0]
plot_spreads(axes[0], results)
for i, r in enumerate(results):
    plot_conflict(axes[1 + i], r)
if n > 1:
    plot_weights(axes[-1], results)
fig.tight_layout()
plt.show()


# %% What is left
todo = []
if not np.isfinite(sig_a) or any(not np.isfinite(r['sigma_v']) for r in results):
    todo.append('write estimate_sigma (the prediction still uses the given sigmas)')
if any(not np.isfinite(r['sigma_va']) or not np.isfinite(r['slope']) for r in results):
    todo.append('finish measure_combined (its combined sigma or slope is still NaN at one blur or more)')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
else:
    print('Both parts written. Check them on the sample file first (it is read when '
          f'{DATA_FILE} is not in the folder). Your code should find the simulated observer\'s '
          'single-sense sigmas, and since that observer combines optimally, the measured combined sigma '
          'and slope should agree with the prediction within their intervals at every blur. The '
          'combined sigmas should be 1.08, 2.01 and 3.25 deg; if yours are not, look for a bug in measure_combined. Then compare your own data with the prediction.')
