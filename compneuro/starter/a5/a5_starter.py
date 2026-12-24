# A5 starter: a cochlear filter bank, phase locking and a Jeffress circuit
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   Sound localization from timing. A sound on your left reaches your left
#   ear up to about 0.65 ms before your right, and listeners can hear
#   differences of about 10 microseconds. You build the three stages on the
#   background page: a filter bank that splits your voice into bands, nerve
#   fibers whose spikes phase lock to each band, and a Jeffress circuit of
#   delay lines and coincidence detectors that turns the interaural time
#   difference (ITD) into a direction.
#
# What it gives you
#   - load_wav: reads a WAV file (16-bit, 24-bit, 32-bit or float, any
#     sampling rate, mono or stereo), keeps one channel, removes the mean,
#     warns about clipping and resamples to FS = 48 kHz (resample_fft).
#   - loudest_segment: the loudest SEG_S seconds of the recording, scaled to
#     a peak of 1, which is what the rest of the script uses.
#   - The filter bank, stage 1 of the page: erb, erb_space (center
#     frequencies evenly spaced on the ERB-number scale), gammatone_kernel
#     (order 4, b = 1.019 ERB(fc), 100 ms long, gain 1 at fc) and filter_bank
#     (FFT convolution of the sound with every kernel).
#   - The two ears: itd_of_azimuth (Woodworth's formula) and delay_signal (a
#     delay by any amount, not only whole samples, done in the frequency
#     domain on a zero-padded signal). The left ear hears the sound as
#     recorded and the right ear hears it delayed by the ITD, so a positive
#     ITD (and azimuth) means the source is on the left.
#   - A pure-tone helper for measuring vector strength, and the loops that
#     run tones at every center frequency and sweep the source from 90
#     degrees right to 90 degrees left.
#   - Plots: the cochleagram of your voice, the filtered wave and a raster of
#     one channel, vector strength against frequency, the detector counts
#     for one source, and estimated against true direction.
#
# What is left for you (the minimum)
#   1. make_spikes: stage 2, auditory nerve fibers whose spikes phase lock to
#      each channel's output. Until you write it, it returns no spikes.
#   2. vector_strength: how tightly spikes lock to a tone. Until you write
#      it, it returns NaN.
#   3. coincidence_counts: stage 3, the Jeffress circuit's detector counts.
#      Until you write it, it returns zeros.
#   4. estimate_direction: the ITD and azimuth that the counts point to.
#      Until you write it, it returns NaN.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a5_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a5_starter.py
#   It needs numpy, scipy and matplotlib only. As given it runs in a few
#   seconds; your spike and coincidence code decides how long it takes after.
#
# Data it expects (in the same folder as this file, or the folder you run it from)
#   - a5_voice.wav: a few seconds of your own voice, saying "ah" or speaking.
#     The A5 task page (tasks/a5.html on the course site) records it in your
#     browser and saves it under this name, as 16-bit PCM mono WAV. A WAV
#     from any other recorder works too; rename it or change WAV_FILE.
#   - a5_sample_vowel.wav: a synthetic "ah" vowel (1 s, 48 kHz, 16-bit PCM
#     mono, pitch falling from 125 to 112 Hz), used when a5_voice.wav is not
#     there, so the script runs before you record. It is not a voice; report
#     results from your own recording.

# %% Imports and parameters
import os
import numpy as np
import matplotlib.pyplot as plt
from scipy.io import wavfile

WAV_FILE = 'a5_voice.wav'              # your recording
SAMPLE_FILE = 'a5_sample_vowel.wav'    # used if WAV_FILE is not there
FS = 48000           # sampling rate everything is resampled to, Hz (dt = 1/FS, about 21 us)
SEG_S = 0.5          # length of the loudest segment used, s

# Stage 1: the filter bank
N_CH = 32            # channels
F_LO, F_HI = 100.0, 4000.0   # lowest and highest center frequency, Hz
ORDER = 4            # gammatone order n
KERNEL_S = 0.100     # length of each gammatone impulse response, s

# Stage 2: hair cells and fibers (the values the background page's demo uses)
N_FIBERS = 20        # fibers per channel per ear
R_SP = 10.0          # spontaneous rate, spikes/s
GAIN = 4000.0        # G, spikes/s per unit of low-passed, rectified output
R_MAX = 250.0        # rate ceiling, spikes/s
T_REF = 1e-3         # refractory period, s
LP_FC = 3000.0       # cutoff of each hair cell low-pass stage, Hz
LP_STAGES = 4        # number of first-order low-pass stages

