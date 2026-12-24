function h = plot_error_curve(n_list, rms_deg, style)
% PLOT_ERROR_CURVE  One RMS error curve (degrees) against the number of
%   neurons, on log-log axes, added to the current axes, with the error of
%   guessing at random (360 / sqrt(12), about 104 degrees) as a dotted
%   line, drawn once per axes. NaN points are left out, so a curve you have
%   not computed yet draws nothing. Call it once per curve. It returns the
%   curve's handle (empty if nothing was drawn), so you can label the
%   curves with legend([h1 h2 ...], {'name 1', 'name 2', ...}).
if nargin < 3 || isempty(style), style = 'o-'; end
n_list = n_list(:)';
rms_deg = rms_deg(:)';
ok = isfinite(rms_deg) & (rms_deg > 0);
hold on
h = [];
if any(ok)
    h = plot(n_list(ok), rms_deg(ok), style, 'MarkerSize', 4, 'LineWidth', 1.2);
end
if isempty(findobj(gca, 'Tag', 'chance'))
    chance = 360 / sqrt(12);
    plot([0.8 1300], [chance chance], ':', 'Color', [0.5 0.5 0.5], 'Tag', 'chance');
end
set(gca, 'XScale', 'log', 'YScale', 'log');
xlim([0.8 1300]);
ylim([0.3 200]);
xlabel('number of neurons, N');
ylabel('RMS error (degrees)');
end
