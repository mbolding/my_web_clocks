# A4 starter: a retina-style linear-nonlinear model on natural images
# BME 450/550 Computational Neuroscience, Spring 2027
#
# What it is for
#   Natural images have most of their power at low spatial frequencies (the
#   power falls about as 1/f^2). A center-surround filter, like a retinal
#   ganglion cell's, turns down the low frequencies and so flattens ("whitens")
#   the spectrum over a band. You apply the model to natural images and measure
#   how far the spectrum is flattened, and over which frequencies.
#
# What it gives you
#   - load_images: reads Olshausen and Field's ten unwhitened natural images
#     (IMAGES_RAW.mat) or a folder of your own photos, and turns each into a
#     512 by 512 contrast image. With neither, it makes a SYNTHETIC 1/f test
#     image so the script still runs; that is not a natural image, so do not
#     report results from it.
#   - The model parts: dog_kernel (the difference-of-Gaussians filter with the
#     page's starting values), filter_image (convolve and crop the border),
#     rectify (ON and OFF rectifiers) and rank_transform (Laughlin's
#     nonlinearity).
#   - Plotting helpers: plot_kernel, plot_before_after and plot_spectra.
#
# What is left for you (the minimum)
#   1. power_spectrum: the ring-averaged power spectrum of an image (Hann
#      window, 2D FFT, rings equally spaced in log f). Until you write it, it
#      returns NaN, so the spectrum plot is empty.
#   2. Apply the model to every image: the filter, then the nonlinearity.
#      Until you do, the output images are blank.
#   3. The spectra before and after, the slope of each, and the band of
#      frequencies over which the output is flat.
#   Every place you need to write code is marked TODO.
#
# How to run it
#   Jupyter:  %run a4_starter.py   (or run it cell by cell; cells start with "# %%")
#   Terminal: python3 a4_starter.py
#   It needs numpy, scipy and matplotlib only.
#
# Data it expects (in the same folder as this file, or the folder you run it from)
#   - IMAGES_RAW.mat from https://www.rctn.org/bruno/sparsenet/ (about 20 MB):
#     a MATLAB version 5 file, which scipy.io.loadmat reads, holding one
#     variable, IMAGESr, 512 by 512 by 10. Not IMAGES.mat, which is already
#     whitened. Each image in it has had its mean taken away, so the
#     original light level is not in the file; the loader scales each to an
#     RMS contrast of CONTRAST_SD.
#   - Or a subfolder called photos/ holding your own JPEG or PNG photos (trees,
#     grass, rocks; few straight edges), each at least 512 pixels on its
#     shorter side. Set SOURCE = 'photos' to use them even when the .mat file
#     is there.

# %% Imports and parameters
import os

import matplotlib.pyplot as plt
import numpy as np
import scipy.io as sio
from scipy.signal import fftconvolve

N = 512              # images are N by N pixels
SOURCE = 'auto'      # 'auto' (the .mat file, then photos, then synthetic), 'mat', 'photos' or 'synthetic'
CONTRAST_SD = 0.35   # RMS contrast given to IMAGES_RAW and the synthetic image
GAMMA = 2.2          # phones store roughly luminance^(1/2.2); the loader undoes it

SIGMA_C = 1.0        # center width, pixels
SIGMA_S = 4.0        # surround width, pixels
W_C = 1.0            # center weight
W_S = 0.9            # surround weight (try 1)
KSIZE = 25           # kernel is KSIZE by KSIZE pixels, about +-3 sigma_s
BORDER = KSIZE // 2  # pixels cropped from each edge after filtering (12)
THETA = 0.0          # rectifier threshold, in the units of the drive g

F_EDGES = np.logspace(np.log10(0.004), np.log10(0.5), 25)   # ring edges, cycles per pixel
F_CENTERS = np.sqrt(F_EDGES[:-1] * F_EDGES[1:])             # ring centers (geometric mean)
FIT_LO, FIT_HI = 0.01, 0.2          # range for fitting the input's slope, cycles per pixel

SEED = 450           # for the synthetic image

try:
    HERE = os.path.dirname(os.path.abspath(__file__))
except NameError:    # run cell by cell, where __file__ is not set
    HERE = os.getcwd()


