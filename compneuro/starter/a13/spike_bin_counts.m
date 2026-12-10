function counts = spike_bin_counts(neuron, times, n_neurons, bin_w, n_bins)
% SPIKE_BIN_COUNTS  Count events into bins: neuron(i) fired at times(i) (s).
%   Returns an n_neurons x n_bins matrix of counts in bins
%   [k bin_w, (k+1) bin_w). Events outside 0 to n_bins bin_w are dropped.
%   (Not the bin_counts of A7, which takes values and edges.)
k = floor(times(:) / bin_w);
ok = (k >= 0) & (k < n_bins);
neuron = neuron(:);
counts = accumarray([neuron(ok), k(ok) + 1], ones(sum(ok), 1), [n_neurons, n_bins]);
end
