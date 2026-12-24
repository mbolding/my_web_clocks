function f = minjerk(s)
% MINJERK  Fraction of a minimum-jerk reach covered at s = t / T_reach:
%   10 s^3 - 15 s^4 + 6 s^5, held at 0 before the reach and 1 after it.
s = min(max(s, 0), 1);
f = s .^ 3 .* (10 - 15 * s + 6 * s .^ 2);
end
