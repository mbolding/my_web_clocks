function x = synthetic_image(P)
% SYNTHETIC_IMAGE  A SYNTHETIC test image: Gaussian noise with amplitude
% falling as 1/f (power as 1/f^2) and random phases. It has the spectrum of a
% natural image but none of its edges or objects. Only so the script runs
% without data. (MATLAB's random numbers differ from numpy's, so the image is
% not the same as the Python one.)
rng(P.SEED);
N = P.N;
fx = [0:N/2-1, -N/2:-1] / N;           % FFT frequencies, cycles per pixel
[FX, FY] = meshgrid(fx, fx);
f = sqrt(FX .^ 2 + FY .^ 2);
amp = zeros(N);
amp(f > 0) = 1 ./ f(f > 0);
x = real(ifft2(fft2(randn(N)) .* amp));
x = x - mean(x(:));
x = P.CONTRAST_SD * x / std(x(:), 1);
end
