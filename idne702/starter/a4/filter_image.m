function g = filter_image(img, k, border)
% FILTER_IMAGE  The drive g: img convolved with kernel k, with border pixels
% cropped from each edge, where the kernel ran off the image.
g = conv2(img, k, 'same');
g = g(border + 1:end - border, border + 1:end - border);
end