# %% Loading the images (given)
def find_file(name):
    """The path of `name` in this file's folder or the current folder, or None."""
    for folder in (HERE, os.getcwd()):
        p = os.path.join(folder, name)
        if os.path.exists(p):
            return p
    return None


def to_contrast(L):
    """Contrast s = (L - mean L) / mean L."""
    return (L - L.mean()) / L.mean()


def load_mat_images(path):
    """IMAGESr from IMAGES_RAW.mat, as an array (n_images, N, N), each image
    with zero mean and RMS contrast CONTRAST_SD, or None if it cannot be read."""
    try:
        x = sio.loadmat(path)['IMAGESr']           # 512 x 512 x 10, MATLAB order
        x = np.moveaxis(x, 2, 0)
    except NotImplementedError:                    # a MATLAB v7.3 (HDF5) file, if someone re-saved it
        try:
            import h5py                            # only if installed; the original (v5) file does not need it
        except ImportError:
            print('  IMAGES_RAW.mat is a MATLAB v7.3 file and h5py is not installed: '
                  'pip install h5py, or re-save it in MATLAB with save(..., \'-v7\').')
            return None
        with h5py.File(path, 'r') as f:
            x = np.array(f['IMAGESr']).transpose(0, 2, 1)   # HDF5 stores it transposed
    x = x.astype(float)
    x = x - x.mean(axis=(1, 2), keepdims=True)
    return CONTRAST_SD * x / x.std(axis=(1, 2), keepdims=True)


