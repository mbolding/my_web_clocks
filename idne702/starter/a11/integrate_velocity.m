function Pos = integrate_velocity(V, dt)
% INTEGRATE_VELOCITY  Position from velocity, starting at the center:
%   p_k = p_(k-1) + v_k dt. V is (reaches, NB, 2), bins along dimension 2.
Pos = cumsum(V, 2) * dt;
end
