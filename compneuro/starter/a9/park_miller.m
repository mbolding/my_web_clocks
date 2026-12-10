function u = park_miller(n, seed)
% PARK_MILLER  n uniform numbers in (0, 1) from the Park-Miller generator,
%   x <- 16807 x mod (2^31 - 1). Written the same way in a9_starter.py, so
%   both make the same session. Use rand for anything else you add.
m = 2147483647;
x = mod(seed, m);
if x == 0
    x = 1;
end
u = zeros(1, n);
for i = 1:n
    x = mod(16807 * x, m);
    u(i) = x / m;
end
end
