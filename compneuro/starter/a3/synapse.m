function [released, full] = synapse(spike_times, p, tau_rec)
% SYNAPSE  One release site with at most one docked vesicle, driven by a
%   spike train.
%
%   spike_times  presynaptic spike times (s), increasing
%   p            release probability of the site when it holds a vesicle
%   tau_rec      recovery time constant (s); 0 means the site always
%                refills before the next spike (no depression)
%
%   Returns two logical row vectors, one entry per spike:
%     released   true where this spike released the vesicle
%     full       true where the site held a vesicle when the spike arrived
%   The site starts full. At each spike, as in "Building it": an empty site
%   first refills with probability 1 - exp(-interval / tau_rec), which is
%   exact because refilling has no memory; then a full site releases with
%   probability p and is empty afterward. It uses rand, so seed with rng
%   first if you want a run to repeat.
t = spike_times(:)';
n = numel(t);
u_refill = rand(1, n);
u_release = rand(1, n);
released = false(1, n);
full = false(1, n);
has = true;
for j = 1:n
    if ~has && j > 1
        if tau_rec <= 0
            p_refill = 1;
        else
            p_refill = 1 - exp(-(t(j) - t(j - 1)) / tau_rec);
        end
        has = u_refill(j) < p_refill;
    end
    full(j) = has;
    if has && u_release(j) < p
        released(j) = true;
        has = false;
    end
end
end
