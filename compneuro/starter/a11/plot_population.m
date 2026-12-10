function plot_population(sim, trial, P)
% PLOT_POPULATION  Three panels: hand paths of 16 training reaches, the
%   counts of one reach with neurons sorted by preferred direction, and the
%   mean rate while moving against reach direction for 4 neurons.
subplot(1, 3, 1); cla; hold on
for tr = 1:2 * P.N_TARGETS
    plot(sim.X(tr, :, 1), sim.X(tr, :, 2), 'k');
end
hold off
axis equal
xlabel('x (cm)'); ylabel('y (cm)');
title('Hand paths, 16 training reaches');

subplot(1, 3, 2);
[~, order] = sort(sim.theta);
c = squeeze(sim.Y(trial, :, order))';
t0 = ((0:P.NB + P.HIST - 1) - P.HIST) * P.DT;
imagesc(t0 + P.DT / 2, 1:numel(order), c);
set(gca, 'YDir', 'normal');
colormap(flipud(gray));
xlabel('Time from start of reach record (s)');
ylabel('Neuron, sorted by preferred direction');
title(sprintf('Counts in one reach (target at %g deg)', 360 * sim.target(trial) / P.N_TARGETS));

subplot(1, 3, 3); cla; hold on
speed = sqrt(sim.X(:, :, 3) .^ 2 + sim.X(:, :, 4) .^ 2);
moving = speed > 10;                       % bins where the hand moves fast
Yk = counts_at_lag(sim.Y, round(P.LEAD / P.DT), P);
dirs = (0:P.N_TARGETS - 1) * 360 / P.N_TARGETS;
leg = cell(1, 4);
for i = 1:4
    rate = zeros(1, P.N_TARGETS);
    yi = Yk(:, :, i);
    for d = 0:P.N_TARGETS - 1
        sel = moving & repmat(sim.target == d, 1, P.NB);
        rate(d + 1) = mean(yi(sel)) / P.DT;
    end
    plot(dirs, rate, 'o-');
    leg{i} = sprintf('neuron %d, PD %.0f deg', i, sim.theta(i) * 180 / pi);
end
hold off
set(gca, 'XTick', 0:90:315);
xlim([-20 335]);
xlabel('Reach direction (deg)'); ylabel('Mean rate while moving (spikes/s)');
title('Cosine tuning of 4 neurons');
legend(leg, 'Location', 'northwest');
end
