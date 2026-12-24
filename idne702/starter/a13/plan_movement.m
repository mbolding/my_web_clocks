function plan = plan_movement(dec, P, seed)
% PLAN_MOVEMENT  STAND-IN for the output layer's plan (A10 to A12): a
%   minimum-jerk reach to the chosen target, aimed with a planning error of
%   PLAN_SD cm, starting T0 after the decision. Returns t_start (s from
%   stimulus onset), t (s from movement start), aim_cm, p_aim_cm, q_aim,
%   dq_aim, p_ref_cm and q_ref (cm, cm/s, cm/s^2).
rng(seed);
t = (0:round(P.T_MOVE / P.DT)) * P.DT;
aim = dec.target_cm + P.PLAN_SD * P.NOISE.plan * randn();
[p_aim, q_aim, dq_aim] = min_jerk(aim, P.T_MOVE, t);
[p_ref, q_ref] = min_jerk(dec.target_cm, P.T_MOVE, t);
plan.t_start = dec.t_dec + P.T0;
plan.t = t;
plan.aim_cm = aim;
plan.p_aim_cm = p_aim;
plan.q_aim = q_aim;
plan.dq_aim = dq_aim;
plan.p_ref_cm = p_ref;
plan.q_ref = q_ref;
end