def load_photo(path):
    """One photo as an N by N contrast image, or None if it is too small.
    Gray = luminance-weighted mean of R, G and B; undo the gamma; shrink by
    averaging blocks of pixels; crop the central N by N square."""
    v = plt.imread(path)
    if v.dtype == np.uint8:                        # 8-bit JPEG values, 0 to 255
        v = v / 255.0
    elif v.dtype == np.uint16:
        v = v / 65535.0
    v = v.astype(float)
    if v.ndim == 3 and v.shape[2] >= 3:
        v = v[:, :, :3] @ np.array([0.2126, 0.7152, 0.0722])
    elif v.ndim == 3:                              # gray plus alpha
        v = v[:, :, 0]
    L = v ** GAMMA + 1e-4                          # luminance, kept above 0
    b = max(1, min(L.shape) // N)                  # block size for shrinking
    h, w = (L.shape[0] // b) * b, (L.shape[1] // b) * b
    L = L[:h, :w].reshape(h // b, b, w // b, b).mean(axis=(1, 3))
    if min(L.shape) < N:
        print(f'  skipped {os.path.basename(path)}: smaller than {N} pixels')
        return None
    r0, c0 = (L.shape[0] - N) // 2, (L.shape[1] - N) // 2
    return to_contrast(L[r0:r0 + N, c0:c0 + N])


def synthetic_image(seed):
    """A SYNTHETIC test image: Gaussian noise with amplitude falling as 1/f
    (power as 1/f^2) and random phases. It has the spectrum of a natural image
    but none of its edges or objects. Only so the script runs without data."""
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(N)
    f = np.sqrt(fx[:, None] ** 2 + fx[None, :] ** 2)
    amp = np.zeros_like(f)
    amp[f > 0] = 1.0 / f[f > 0]
    x = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp))
    x = x - x.mean()
    return CONTRAST_SD * x / x.std()


def load_images(source=SOURCE):
    """Returns (images, label): an array (n_images, N, N) of contrast images
    and a short description of where they came from."""
    mat = find_file('IMAGES_RAW.mat')
    photos = set()
    for folder in {HERE, os.getcwd()}:
        d = os.path.join(folder, 'photos')
        if os.path.isdir(d):
            photos |= {os.path.join(d, n) for n in os.listdir(d)
                       if os.path.splitext(n)[1].lower() in ('.jpg', '.jpeg', '.png')}
            if any(n.lower().endswith(('.heic', '.heif')) for n in os.listdir(d)):
                print(f'  Skipping the HEIC files in {d}: export them as JPEG or PNG first.')
    photos = sorted(photos)
    if source in ('auto', 'mat') and mat:
        x = load_mat_images(mat)
        if x is not None:
            return x, 'IMAGES_RAW.mat (Olshausen and Field)'
    if source in ('auto', 'photos') and photos:
        imgs = [im for im in (load_photo(p) for p in photos) if im is not None]
        if imgs:
            return np.array(imgs), f'{len(imgs)} photos from photos/'
    if find_file('IMAGES.mat') and not mat:
        print('  Found IMAGES.mat but not IMAGES_RAW.mat. IMAGES.mat is already whitened; '
              'download IMAGES_RAW.mat instead.')
    print('  No usable IMAGES_RAW.mat or photos found: using a SYNTHETIC 1/f test image.')
    return synthetic_image(SEED)[None], 'SYNTHETIC 1/f test image (not a natural image)'


images, source_label = load_images()
print(f'Images: {images.shape[0]} of {N} by {N} pixels, from {source_label}; '
      f'RMS contrast {images.std(axis=(1, 2)).mean():.2f}.')


# %% The model (given): a difference-of-Gaussians filter and two nonlinearities
def dog_kernel(sigma_c, sigma_s, w_c, w_s, size=KSIZE):
    """Center minus surround on a size by size grid. Each Gaussian is
    normalized to sum to 1, so w_c and w_s are their total weights."""
    r = np.arange(size) - size // 2
    rho2 = r[:, None] ** 2 + r[None, :] ** 2
    c = np.exp(-rho2 / (2 * sigma_c ** 2))
    s = np.exp(-rho2 / (2 * sigma_s ** 2))
    return w_c * c / c.sum() - w_s * s / s.sum()


def filter_image(img, k, border=BORDER):
    """The drive g: img convolved with kernel k, with `border` pixels cropped
    from each edge, where the kernel ran off the image."""
    g = fftconvolve(img, k, mode='same')
    return g[border:-border, border:-border]


def rectify(g, theta=THETA):
    """ON and OFF responses: [g - theta]+ and [-g - theta]+."""
    return np.maximum(g - theta, 0.0), np.maximum(-g - theta, 0.0)


def rank_transform(g):
    """Laughlin's nonlinearity: each pixel's rank among all pixels, divided by
    their number, so the output histogram is flat between 0 and 1."""
    r = np.empty(g.size)
    r[np.argsort(g, axis=None)] = np.arange(1, g.size + 1)
    return r.reshape(g.shape) / g.size


kernel = dog_kernel(SIGMA_C, SIGMA_S, W_C, W_S)
print(f'Kernel: {KSIZE} by {KSIZE}, sum {kernel.sum():.3f} (= w_c - w_s, the gain for uniform light).')


# %% Plotting helpers (given)
def plot_kernel(k):
    """The kernel as an image, and a slice through its center."""
    fig, ax = plt.subplots(1, 2, figsize=(9, 3.6))
    m = np.abs(k).max()
    ax[0].imshow(k, cmap='RdBu_r', vmin=-m, vmax=m)
    ax[0].set_title('Difference-of-Gaussians kernel')
    r = np.arange(k.shape[0]) - k.shape[0] // 2
    ax[1].plot(r, k[k.shape[0] // 2], 'k.-')
    ax[1].axhline(0, color='gray', linewidth=0.8)
    ax[1].set_xlabel('Distance from center (pixels)')
    ax[1].set_ylabel('Weight')
    ax[1].set_title('Slice through the center')
    fig.tight_layout()
    return fig


def plot_before_after(img, g, r_on, r_off, label):
    """The input (cropped to match g), the drive g, and the ON and OFF
    responses. Each panel is scaled to its own range."""
    b = (img.shape[0] - g.shape[0]) // 2
    shown = img[b:img.shape[0] - b, b:img.shape[1] - b]
    fig, ax = plt.subplots(1, 4, figsize=(14, 3.9))
    for a, x, t, cmap in zip(ax, (shown, g, r_on, r_off),
                             ('Input contrast s', 'Drive g (filtered)', 'ON: [g - theta]+', 'OFF: [-g - theta]+'),
                             ('gray', 'gray', 'Greys_r', 'Greys_r')):
        a.imshow(x, cmap=cmap)
        a.set_title(t)
        a.set_axis_off()
    fig.suptitle(label)
    fig.tight_layout()
    return fig


def plot_spectra(f, S_in, S_out, label, band=None):
    """Input and output power spectra on log-log axes. `band`, a pair of
    frequencies, is shaded if given."""
    fig, ax = plt.subplots(figsize=(6.5, 4.6))
    if band is not None:
        ax.axvspan(band[0], band[1], color='tab:green', alpha=0.12, label='flat band')
    ax.loglog(f, S_in, 'o-', color='0.45', label='input s')
    ax.loglog(f, S_out, 's-', color='tab:green', label='output g')
    ax.set_xlim(F_EDGES[0], F_EDGES[-1])
    if np.all(np.isnan(S_in)) and np.all(np.isnan(S_out)):
        ax.set_ylim(1e-4, 1e2)
        ax.text(0.5, 0.5, 'power_spectrum not written yet', transform=ax.transAxes,
                ha='center', va='center', color='0.4')
    ax.set_xlabel('Spatial frequency f (cycles per pixel)')
    ax.set_ylabel('Power')
    ax.set_title(label)
    ax.legend(loc='lower left')
    fig.tight_layout()
    return fig


plot_kernel(kernel)


# %% The power spectrum
def power_spectrum(img, edges=F_EDGES):
    """Ring-averaged power spectrum of one image.

    img    a 2-D array (any size, square or not)
    edges  ring edges in cycles per pixel, equally spaced in log f

    Returns (f, S): the ring centers and the mean power in each ring
    (NaN for a ring with no FFT points in it).
    """
    f = np.sqrt(edges[:-1] * edges[1:])
    # TODO: write the spectrum here. The steps, with the window's formula and
    #   the order of the FFT's frequencies, are on the background page,
    #   "Building it", step 2: take away the mean, apply a 2-D Hann window,
    #   take the 2-D FFT, turn it into power normalized by the window, find the
    #   frequency of every FFT point, and average the power over the points in
    #   each ring edges[i] <= f < edges[i+1].
    S = np.full(len(f), np.nan)   # placeholder: not computed yet
    return f, S


# %% Apply the model to every image
n_img, n_out = images.shape[0], N - 2 * BORDER
G = np.zeros((n_img, n_out, n_out))       # the drive g for each image
R_ON = np.zeros((n_img, n_out, n_out))    # ON responses
R_OFF = np.zeros((n_img, n_out, n_out))   # OFF responses
# TODO: for each image, filter it to get the drive g, then pass g through the
#   nonlinearity to get the ON and OFF responses, using the helpers above
#   (filter_image and rectify, or rank_transform for Laughlin's
#   nonlinearity). Fill G, R_ON and R_OFF.

plot_before_after(images[0], G[0], R_ON[0], R_OFF[0], f'Image 1 of {n_img}: {source_label}')


# %% The spectra before and after, and where the output is flat
S_IN = np.full((n_img, len(F_CENTERS)), np.nan)    # input spectrum of each image
S_OUT = np.full((n_img, len(F_CENTERS)), np.nan)   # spectrum of the drive g
alpha = np.nan                  # the input's exponent: S ~ A / f^alpha
band = None                     # (f_low, f_high), where the output is flat
# TODO: fill S_IN and S_OUT with power_spectrum for every image (compare the
#   input cropped by BORDER on each side too, to check the crop does not matter).
# TODO: fit a line to log10 S against log10 f for the mean input spectrum
#   between FIT_LO and FIT_HI; its slope is -alpha.
# TODO: find the band where the output is flat: for example, where the local
#   slope of log S_out against log f is between -0.5 and 0.5, or where S_out
#   stays within a factor of 2 of its mean. Report it with the rule you used
#   (the band depends on the rule and on the number of rings), and what sets
#   each end.

plot_spectra(F_CENTERS, S_IN.mean(axis=0), S_OUT.mean(axis=0),
             f'Mean over {n_img} image(s): {source_label}', band)

print(f'alpha = {alpha:.2f}; flat band = {band}')
if np.isnan(alpha) or band is None:
    print('Still to do: power_spectrum (TODO 1), applying the filter and the '
          'nonlinearity to every image (TODO 2), and the spectra before and after, '
          'alpha and the flat band (TODO 3).')
else:
    print('Alpha and the band are filled in. Report the band with the rule you used.')
plt.show()
