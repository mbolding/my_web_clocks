function times = find_spikes(t, V, threshold, rearm)
% FIND_SPIKES  Spike times (ms) in one voltage trace.
%   times = find_spikes(t, V) returns the upward crossings of 0 mV,
%   interpolated between samples, as a row. After a spike another is counted
%   only once V has fallen back below rearm (-20 mV unless given).
if nargin < 3, threshold = 0.0; end
if nargin < 4, rearm = -20.0; end
times = zeros(1, 0);
armed = true;
for i = 1:numel(V) - 1
    if armed && V(i) < threshold && V(i + 1) >= threshold
        times(end + 1) = t(i) + (threshold - V(i)) / (V(i + 1) - V(i)) * (t(i + 1) - t(i));
        armed = false;
    end
    if V(i + 1) < rearm
        armed = true;
    end
end
end
