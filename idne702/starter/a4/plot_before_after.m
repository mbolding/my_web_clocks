function plot_before_after(img, g, r_on, r_off, label)
% PLOT_BEFORE_AFTER  The input (cropped to match g), the drive g, and the ON
% and OFF responses. Each panel is scaled to its own range.
b = (size(img, 1) - size(g, 1)) / 2;
shown = img(b + 1:end - b, b + 1:end - b);
panels = {shown, g, r_on, r_off};
titles = {'Input contrast s', 'Drive g (filtered)', 'ON: [g - theta]+', 'OFF: [-g - theta]+'};
figure('Position', [100 100 1100 340]);
for j = 1:4
    subplot(1, 4, j);
    x = panels{j};
    lim = [min(x(:)), max(x(:))];
    if lim(2) <= lim(1)
        lim = lim(1) + [-1 1];         % a blank panel until the model is applied
    end
    imagesc(x, lim); axis image off; colormap(gca, gray);
    title(titles{j});
end
if exist('sgtitle', 'file')
    sgtitle(label, 'Interpreter', 'none');
else
    ax = axes('Position', [0 0.88 1 0.1], 'Visible', 'off');   % no sgtitle (Octave 8)
    text(0.5, 0.5, label, 'Parent', ax, 'HorizontalAlignment', 'center', 'Interpreter', 'none');
end
end
