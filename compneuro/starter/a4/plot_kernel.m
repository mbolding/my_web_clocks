function plot_kernel(k)
% PLOT_KERNEL  The kernel as an image, and a slice through its center.
figure;
subplot(1, 2, 1);
m = max(abs(k(:)));
imagesc(k, [-m m]); axis image; colormap(gca, gray);
title('Difference-of-Gaussians kernel');
subplot(1, 2, 2);
c = floor(size(k, 1) / 2) + 1;
r = (1:size(k, 1)) - c;
plot(r, k(c, :), 'k.-'); hold on;
plot([r(1) r(end)], [0 0], '-', 'Color', [0.6 0.6 0.6]); hold off;
xlabel('Distance from center (pixels)'); ylabel('Weight');
title('Slice through the center');
end
