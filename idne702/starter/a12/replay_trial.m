function replay_trial(ax_x, ax_p, rec, P, step)
% REPLAY_TRIAL  Redraw one trial every step seconds of simulated time
%   (default 0.015 s), for the live demo.
if nargin < 5, step = 0.015; end
if isempty(rec), return; end
t_end = rec.t_dec + P.T0 + (numel(rec.p) - 1) * P.DT;
for upto = step:step:(t_end + step)
    plot_trial(ax_x, ax_p, rec, P, upto);
    drawnow;
end
end
