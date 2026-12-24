function plot_spectra(f, S_in, S_out, label, band)
% PLOT_SPECTRA  Input and output power spectra on log-log axes. band, a pair
% of frequencies, is shaded if it is not empty.
y = [S_in(:); S_out(:)];
y = y(isfinite(y) & y > 0);
if isempty(y)
    yl = [1e-4 1e2];
else
    yl = [min(y) / 3, max(y) * 3];
end
figure;
if ~isempty(band)
    patch([band(1) band(2) band(2) band(1)], [yl(1) yl(1) yl(2) yl(2)], [0.85 0.95 0.85], 'EdgeColor', 'none');
    hold on;
end
h1 = loglog(f, S_in, 'o-', 'Color', [0.45 0.45 0.45]); hold on;
h2 = loglog(f, S_out, 's-', 'Color', [0.17 0.63 0.17]);
set(gca, 'XScale', 'log', 'YScale', 'log');
xlim([0.004 0.5]); ylim(yl);
if isempty(y)
    text(0.02, 1e-1, 'power_spectrum not written yet', 'Interpreter', 'none', 'Color', [0.4 0.4 0.4]);
end
hold off;
xlabel('Spatial frequency f (cycles per pixel)'); ylabel('Power');
title(label, 'Interpreter', 'none');
legend([h1 h2], {'input s', 'output g'}, 'Location', 'southwest');
end
