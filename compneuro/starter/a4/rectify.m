function [r_on, r_off] = rectify(g, theta)
% RECTIFY  ON and OFF responses: [g - theta]+ and [-g - theta]+.
r_on = max(g - theta, 0);
r_off = max(-g - theta, 0);
end
