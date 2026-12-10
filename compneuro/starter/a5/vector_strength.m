function vs = vector_strength(spike_times, f)
% VECTOR_STRENGTH  Vector strength of spike_times (s) at frequency f (Hz): 1
% when every spike falls at the same phase of the cycle, near 0 when phase is
% ignored. Returns NaN when there are no spikes.
% TODO: write the vector strength from the background page (Goldberg and
%   Brown, 1969): put a unit arrow at the phase 2 pi f t of every spike, add
%   them up, and divide the length of the sum by the number of spikes.
vs = NaN;   % placeholder: not computed yet
end
