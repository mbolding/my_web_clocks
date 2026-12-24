function [f, S] = power_spectrum(img, edges)
% POWER_SPECTRUM  Ring-averaged power spectrum of one image.
%   img    a 2-D array (any size, square or not)
%   edges  ring edges in cycles per pixel, equally spaced in log f
% Returns f, the ring centers, and S, the mean power in each ring (NaN for a
% ring with no FFT points in it).
f = sqrt(edges(1:end-1) .* edges(2:end));
% TODO: write the spectrum here. The steps, with the window's formula and the
%   order of the FFT's frequencies, are on the background page, "Building
%   it", step 2: take away the mean, apply a 2-D Hann window (.*, point by point), take the 2-D
%   FFT, turn it into power normalized by the window, find the frequency of
%   every FFT point, and average the power over the points in each ring
%   edges(i) <= f < edges(i+1). (hann needs a toolbox; build the window from
%   the page's formula.)
S = nan(size(f));   % placeholder: not computed yet
end
