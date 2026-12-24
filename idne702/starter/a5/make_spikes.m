function spikes = make_spikes(Y, fs, n_fibers, P)
% MAKE_SPIKES  Spike times of n_fibers auditory nerve fibers for every channel.
%
%   Y         filter bank output, one row per channel (n_ch x n_samples)
%   fs        sampling rate, Hz; use dt = 1/fs as the time step
%   n_fibers  fibers per channel
%   P         the hair cell and fiber parameters: P.R_SP, P.GAIN, P.R_MAX,
%             P.T_REF, P.LP_FC, P.LP_STAGES (set in a5_starter.m)
%
% Returns spikes, a cell array n_ch x n_fibers; each cell is a row vector of
% spike times in seconds. Draw random numbers with rand, which a5_starter.m
% seeds once, so every fiber gets its own numbers.
n_ch = size(Y, 1);
% TODO: write the fibers here, following stage 2 of the background page.
%   For each channel: half-wave rectify the output, low-pass it with
%   P.LP_STAGES first-order stages at P.LP_FC each (the hair cell membrane;
%   the time constant of a stage is 1 / (2 pi P.LP_FC), not 1 / P.LP_FC),
%   and turn it into a rate r = P.R_SP + P.GAIN * (low-passed), clipped at
%   P.R_MAX. Then for each fiber, fire in a time step with probability
%   r * dt, and not at all for P.T_REF after a spike. Draw fresh random
%   numbers for every fiber (and, when this is called for the other ear,
%   for every fiber of that ear too).
spikes = cell(n_ch, n_fibers);   % placeholder: no spikes yet
for k = 1:numel(spikes)
    spikes{k} = zeros(1, 0);
end
end
