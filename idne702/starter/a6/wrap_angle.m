function w = wrap_angle(a)
% WRAP_ANGLE  An angle or error wrapped onto -pi to pi: atan2(sin a, cos a).
w = atan2(sin(a), cos(a));
end
