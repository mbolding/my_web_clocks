function k = dog_kernel(sigma_c, sigma_s, w_c, w_s, ksize)
% DOG_KERNEL  Center minus surround on a ksize by ksize grid. Each Gaussian is
% normalized to sum to 1, so w_c and w_s are their total weights.
r = (0:ksize-1) - floor(ksize / 2);
[X, Y] = meshgrid(r, r);
rho2 = X .^ 2 + Y .^ 2;
c = exp(-rho2 / (2 * sigma_c ^ 2));
s = exp(-rho2 / (2 * sigma_s ^ 2));
k = w_c * c / sum(c(:)) - w_s * s / sum(s(:));
end
