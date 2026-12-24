% A5 starter: a cochlear filter bank, phase locking and a Jeffress circuit
% BME 450/550 Computational Neuroscience, Spring 2027
%
% What it is for
%   Sound localization from timing. A sound on your left reaches your left
%   ear up to about 0.65 ms before your right, and listeners can hear
%   differences of about 10 microseconds. You build the three stages on the
%   background page: a filter bank that splits your voice into bands, nerve
%   fibers whose spikes phase lock to each band, and a Jeffress circuit of
%   delay lines and coincidence detectors that turns the interaural time
%   difference (ITD) into a direction.
%
% What it gives you
%   - read_wav.m: reads a WAV file (8, 16, 24 or 32-bit PCM or float, any
%     sampling rate, mono or stereo) without toolboxes, also in GNU Octave.
%     This script keeps one channel, removes the mean, warns about clipping
%     and resamples to FS = 48 kHz (resample_fft.m).
%   - loudest_segment.m: the loudest SEG_S seconds of the recording, scaled
%     to a peak of 1, which is what the rest of the script uses.
%   - The filter bank, stage 1 of the page: erb_space.m (center frequencies
%     evenly spaced on the ERB-number scale), gammatone_kernel.m (order 4,
%     b = 1.019 ERB(fc), 100 ms long, gain 1 at fc) and filter_bank.m (FFT
%     convolution of the sound with every kernel).
%   - The two ears: itd_of_azimuth.m (Woodworth's formula) and
%     delay_signal.m (a delay by any amount, not only whole samples, done in
%     the frequency domain on a zero-padded signal). The left ear hears the
%     sound as recorded and the right ear hears it delayed by the ITD, so a
%     positive ITD (and azimuth) means the source is on the left.
%   - pure_tone.m for measuring vector strength, and the loops that run
%     tones at every center frequency and sweep the source from 90 degrees
%     right to 90 degrees left.
%   - Plots: plot_cochleagram.m (your voice as the filter bank sees it),
%     plot_channel_raster.m (the filtered wave and a raster of one channel),
%     vector strength against frequency, plot_detectors.m (the detector
%     counts for one source), and estimated against true direction.
%
% What is left for you (the minimum)
%   1. make_spikes.m: stage 2, auditory nerve fibers whose spikes phase lock
%      to each channel's output. Until you write it, it returns no spikes.
%   2. vector_strength.m: how tightly spikes lock to a tone. Until you write
%      it, it returns NaN.
%   3. coincidence_counts.m: stage 3, the Jeffress circuit's detector
%      counts. Until you write it, it returns zeros.
%   4. estimate_direction.m: the ITD and azimuth that the counts point to.
%      Until you write it, it returns NaN.
%   Every place you need to write code is marked TODO.
%
% How to run it
%   MATLAB or GNU Octave: make the folder that holds this file the current
%   folder, open this file and run it section by section (sections start
%   with "%%"), or type a5_starter at the prompt. Keep the helper files
%   (read_wav.m, resample_fft.m, loudest_segment.m, erb_space.m,
%   gammatone_kernel.m, filter_bank.m, itd_of_azimuth.m, delay_signal.m,
%   pure_tone.m, make_spikes.m, vector_strength.m, coincidence_counts.m,
%   estimate_direction.m, plot_cochleagram.m, plot_channel_raster.m,
%   plot_detectors.m) in the same folder. No toolboxes are needed. A Python
%   version, a5_starter.py, does the same thing with the same names. As
%   given it runs in a few seconds; your spike and coincidence code decides
%   how long it takes after.
%
% Data it expects (in the current folder)
%   - a5_voice.wav: a few seconds of your own voice, saying "ah" or
%     speaking. The A5 task page (tasks/a5.html on the course site) records
%     it in your browser and saves it under this name, as 16-bit PCM mono
%     WAV. A WAV from any other recorder works too; rename it or change
%     WAV_FILE.
%   - a5_sample_vowel.wav: a synthetic "ah" vowel (1 s, 48 kHz, 16-bit PCM
%     mono, pitch falling from 125 to 112 Hz), used when a5_voice.wav is not
%     there, so the script runs before you record. It is not a voice;
%     report results from your own recording.

%% Parameters
WAV_FILE = 'a5_voice.wav';              % your recording
SAMPLE_FILE = 'a5_sample_vowel.wav';    % used if WAV_FILE is not there
FS = 48000;          % sampling rate everything is resampled to, Hz (dt = 1/FS, about 21 us)
SEG_S = 0.5;         % length of the loudest segment used, s

% Stage 1: the filter bank
N_CH = 32;           % channels
F_LO = 100;          % lowest center frequency, Hz
F_HI = 4000;         % highest center frequency, Hz
ORDER = 4;           % gammatone order n
KERNEL_S = 0.100;    % length of each gammatone impulse response, s

% Stage 2: hair cells and fibers (the values the background page's demo uses)
N_FIBERS = 20;       % fibers per channel per ear
P = struct();        % start empty, so nothing left over from another script carries in
P.R_SP = 10;         % spontaneous rate, spikes/s
P.GAIN = 4000;       % G, spikes/s per unit of low-passed, rectified output
P.R_MAX = 250;       % rate ceiling, spikes/s
P.T_REF = 1e-3;      % refractory period, s
P.LP_FC = 3000;      % cutoff of each hair cell low-pass stage, Hz
P.LP_STAGES = 4;     % number of first-order low-pass stages

% Stage 3: the Jeffress circuit
W = 75e-6;                    % coincidence half-width w, s
DELAYS = (-33:33) / FS;       % detector delays delta_k, one per sample, about -0.69 to +0.69 ms

% The head
HEAD_A = 0.0875;     % head radius a, m
SOUND_C = 343;       % speed of sound c, m/s

% Measurements
TONE_AMP = 0.05;     % amplitude of the pure tones for vector strength
TONE_S = 0.2;        % length of each tone, s
SKIP_S = 0.010;      % leave out the first 10 ms of spikes (the filters ringing up)
AZIMUTHS = -90:15:90;   % sweep, degrees, + is left
TEST_AZ = 30;        % the one source shown in the detector plot, degrees

SEED = 20270211;     % rand is seeded once here; every fiber in every ear then draws new numbers
rng(SEED);

%% Load the recording (given)
if exist(WAV_FILE, 'file')
    wav_path = WAV_FILE;
else
    wav_path = SAMPLE_FILE;
    fprintf('%s not found, so this run uses the synthetic vowel %s.\n', WAV_FILE, SAMPLE_FILE);
end
[x_all, fs_file, info] = read_wav(wav_path);
x_all = x_all - mean(x_all);
if fs_file ~= FS
    x_all = resample_fft(x_all, round(numel(x_all) * FS / fs_file));
end
fs = FS;
fprintf('Loaded %s: %.2f s at %d Hz, peak %.2f of full scale.\n', ...
        wav_path, info.seconds, info.fs_file, info.peak);
if info.clipped > 1e-4
    fprintf(['  Warning: %.2f %% of samples are at full scale (clipped). ', ...
             'Record again a little further from the microphone.\n'], 100 * info.clipped);
end
if info.peak < 0.05
    fprintf('  Warning: the recording is very quiet; its noise floor will matter.\n');
end
[x, t_start] = loudest_segment(x_all, fs, SEG_S);
fprintf('Using the loudest %.2f s, from %.2f s, scaled to a peak of 1.\n', numel(x) / fs, t_start);

%% Stage 1: the gammatone filter bank (given)
fcs = erb_space(F_LO, F_HI, N_CH);
Y_left = filter_bank(x, fs, fcs, ORDER, KERNEL_S);
ch_rms = std(Y_left, 1, 2);
fprintf('Filter bank: %d channels from %.0f to %.0f Hz. Channel RMS ranges from %.3f to %.3f.\n', ...
        N_CH, fcs(1), fcs(end), min(ch_rms), max(ch_rms));

%% The two ears (given)
fprintf('Woodworth: azimuth %.0f deg gives ITD %.0f us; 90 deg gives %.0f us.\n', ...
        TEST_AZ, 1e6 * itd_of_azimuth(TEST_AZ, HEAD_A, SOUND_C), 1e6 * itd_of_azimuth(90, HEAD_A, SOUND_C));

%% Stage 2: phase-locked spikes
% TODO: write make_spikes.m (the fibers) and vector_strength.m. The
%   instructions are in each file.
spikes_left = make_spikes(Y_left, fs, N_FIBERS, P);
n_spk = 0;
for k = 1:numel(spikes_left)
    n_spk = n_spk + numel(spikes_left{k});
end
fprintf('Left ear: %d spikes from %d fibers (%.1f spikes/s per fiber).\n', ...
        n_spk, N_CH * N_FIBERS, n_spk / (N_CH * N_FIBERS * numel(x) / fs));

%% Vector strength against frequency, pure tones at every center frequency (given loop)
vs = nan(1, N_CH);
for k = 1:N_CH
    y = filter_bank(pure_tone(fcs(k), fs, TONE_S, TONE_AMP), fs, fcs(k), ORDER, KERNEL_S);   % one channel, at the tone
    sp = make_spikes(y, fs, N_FIBERS, P);
    pooled = [sp{1, :}];
    vs(k) = vector_strength(pooled(pooled >= SKIP_S), fcs(k));
end
if all(isnan(vs))
    fprintf('Vector strength: not computed yet.\n');
else
    show = [1, floor(N_CH / 3) + 1, floor(2 * N_CH / 3) + 1, N_CH];
    fprintf('Vector strength at %.0f Hz %.2f, %.0f Hz %.2f, %.0f Hz %.2f, %.0f Hz %.2f.\n', ...
            [fcs(show); vs(show)]);
end

%% Stage 3: the Jeffress circuit
% TODO: write coincidence_counts.m and estimate_direction.m. The
%   instructions are in each file.
itd_true = itd_of_azimuth(TEST_AZ, HEAD_A, SOUND_C);
Y_right = filter_bank(delay_signal(x, itd_true, fs), fs, fcs, ORDER, KERNEL_S);
spikes_right = make_spikes(Y_right, fs, N_FIBERS, P);
counts = coincidence_counts(spikes_left, spikes_right, fs, DELAYS, W);
[itd_est, az_est] = estimate_direction(sum(counts, 1), DELAYS, HEAD_A, SOUND_C);
if isnan(itd_est)
    fprintf('One source at %.0f deg (ITD %.0f us): not estimated yet.\n', TEST_AZ, 1e6 * itd_true);
else
    fprintf('One source at %.0f deg (ITD %.0f us): estimated ITD %.0f us, azimuth %.1f deg.\n', ...
            TEST_AZ, 1e6 * itd_true, 1e6 * itd_est, az_est);
end

%% Sweep the source from 90 deg right to 90 deg left (given loop)
est_az = nan(1, numel(AZIMUTHS));
for i = 1:numel(AZIMUTHS)
    YR = filter_bank(delay_signal(x, itd_of_azimuth(AZIMUTHS(i), HEAD_A, SOUND_C), fs), fs, fcs, ORDER, KERNEL_S);
    sL = make_spikes(Y_left, fs, N_FIBERS, P);     % fresh spikes in both ears for every direction
    sR = make_spikes(YR, fs, N_FIBERS, P);
    c = coincidence_counts(sL, sR, fs, DELAYS, W);
    [~, est_az(i)] = estimate_direction(sum(c, 1), DELAYS, HEAD_A, SOUND_C);
end
sweep_rms = NaN;
if ~all(isnan(est_az))
    ok = ~isnan(est_az);
    sweep_rms = sqrt(mean((est_az(ok) - AZIMUTHS(ok)) .^ 2));
    fprintf('Sweep: RMS error %.1f deg over %d of %d directions.\n', sweep_rms, sum(ok), numel(AZIMUTHS));
end

%% Plots (given)
figure('Position', [60 60 1300 760]);
t_zoom = 0.4 * numel(x) / fs;                      % a moment in the middle of the segment, s
plot_cochleagram(subplot(4, 3, [1 4]), subplot(4, 3, [2 5]), Y_left, fs, fcs, t_zoom, t_zoom + 0.030);
[~, k500] = min(abs(fcs - 500));                   % the channel nearest 500 Hz
subplot(4, 3, [3 6]);
plot_channel_raster(Y_left(k500, :), spikes_left(k500, :), fs, t_zoom, t_zoom + 0.020, fcs(k500));
subplot(4, 3, [7 10]);
semilogx(fcs, vs, 'ko-', 'MarkerSize', 3);
ylim([0, 1]);
xlabel('Tone frequency (Hz)'); ylabel('Vector strength');
if all(isnan(vs))
    title('Phase locking (not computed yet)');
else
    title('Phase locking');
end
plot_detectors(subplot(4, 3, 8), subplot(4, 3, 11), counts, DELAYS, fcs, itd_true, itd_est);
subplot(4, 3, [9 12]);
plot([-90, 90], [-90, 90], '-', 'Color', [0.5 0.5 0.5]);
hold on;
plot(AZIMUTHS, est_az, 'ko');
hold off;
xlim([-95, 95]); ylim([-95, 95]);
xlabel('True azimuth (deg, + is left)'); ylabel('Estimated azimuth (deg)');
if all(isnan(est_az))
    title('Your circuit pointing (not estimated yet)');
else
    title('Your circuit pointing');
end

%% What is left
todo = {};
if n_spk == 0
    todo{end + 1} = 'write make_spikes (no spikes yet)';
end
if all(isnan(vs))
    todo{end + 1} = 'write vector_strength (no phase locking measured yet)';
end
if ~any(counts(:))
    todo{end + 1} = 'write coincidence_counts (the detector counts are all zero)';
end
if isnan(itd_est)
    todo{end + 1} = 'write estimate_direction (no direction yet)';
end
if ~isempty(todo)
    msg = todo{1};
    for i = 2:numel(todo)
        msg = [msg, '; ', todo{i}];
    end
    fprintf('Still to do: %s.\n', msg);
elseif N_FIBERS >= 20 && sweep_rms > 10
    fprintf(['All four parts return something, but the sweep is off by more than 10 degrees RMS. Check the ', ...
             'vector strength first (about 0.65 at low frequencies), then the sign of the shift, then that ', ...
             'each ear draws its own random numbers.\n']);
else
    fprintf('All four parts written. Check the sign of your estimates with a source you know, then try fewer fibers.\n');
end
