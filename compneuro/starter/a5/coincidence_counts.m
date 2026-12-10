function counts = coincidence_counts(spikes_L, spikes_R, fs, delays, w)
% COINCIDENCE_COUNTS  Coincidence counts of every detector in every channel.
%
%   spikes_L, spikes_R  spike times of each ear, as make_spikes returns them
%   fs                  sampling rate, Hz
%   delays              the detectors' internal delays delta_k, s (added to the left ear)
%   w                   coincidence half-width, s
%
% Returns counts, an array n_ch x numel(delays): for each channel and each
% detector, the number of pairs of a left and a right spike, from the same
% channel, with |t_L + delta_k - t_R| < w.
n_ch = size(spikes_L, 1);
counts = zeros(n_ch, numel(delays));
% TODO: count the coincidences here. Comparing every pair of spikes is slow;
%   the background page suggests binning each channel's pooled spikes per ear
%   at dt = 1/fs, shifting the left counts by delta_k, smoothing them with a
%   box 2w wide and taking the dot product with the right counts, one per
%   detector. Check it against the exact pair count on a few spikes.
end
