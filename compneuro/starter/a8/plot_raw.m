function plot_raw(T, blurs, sigma_v, sigma_a)
% PLOT_RAW  Responses against the true position, alone; and with both, the
% response measured from the sound against the conflict, with the
% prediction for the given sigma_v and sigma_a. Draws three subplots in the
% current figure.
cols = blur_colors(numel(blurs));
is_v = strcmp(T.condition, 'V');
is_a = strcmp(T.condition, 'A');
is_va = strcmp(T.condition, 'VA');
lim = 1.05 * max(abs([T.response_deg; T.visual_deg(isfinite(T.visual_deg)); T.audio_deg(isfinite(T.audio_deg))]));

subplot(1, 3, 1); hold on;
% Handles go in a cell and are joined after, which works in MATLAB and Octave alike.
h = cell(1, numel(blurs)); labels = cell(1, numel(blurs));
for i = 1:numel(blurs)
    k = is_v & T.blur == blurs(i);
    h{i} = plot(T.visual_deg(k), T.response_deg(k), '.', 'Color', cols(i, :));
    labels{i} = sprintf('blur %g deg', blurs(i));
end
plot([-lim lim], [-lim lim], '-', 'Color', [0.5 0.5 0.5]);
if ~isempty(h)
    legend([h{:}], labels, 'Location', 'northwest');
end
axis equal; xlim([-lim lim]); ylim([-lim lim]);
xlabel('Light position (deg)'); ylabel('Response (deg)'); title('Light alone');

subplot(1, 3, 2); hold on;
plot(T.audio_deg(is_a), T.response_deg(is_a), '.', 'Color', [0.84 0.15 0.16]);
plot([-lim lim], [-lim lim], '-', 'Color', [0.5 0.5 0.5]);
axis equal; xlim([-lim lim]); ylim([-lim lim]);
xlabel('Sound position (deg)'); ylabel('Response (deg)'); title('Sound alone');

subplot(1, 3, 3); hold on;
conflict = T.visual_deg - T.audio_deg;
for i = 1:numel(blurs)
    k = is_va & T.blur == blurs(i);
    jit = 0;
    if numel(blurs) > 1
        jit = 0.12 * (2 * (i - 1) / (numel(blurs) - 1) - 1);
    end
    plot(conflict(k) + jit, T.response_deg(k) - T.audio_deg(k), '.', 'Color', cols(i, :));
end
c = 5;
if any(is_va)
    c = max(abs(conflict(is_va))) + 1;
end
w_v = bayes_weights(sigma_v, sigma_a);
h1 = plot([-c c], [-c c], ':', 'Color', [0.5 0.5 0.5]);
h2 = plot([-c c], [0 0], '--', 'Color', [0.5 0.5 0.5]);
h3 = plot([-c c], [-c c] * w_v, 'k-', 'LineWidth', 1.5);
legend([h1 h2 h3], {'vision wins', 'hearing wins', sprintf('given sigmas, w_V = %.2f', w_v)}, 'Location', 'northwest');
xlabel('Conflict, light minus sound (deg)'); ylabel('Response minus sound position (deg)');
title('Both: response from the sound');
end
