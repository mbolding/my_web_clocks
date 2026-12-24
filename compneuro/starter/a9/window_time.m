function tt = window_time(P)
% WINDOW_TIME  Time of each column of a window, s from the cue.
tt = ((1:P.WIN) - 1 - P.PRE) * P.DT;
end
