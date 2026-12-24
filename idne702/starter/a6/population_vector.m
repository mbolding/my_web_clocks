function est = population_vector(counts, prefs)
% POPULATION_VECTOR  The population vector estimate (radians, 0 to 2 pi)
%   from one trial: atan2(sum n_i sin theta_i, sum n_i cos theta_i).
%   Returns NaN when the decoder has no answer: no spikes at all, or
%   arrows that cancel exactly. What to do then is up to you (TODO 1).
counts = counts(:)';
prefs = prefs(:)';
x = sum(counts .* cos(prefs));
y = sum(counts .* sin(prefs));
tot = sum(counts);
% cos and sin of 90 and 180 degrees are not exactly 0 in floating point,
% so test "the arrows cancel" with a tolerance.
if tot == 0 || (abs(x) < 1e-9 * tot && abs(y) < 1e-9 * tot)
    est = NaN;
else
    est = mod(atan2(y, x), 2 * pi);
end
end
