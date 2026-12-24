function K = release_counts(spike_times, n_syn, p, tau_rec)
% RELEASE_COUNTS  K, the number of the n_syn synapses that released on each
%   spike (a row vector, one entry per spike).
%
% TODO: write this. Every synapse sees the same spike_times, and each has
% its own random numbers (they are independent). You can call synapse once
% per synapse (about 4 minutes in Octave for all of N_LIST), or, faster, write the same steps for all n_syn sites at once
% with arrays, as "Building it" suggests. Read the faster route in TODO 3 of
% a3_starter.m first: it needs to know which synapses released on each
% spike, so you may want a function of your own that returns that, for
% release_counts to add up.
K = zeros(1, numel(spike_times));   % placeholder: no releases counted yet
end
