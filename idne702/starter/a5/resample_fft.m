function y = resample_fft(x, n_out)
% RESAMPLE_FFT  x resampled to n_out samples by keeping (or zero padding) its
% Fourier transform below the lower of the two Nyquist frequencies. The same
% method as resample_fft in a5_starter.py. Returns a row vector.
x = x(:)';
n = numel(x);
X = fft(x);
kmax = floor((min(n, n_out) - 1) / 2);
Y = zeros(1, n_out);
Y(1:kmax + 1) = X(1:kmax + 1);
if kmax > 0
    Y(end - kmax + 1:end) = X(end - kmax + 1:end);
end
y = real(ifft(Y)) * n_out / n;
end
