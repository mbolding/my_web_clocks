function prefs = preferred_directions(n)
% PREFERRED_DIRECTIONS  N preferred directions (radians), evenly spaced,
%   2 pi / N apart, starting at 0. A row vector.
prefs = (0:n - 1) * 2 * pi / n;
end
