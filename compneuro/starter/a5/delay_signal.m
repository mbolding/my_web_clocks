function y = delay_signal(x, tau, fs)
% DELAY_SIGNAL  x delayed by tau seconds (any amount, + is later), by
% multiplying its Fourier transform by exp(-i 2 pi f tau) after zero padding,
% so the end does not wrap around to the start. A row vector.
x = x(:)';
pad = ceil(abs(tau) * fs) + 64;
nfft = 2 ^ nextpow2(numel(x) + pad);
X = fft(x, nfft);
k = 0:nfft - 1;
f = k * fs / nfft;
f(k > nfft / 2) = f(k > nfft / 2) - fs;    % negative frequencies
X = X .* exp(-2i * pi * f * tau);
X(nfft / 2 + 1) = 0;                       % drop the Nyquist bin, which cannot carry a delay
y = real(ifft(X));
y = y(1:numel(x));
end
