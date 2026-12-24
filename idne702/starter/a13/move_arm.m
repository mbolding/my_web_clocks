function move = move_arm(plan, P, seed_muscles, seed_feedback)
% MOVE_ARM  STAND-IN for the output layer's body (A12). The hand is a point
%   mass, M_REAL dq/dt = F - B q, driven through a 1 kg model of itself:
%     u = M_HAT dq_aim/dt + B q_aim + KP (p_ref - y) + KD (q_ref - yq),
%   where y and yq are the hand's position and velocity TAU ago plus sensor
%   noise (held SENSE_PIECE s), compared with the reference TAU ago; the
%   muscle gives F = u (1 + K_NOISE xi), xi held PIECE s. Computed in SI
%   units inside, cm outside. Returns t, p_cm, q (cm/s) and endpoint_cm.
dt = P.DT;  m = P.M_REAL;  b = P.B;
n = numel(plan.t) - 1;
per = max(1, round(P.PIECE / dt));
sper = max(1, round(P.SENSE_PIECE / dt));
d = round(P.TAU / dt);
rng(seed_muscles);
xi = P.K_NOISE * P.NOISE.muscles * randn(1, floor(n / per) + 1);
rng(seed_feedback);
ey = P.SIG_Y / 100 * P.NOISE.feedback * randn(1, floor(n / sper) + 1);
eq = P.SIG_Q / 100 * P.NOISE.feedback * randn(1, floor(n / sper) + 1);
u_ff = P.M_HAT * plan.dq_aim / 100 + b * plan.q_aim / 100;
p_ref = plan.p_ref_cm / 100;  q_ref = plan.q_ref / 100;
p = zeros(1, n + 1);
q = zeros(1, n + 1);
c = dt / m;  kp = P.KP;  kd = P.KD;
for i = 1:n
    u = u_ff(i);
    j = i - d;
    if j >= 1   % nothing has come back from the senses for the first TAU
        s = floor((i - 1) / sper) + 1;
        u = u + kp * (p_ref(j) - p(j) - ey(s)) + kd * (q_ref(j) - q(j) - eq(s));
    end
    F = u * (1 + xi(floor((i - 1) / per) + 1));
    q(i + 1) = q(i) + c * (F - b * q(i));
    p(i + 1) = p(i) + dt * q(i + 1);
end
move.t = plan.t;
move.p_cm = 100 * p;
move.q = 100 * q;
move.endpoint_cm = 100 * p(end);
end