# Stage 3: the Jeffress circuit
W = 75e-6            # coincidence half-width w, s
DELAYS = np.arange(-33, 34) / FS    # detector delays delta_k, one per sample, about -0.69 to +0.69 ms

# The head
HEAD_A = 0.0875      # head radius a, m
SOUND_C = 343.0      # speed of sound c, m/s

# Measurements
TONE_AMP = 0.05      # amplitude of the pure tones for vector strength
TONE_S = 0.2         # length of each tone, s
SKIP_S = 0.010       # leave out the first 10 ms of spikes (the filters ringing up)
AZIMUTHS = np.arange(-90, 91, 15)   # sweep, degrees, + is left
TEST_AZ = 30.0       # the one source shown in the detector plot, degrees

SEED = 20270211      # every fiber in every ear draws from this generator, never the same numbers twice
rng = np.random.default_rng(SEED)

try:
    HERE = os.path.dirname(os.path.abspath(__file__))
except NameError:    # run cell by cell, where __file__ is not set
    HERE = os.getcwd()


# %% Load the recording (given)
def load_wav(path, fs_out):
    """Read a WAV file and return (x, fs_out, info): one channel as floats in
    -1 to 1, mean removed, resampled to fs_out Hz."""
    fs, data = wavfile.read(path)
    if data.ndim > 1:
        data = data[:, 0]              # keep the first channel
    if data.dtype == np.uint8:         # 8-bit WAV is unsigned
        x = (data.astype(float) - 128.0) / 128.0
    elif np.issubdtype(data.dtype, np.integer):
        x = data.astype(float) / float(-np.iinfo(data.dtype).min)
    else:
        x = data.astype(float)
    info = dict(fs_file=fs, seconds=len(x) / fs, peak=np.max(np.abs(x)),
                clipped=np.mean(np.abs(x) >= 0.999))
    x = x - np.mean(x)
    if fs != fs_out:
        x = resample_fft(x, int(round(len(x) * fs_out / fs)))
    return x, fs_out, info


