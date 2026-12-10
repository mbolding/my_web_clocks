function [f, S] = power_spectrum(img, edges)
% POWER_SPECTRUM  Ring-averaged power spectrum of one image.
%   img    a 2-D array (any size, square or not)
%   edges  ring edges in cycles per pixel, equally spaced in log f
% Returns f, the ring centers, and S, the mean power in each ring (NaN for a
% ring with no FFT points in it).
f = sqrt(edges(1:end-1) .* edges(2:end));
% TODO: write the spectrum here (steps on the background page, "Building it", 2).
%   Subtract the mean, multiply by a 2D Hann window h (the outer product of
%   two 1-D windows, 0.5 - 0.5*cos(2*pi*(0:n-1)'/(n-1)); hann itself needs a
%   toolbox), take fft2, and form P = abs(fft2(h .* s)).^2 / sum(h(:).^2).
%   The frequency of every FFT point is sqrt(fx^2 + fy^2), with
%   fx = [0:n/2-1, -n/2:-1]/n for an even n (use meshgrid for the 2-D grid).
%   Average P over the points in each ring edges(i) <= f < edges(i+1).
S = nan(size(f));   % placeholder: not computed yet
end
