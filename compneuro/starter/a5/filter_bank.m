function Y = filter_bank(x, fs, fcs, order, dur)
% FILTER_BANK  Every channel's output, one row per channel
% (numel(fcs) x numel(x)), by FFT convolution of x with each gammatone kernel
% (gammatone_kernel.m), cut to the length of x.
x = x(:)';
nk = round(dur * fs);
nfft = 2 ^ nextpow2(numel(x) + nk - 1);
X = fft(x, nfft);
Y = zeros(numel(fcs), numel(x));
for k = 1:numel(fcs)
    g = gammatone_kernel(fcs(k), fs, order, dur);
    y = real(ifft(X .* fft(g, nfft)));
    Y(k, :) = y(1:numel(x));
end
end