def resample_fft(x, n_out):
    """x resampled to n_out samples by keeping (or zero padding) its Fourier
    transform below the lower of the two Nyquist frequencies."""
    n = len(x)
    X = np.fft.rfft(x)
    kmax = (min(n, n_out) - 1) // 2
    Yf = np.zeros(n_out // 2 + 1, dtype=complex)
    Yf[:kmax + 1] = X[:kmax + 1]
    return np.fft.irfft(Yf, n_out) * n_out / n


def loudest_segment(x, fs, seg_s):
    """The loudest seg_s seconds of x (searched in 10 ms steps), scaled to a
    peak of 1. Returns the segment and its start time in s."""
    n = int(round(seg_s * fs))
    if len(x) <= n:
        seg, start = x.copy(), 0
    else:
        step = int(round(0.010 * fs))
        c = np.concatenate(([0.0], np.cumsum(x * x)))
        starts = np.arange(0, len(x) - n + 1, step)
        energy = c[starts + n] - c[starts]
        start = int(starts[np.argmax(energy)])
        seg = x[start:start + n].copy()
    peak = np.max(np.abs(seg))
    if peak > 0:
        seg = seg / peak
    return seg, start / fs


def find_file(name):
    """The path of `name` in this file's folder or the current folder, or None."""
    for folder in (HERE, os.getcwd()):
        p = os.path.join(folder, name)
        if os.path.exists(p):
            return p
    return None


path = find_file(WAV_FILE) or find_file(SAMPLE_FILE) or SAMPLE_FILE
if os.path.basename(path) == SAMPLE_FILE:
    print(f'{WAV_FILE} not found, so this run uses the synthetic vowel {SAMPLE_FILE}.')
x_all, fs, info = load_wav(path, FS)
print(f'Loaded {os.path.basename(path)}: {info["seconds"]:.2f} s at {info["fs_file"]} Hz, peak {info["peak"]:.2f} of full scale.')
if info['clipped'] > 1e-4:
    print(f'  Warning: {100 * info["clipped"]:.2f} % of samples are at full scale (clipped). '
          'Record again a little further from the microphone.')
if info['peak'] < 0.05:
    print('  Warning: the recording is very quiet; its noise floor will matter.')
x, t_start = loudest_segment(x_all, fs, SEG_S)
t = np.arange(len(x)) / fs
print(f'Using the loudest {len(x) / fs:.2f} s, from {t_start:.2f} s, scaled to a peak of 1.')


# %% Stage 1: the gammatone filter bank (given)
def erb(f):
    """Glasberg and Moore's equivalent rectangular bandwidth at f Hz, in Hz."""
    return 24.7 * (4.37 * f / 1000.0 + 1.0)


def erb_space(f_lo, f_hi, n):
    """n center frequencies evenly spaced on the ERB-number scale."""
    e = lambda f: 21.4 * np.log10(4.37 * f / 1000.0 + 1.0)
    e_inv = lambda E: (10.0 ** (E / 21.4) - 1.0) * 1000.0 / 4.37
    return e_inv(np.linspace(e(f_lo), e(f_hi), n))


def gammatone_kernel(fc, fs, order=ORDER, dur=KERNEL_S):
    """Sampled impulse response t^(n-1) exp(-2 pi b t) cos(2 pi fc t),
    b = 1.019 ERB(fc), scaled to a gain of 1 at fc."""
    tk = np.arange(int(round(dur * fs))) / fs
    b = 1.019 * erb(fc)
    g = tk ** (order - 1) * np.exp(-2 * np.pi * b * tk) * np.cos(2 * np.pi * fc * tk)
    gain = np.abs(np.sum(g * np.exp(-2j * np.pi * fc * tk)))
    return g / gain


def filter_bank(x, fs, fcs):
    """Every channel's output, one row per channel (n_ch x len(x)), by FFT
    convolution of x with each gammatone kernel, cut to the length of x."""
    kernels = [gammatone_kernel(f, fs) for f in fcs]
    nfft = 1 << int(np.ceil(np.log2(len(x) + len(kernels[0]) - 1)))
    X = np.fft.rfft(x, nfft)
    Y = np.empty((len(fcs), len(x)))
    for k, g in enumerate(kernels):
        Y[k] = np.fft.irfft(X * np.fft.rfft(g, nfft), nfft)[:len(x)]
    return Y


fcs = erb_space(F_LO, F_HI, N_CH)
Y_left = filter_bank(x, fs, fcs)
print(f'Filter bank: {N_CH} channels from {fcs[0]:.0f} to {fcs[-1]:.0f} Hz. '
      f'Channel RMS ranges from {Y_left.std(axis=1).min():.3f} to {Y_left.std(axis=1).max():.3f}.')


# %% The two ears (given)
def itd_of_azimuth(az_deg, a=HEAD_A, c=SOUND_C):
    """Woodworth's ITD in s for azimuth az_deg (degrees, + is left, |az| <= 90).
    Positive ITD: the right ear hears the sound later."""
    th = np.radians(az_deg)
    return a / c * (th + np.sin(th))


def delay_signal(x, tau, fs):
    """x delayed by tau seconds (any amount, + is later), by multiplying its
    Fourier transform by exp(-i 2 pi f tau) after zero padding, so the end
    does not wrap around to the start."""
    pad = int(np.ceil(abs(tau) * fs)) + 64
    nfft = 1 << int(np.ceil(np.log2(len(x) + pad)))
    f = np.fft.rfftfreq(nfft, 1.0 / fs)
    Xf = np.fft.rfft(x, nfft) * np.exp(-2j * np.pi * f * tau)
    Xf[-1] = 0.0                       # drop the Nyquist bin, which cannot carry a delay
    return np.fft.irfft(Xf, nfft)[:len(x)]


def pure_tone(f, fs, dur=TONE_S, amp=TONE_AMP):
    """A tone of f Hz with 5 ms raised-cosine ramps."""
    tt = np.arange(int(round(dur * fs))) / fs
    s = amp * np.sin(2 * np.pi * f * tt)
    r = int(round(0.005 * fs))
    ramp = 0.5 - 0.5 * np.cos(np.pi * np.arange(r) / r)
    s[:r] *= ramp
    s[-r:] *= ramp[::-1]
    return s


print(f'Woodworth: azimuth {TEST_AZ:.0f} deg gives ITD {1e6 * itd_of_azimuth(TEST_AZ):.0f} us; '
      f'90 deg gives {1e6 * itd_of_azimuth(90):.0f} us.')


# %% Stage 2: phase-locked spikes
def make_spikes(Y, fs, n_fibers, rng):
    """Spike times of n_fibers auditory nerve fibers for every channel.

    Y         filter bank output, one row per channel (n_ch x n_samples)
    fs        sampling rate, Hz; use dt = 1/fs as the time step
    n_fibers  fibers per channel
    rng       a numpy random generator; every fiber must get its own numbers

    Returns spikes, a list with one entry per channel; each entry is a list
    of n_fibers arrays of spike times in seconds.
    """
    n_ch = Y.shape[0]
    # TODO: write the fibers here, following stage 2 of the background page.
    #   For each channel: half-wave rectify the output, low-pass it with
    #   LP_STAGES first-order stages at LP_FC each (the hair cell membrane;
    #   the time constant of a stage is 1 / (2 pi LP_FC), not 1 / LP_FC),
    #   and turn it into a rate r = R_SP + GAIN * (low-passed), clipped at
    #   R_MAX. Then for each fiber, fire in a time step with probability
    #   r * dt, and not at all for T_REF after a spike. Draw fresh random
    #   numbers for every fiber (and, when you call this for the other ear,
    #   for every fiber of that ear too).
    spikes = [[np.array([]) for _ in range(n_fibers)] for _ in range(n_ch)]   # placeholder: no spikes yet
    return spikes


def vector_strength(spike_times, f):
    """Vector strength of spike_times (s) at frequency f (Hz): 1 when every
    spike falls at the same phase of the cycle, near 0 when phase is ignored.
    Returns NaN when there are no spikes."""
    # TODO: write the vector strength from the background page (Goldberg
    #   and Brown, 1969): put a unit arrow at the phase 2 pi f t of every
    #   spike, add them up, and divide the length of the sum by the number
    #   of spikes.
    return np.nan   # placeholder: not computed yet


spikes_left = make_spikes(Y_left, fs, N_FIBERS, rng)
n_spk = sum(len(s) for ch in spikes_left for s in ch)
print(f'Left ear: {n_spk} spikes from {N_CH * N_FIBERS} fibers '
      f'({n_spk / (N_CH * N_FIBERS * len(x) / fs):.1f} spikes/s per fiber).')


# %% Vector strength against frequency, pure tones at every center frequency (given loop)
vs = np.full(N_CH, np.nan)
for k, f in enumerate(fcs):
    y = filter_bank(pure_tone(f, fs), fs, [f])       # one channel, at the tone
    sp = make_spikes(y, fs, N_FIBERS, rng)[0]
    pooled = np.concatenate(sp)
    vs[k] = vector_strength(pooled[pooled >= SKIP_S], f)
if np.all(np.isnan(vs)):
    print('Vector strength: not computed yet.')
else:
    print('Vector strength at ' + ', '.join(f'{fcs[k]:.0f} Hz {vs[k]:.2f}' for k in (0, N_CH // 3, 2 * N_CH // 3, N_CH - 1)) + '.')


# %% Stage 3: the Jeffress circuit
def coincidence_counts(spikes_L, spikes_R, fs, delays, w):
    """Coincidence counts of every detector in every channel.

    spikes_L, spikes_R  spike times of each ear, as make_spikes returns them
    fs                  sampling rate, Hz
    delays              the detectors' internal delays delta_k, s (added to the left ear)
    w                   coincidence half-width, s

    Returns counts, an array n_ch x len(delays): for each channel and each
    detector, the number of pairs of a left and a right spike, from the same
    channel, with |t_L + delta_k - t_R| < w.
    """
    n_ch = len(spikes_L)
    counts = np.zeros((n_ch, len(delays)))
    # TODO: count the coincidences here. Comparing every pair of spikes is
    #   slow; the background page suggests binning each channel's pooled
    #   spikes per ear at dt = 1/fs, shifting the left counts by delta_k,
    #   smoothing them with a box 2w wide and taking the dot product with
    #   the right counts, one per detector. Check it against the exact pair
    #   count on a few spikes.
    return counts   # placeholder: all zeros


def estimate_direction(total, delays):
    """The ITD (s) and azimuth (degrees, + is left) that the summed counts
    point to. Returns (nan, nan) when the counts are all zero."""
    # TODO: find the detector with the largest total, refine its delay with a
    #   parabola through it and its two neighbors (see "Spike times on a
    #   grid" on the background page; the first and last detectors have only
    #   one neighbor, so use their own delay), and turn the ITD into an azimuth by
    #   inverting itd_of_azimuth from a table. An estimate can land just past
    #   the largest ITD in the table: treat it as 90 degrees on that side.
    return np.nan, np.nan   # placeholder: not estimated yet


itd_true = itd_of_azimuth(TEST_AZ)
Y_right = filter_bank(delay_signal(x, itd_true, fs), fs, fcs)
spikes_right = make_spikes(Y_right, fs, N_FIBERS, rng)
counts = coincidence_counts(spikes_left, spikes_right, fs, DELAYS, W)
itd_est, az_est = estimate_direction(counts.sum(axis=0), DELAYS)
print(f'One source at {TEST_AZ:.0f} deg (ITD {1e6 * itd_true:.0f} us): ' +
      ('not estimated yet.' if np.isnan(itd_est) else f'estimated ITD {1e6 * itd_est:.0f} us, azimuth {az_est:.1f} deg.'))


# %% Sweep the source from 90 deg right to 90 deg left (given loop)
est_az = np.full(len(AZIMUTHS), np.nan)
for i, az in enumerate(AZIMUTHS):
    YR = filter_bank(delay_signal(x, itd_of_azimuth(az), fs), fs, fcs)
    sL = make_spikes(Y_left, fs, N_FIBERS, rng)     # fresh spikes in both ears for every direction
    sR = make_spikes(YR, fs, N_FIBERS, rng)
    c = coincidence_counts(sL, sR, fs, DELAYS, W)
    est_az[i] = estimate_direction(c.sum(axis=0), DELAYS)[1]
sweep_rms = np.nan
if not np.all(np.isnan(est_az)):
    sweep_rms = np.sqrt(np.nanmean((est_az - AZIMUTHS) ** 2))
    print(f'Sweep: RMS error {sweep_rms:.1f} deg over {np.sum(~np.isnan(est_az))} of {len(AZIMUTHS)} directions.')


# %% Plots (given)
def plot_cochleagram(ax_overview, ax_zoom, Y, fs, fcs, t0, t1):
    """Your voice as the filter bank sees it. Overview: each channel's level
    in 5 ms frames, in dB. Zoom: the half-wave rectified outputs from t0 to
    t1 seconds, where single cycles show."""
    hop = int(round(0.005 * fs))
    nfr = Y.shape[1] // hop
    lev = np.sqrt(np.mean(Y[:, :nfr * hop].reshape(len(fcs), nfr, hop) ** 2, axis=2))
    db = 20 * np.log10(lev / lev.max() + 1e-6)
    ax_overview.imshow(db, aspect='auto', origin='lower', cmap='magma', vmin=-50, vmax=0,
                       extent=[0, nfr * hop / fs, -0.5, len(fcs) - 0.5])
    ax_overview.set_title('Cochleagram: channel level (dB)')
    ax_overview.set_xlabel('Time (s)')
    i0, i1 = int(t0 * fs), int(t1 * fs)
    z = np.maximum(Y[:, i0:i1], 0)
    ax_zoom.imshow(z / (z.max() or 1), aspect='auto', origin='lower', cmap='gray_r',
                   extent=[1000 * t0, 1000 * t1, -0.5, len(fcs) - 0.5])
    ax_zoom.set_title('Rectified output, zoomed in')
    ax_zoom.set_xlabel('Time (ms)')
    for ax in (ax_overview, ax_zoom):
        ticks = np.arange(0, len(fcs), 6)
        ax.set_yticks(ticks)
        ax.set_yticklabels([f'{fcs[k]:.0f}' for k in ticks])
        ax.set_ylabel('Center frequency (Hz)')


def plot_channel_raster(ax, y, spikes_ch, fs, t0, t1, fc):
    """One channel: its filtered wave on top, and one row of spikes per fiber
    below, from t0 to t1 seconds."""
    i0, i1 = int(t0 * fs), int(t1 * fs)
    tt = 1000 * np.arange(i0, i1) / fs
    yy = y[i0:i1] / (np.max(np.abs(y[i0:i1])) or 1)
    n = len(spikes_ch)
    ax.plot(tt, n + 1.5 + 1.2 * yy, color='tab:blue', linewidth=0.9)
    for k, s in enumerate(spikes_ch):
        s = s[(s >= t0) & (s < t1)]
        ax.vlines(1000 * s, k + 0.6, k + 1.4, color='k', linewidth=0.8)
    ax.set_xlim(1000 * t0, 1000 * t1)
    ax.set_ylim(0.3, n + 3)
    ax.set_xlabel('Time (ms)')
    ax.set_ylabel('Fiber')
    ax.set_title(f'Channel at {fc:.0f} Hz: filtered wave and spikes')


def plot_detectors(ax_img, ax_sum, counts, delays, fcs, itd_true, itd_est):
    """The detector counts for one source: each channel's rise above its own
    minimum as an image, and the sum over channels, with the true ITD (dashed)
    and the estimate (dotted)."""
    d_ms = 1000 * delays
    rise = counts - counts.min(axis=1, keepdims=True)
    ax_img.imshow(rise, aspect='auto', origin='lower', cmap='viridis',
                  extent=[d_ms[0], d_ms[-1], -0.5, len(fcs) - 0.5])
    ticks = np.arange(0, len(fcs), 6)
    ax_img.set_yticks(ticks)
    ax_img.set_yticklabels([f'{fcs[k]:.0f}' for k in ticks])
    ax_img.set_ylabel('Center frequency (Hz)')
    ax_img.set_title('Detector counts by channel')
    ax_sum.plot(d_ms, counts.sum(axis=0), color='k')
    for ax in (ax_img, ax_sum):
        ax.axvline(1000 * itd_true, color='tab:red', linestyle='--', linewidth=1)
        if not np.isnan(itd_est):
            ax.axvline(1000 * itd_est, color='tab:green', linestyle=':', linewidth=1.5)
    ax_sum.set_xlabel('Internal delay (ms)')
    ax_sum.set_ylabel('Summed counts')


fig, axes = plt.subplots(2, 3, figsize=(15, 8.5))
t_zoom = 0.4 * len(x) / fs                       # a moment in the middle of the segment, s
plot_cochleagram(axes[0, 0], axes[0, 1], Y_left, fs, fcs, t_zoom, t_zoom + 0.030)
k500 = int(np.argmin(np.abs(fcs - 500)))       # the channel nearest 500 Hz
plot_channel_raster(axes[0, 2], Y_left[k500], spikes_left[k500], fs, t_zoom, t_zoom + 0.020, fcs[k500])
ax = axes[1, 0]
ax.semilogx(fcs, vs, 'o-', color='k', markersize=3)
ax.set_ylim(0, 1)
ax.set_xlabel('Tone frequency (Hz)')
ax.set_ylabel('Vector strength')
ax.set_title('Phase locking' + (' (not computed yet)' if np.all(np.isnan(vs)) else ''))
fig.delaxes(axes[1, 1])
gs = axes[1, 1].get_subplotspec().subgridspec(2, 1, hspace=0.05, height_ratios=[1.4, 1])
ax_img, ax_sum = fig.add_subplot(gs[0]), fig.add_subplot(gs[1])
plot_detectors(ax_img, ax_sum, counts, DELAYS, fcs, itd_true, itd_est)
ax_img.set_xticklabels([])
ax = axes[1, 2]
ax.plot([-90, 90], [-90, 90], color='gray', linewidth=1)
ax.plot(AZIMUTHS, est_az, 'o', color='k')
ax.set_xlim(-95, 95)
ax.set_ylim(-95, 95)
ax.set_xlabel('True azimuth (deg, + is left)')
ax.set_ylabel('Estimated azimuth (deg)')
ax.set_title('Your circuit pointing' + (' (not estimated yet)' if np.all(np.isnan(est_az)) else ''))
fig.tight_layout()
plt.show()


# %% What is left
todo = []
if n_spk == 0:
    todo.append('write make_spikes (no spikes yet)')
if np.all(np.isnan(vs)):
    todo.append('write vector_strength (no phase locking measured yet)')
if not np.any(counts):
    todo.append('write coincidence_counts (the detector counts are all zero)')
if np.isnan(itd_est):
    todo.append('write estimate_direction (no direction yet)')
if todo:
    print('Still to do: ' + '; '.join(todo) + '.')
elif N_FIBERS >= 20 and sweep_rms > 10:
    print('All four parts return something, but the sweep is off by more than 10 degrees RMS. Check the '
          'vector strength first (about 0.65 at low frequencies), then the sign of the shift, then that '
          'each ear draws its own random numbers.')
else:
    print('All four parts written. Check the sign of your estimates with a source you know, then try fewer fibers.')
