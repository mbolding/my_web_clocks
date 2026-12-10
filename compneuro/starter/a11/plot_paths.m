function plot_paths(X, est, shown, ttl, P)
% PLOT_PATHS  True (thick gray) and decoded (thin blue) hand paths of the
%   reaches in shown, with the targets as circles, in the current axes.
cla; hold on
for tr = shown
    plot(X(tr, :, 1), X(tr, :, 2), 'Color', [0.6 0.6 0.6], 'LineWidth', 3);
end
for tr = shown
    plot(est(tr, :, 1), est(tr, :, 2), 'Color', [0.12 0.47 0.71], 'LineWidth', 1.2);
end
ang = 2 * pi * (0:P.N_TARGETS - 1) / P.N_TARGETS;
plot(P.DIST * cos(ang), P.DIST * sin(ang), 'ko', 'MarkerSize', 10);
hold off
axis equal
xlim([-14 14]); ylim([-14 14]);
xlabel('x (cm)'); ylabel('y (cm)');
title(ttl);
end
