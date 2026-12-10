function p = hist_props(rt, edges, n_total)
% HIST_PROPS  Counts of rt in the bins given by edges, as proportions of
%   n_total trials.
p = bin_counts(rt, edges) / max(1, n_total);
end
