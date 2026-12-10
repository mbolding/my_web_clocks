function y = gauss_smooth(x, fs, fc)
% GAUSS_SMOOTH  Gaussian smoothing whose gain is 1/sqrt(2) at fc Hz.
%   y = gauss_smooth(x, fs, fc)
%   Zero phase, with the ends normalized so they are not pulled toward zero.
x = x(:);
sd = sqrt(log(2) / 2) / (pi * fc) * fs;     % kernel SD in samples
h = ceil(4 * sd);
k = exp(-0.5 * ((-h:h)' / sd) .^ 2);
num = conv(x, k, 'same');
den = conv(ones(size(x)), k, 'same');
y = num ./ den;
end
