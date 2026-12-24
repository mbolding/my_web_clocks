function g = gammatone_kernel(fc, fs, order, dur)
% GAMMATONE_KERNEL  Sampled impulse response t^(n-1) exp(-2 pi b t) cos(2 pi fc t)
% with b = 1.019 ERB(fc) and ERB(fc) = 24.7 (4.37 fc / 1000 + 1), dur seconds
% long, scaled to a gain of 1 at fc. A row vector.
tk = (0:round(dur * fs) - 1) / fs;
b = 1.019 * 24.7 * (4.37 * fc / 1000 + 1);
g = tk .^ (order - 1) .* exp(-2 * pi * b * tk) .* cos(2 * pi * fc * tk);
gain = abs(sum(g .* exp(-2i * pi * fc * tk)));
g = g / gain;
end
