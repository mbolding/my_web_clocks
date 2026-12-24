function u = feedforward_command(q_star, dq_star, m_hat, b_hat)
% FEEDFORWARD_COMMAND  u = m^ dq*/dt + b^ q*: the plan put through the
%   brain's model of the arm. One value per sample of the plan. m_hat and
%   b_hat default to 1 kg and 5 N s/m.
if nargin < 3, m_hat = 1.0; end
if nargin < 4, b_hat = 5.0; end
u = m_hat * dq_star + b_hat * q_star;
end
