function est = kalman_decode(kf, Yk)
% KALMAN_DECODE  Decode one reach. Yk (NB, neurons): its counts at the
%   filter's lag. Returns est (NB, 4), the estimated state [p_x p_y v_x v_y]
%   in every bin. Until you write it, it returns NaN, so nothing is drawn.
est = NaN(size(Yk, 1), 4);
if isempty(kf)
    return;     % not fit yet: nothing to draw
end
% TODO: subtract the training mean counts from Yk, as fit_kalman did, then
%   run the filter as in "Running it" on the A11 page: start from the
%   training mean state with a small P0, and in each bin predict with the
%   movement model, then correct with the counts through the encoding model.
%   Add the state means back before returning.
end
