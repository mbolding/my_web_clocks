function cols = blur_colors(n)
% BLUR_COLORS  One RGB row per blur level, from dark blue to yellow-green.
a = [0.27 0.23 0.52];
b = [0.60 0.80 0.25];
if n < 2
    cols = a;
    return
end
f = (0:n-1)' / (n - 1);
cols = (1 - f) * a + f * b;
end
