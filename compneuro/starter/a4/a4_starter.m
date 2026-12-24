% A4 starter: a retina-style linear-nonlinear model on natural images
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   Natural images have most of their power at low spatial frequencies (the
%   power falls about as 1/f^2). A center-surround filter, like a retinal
%   ganglion cell's, turns down the low frequencies and so flattens
%   ("whitens") the spectrum over a band. You apply the model to natural
%   images and measure how far the spectrum is flattened, and over which
%   frequencies.
%
% What it gives you
%   - load_images.m: reads Olshausen and Field's ten unwhitened natural
%     images (IMAGES_RAW.mat) or a folder of your own photos, and turns each
%     into a 512 by 512 contrast image. With neither, it makes a SYNTHETIC
%     1/f test image so the script still runs; that is not a natural image,
%     so do not report results from it.
%   - The model parts: dog_kernel.m (the difference-of-Gaussians filter with
%     the page's starting values), filter_image.m (convolve and crop the
%     border), rectify.m (ON and OFF rectifiers) and rank_transform.m
%     (Laughlin's nonlinearity).
%   - Plotting helpers: plot_kernel.m, plot_before_after.m, plot_spectra.m.
%
% What is left for you (the minimum)
%   1. power_spectrum.m: the ring-averaged power spectrum of an image (Hann
%      window, 2-D FFT, rings equally spaced in log f). Until you write it,
%      it returns NaN, so the spectrum plot is empty.
%   2. Apply the model to every image: the filter, then the nonlinearity.
%      Until you do, the output images are blank.
%   3. The spectra before and after, the slope of each, and the band of
%      frequencies over which the output is flat.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: make the folder that holds this file the current
%   folder, open this file and run it section by section (sections start
%   with "%%"), or type a4_starter at the prompt. Keep the helper files
%   (a4_params.m, load_images.m, load_photo.m, synthetic_image.m,
%   dog_kernel.m, filter_image.m, rectify.m, rank_transform.m,
%   power_spectrum.m, plot_kernel.m, plot_before_after.m, plot_spectra.m) in
%   the same folder. No toolboxes are needed. A Python version,
%   a4_starter.py, does the same thing with the same names.
%
% Data it expects (in the current folder)
%   - IMAGES_RAW.mat from https://www.rctn.org/bruno/sparsenet/ (about
%     20 MB): a MATLAB version 5 file holding one variable, IMAGESr,
%     512 by 512 by 10, which load reads. Not IMAGES.mat, which is already
%     whitened. Each image in it has had its mean taken away, so
%     the original light level is not in the file; the loader scales each to
%     an RMS contrast of CONTRAST_SD.
%   - Or a subfolder called photos holding your own JPEG or PNG photos
%     (trees, grass, rocks; few straight edges), each at least 512 pixels on
%     its shorter side. Set P.SOURCE = 'photos' in a4_params.m to use them
%     even when the .mat file is there.

%% Parameters (see a4_params.m)
P = a4_params();
N = P.N;
BORDER = P.BORDER;
F_EDGES = P.F_EDGES;
F_CENTERS = P.F_CENTERS;
FIT_LO = P.FIT_LO;
FIT_HI = P.FIT_HI;

%% Loading the images (given)
[images, source_label] = load_images(P);
n_img = size(images, 3);
sd = zeros(1, n_img);
for i = 1:n_img
    im = images(:, :, i);
    sd(i) = std(im(:), 1);
end
fprintf('Images: %d of %d by %d pixels, from %s; RMS contrast %.2f.\n', ...
        n_img, N, N, source_label, mean(sd));

%% The model (given): a difference-of-Gaussians filter and two nonlinearities
kernel = dog_kernel(P.SIGMA_C, P.SIGMA_S, P.W_C, P.W_S, P.KSIZE);
fprintf('Kernel: %d by %d, sum %.3f (= w_c - w_s, the gain for uniform light).\n', ...
        P.KSIZE, P.KSIZE, sum(kernel(:)));
plot_kernel(kernel);

%% Apply the model to every image
n_out = N - 2 * BORDER;
G = zeros(n_out, n_out, n_img);       % the drive g for each image
R_ON = zeros(n_out, n_out, n_img);    % ON responses
R_OFF = zeros(n_out, n_out, n_img);   % OFF responses
% TODO: for each image, filter it to get the drive g, then pass g through
%   the nonlinearity to get the ON and OFF responses, using the helpers
%   (filter_image.m and rectify.m, or rank_transform.m for Laughlin's
%   nonlinearity; each file's comment gives its arguments). Fill G, R_ON and
%   R_OFF.

plot_before_after(images(:, :, 1), G(:, :, 1), R_ON(:, :, 1), R_OFF(:, :, 1), ...
                  sprintf('Image 1 of %d: %s', n_img, source_label));

%% The spectra before and after, and where the output is flat
S_IN = nan(n_img, numel(F_CENTERS));    % input spectrum of each image
S_OUT = nan(n_img, numel(F_CENTERS));   % spectrum of the drive g
alpha = NaN;                 % the input's exponent: S ~ A / f^alpha
band = [];                   % [f_low f_high], where the output is flat
% TODO: fill S_IN and S_OUT with power_spectrum for every image (compare the
%   input cropped by BORDER on each side too, to check the crop does not
%   matter).
% TODO: fit a line to log10 S against log10 f for the mean input spectrum
%   between FIT_LO and FIT_HI (polyfit); its slope is -alpha.
% TODO: find the band where the output is flat: for example, where the local
%   slope of log S_out against log f is between -0.5 and 0.5, or where S_out
%   stays within a factor of 2 of its mean. Report it with the rule you
%   used (the band depends on the rule and on the number of rings), and what
%   sets each end.

plot_spectra(F_CENTERS, mean(S_IN, 1), mean(S_OUT, 1), ...
             sprintf('Mean over %d image(s): %s', n_img, source_label), band);

if isempty(band)
    band_text = 'not found yet';
else
    band_text = sprintf('%.3f to %.3f cycles per pixel', band(1), band(2));
end
fprintf('alpha = %.2f; flat band = %s\n', alpha, band_text);
if isnan(alpha) || isempty(band)
    fprintf(['Still to do: power_spectrum (TODO 1), applying the filter and the ', ...
             'nonlinearity to every image (TODO 2), and the spectra before and after, ', ...
             'alpha and the flat band (TODO 3).\n']);
else
    fprintf('Alpha and the band are filled in. Report the band with the rule you used.\n');
end
