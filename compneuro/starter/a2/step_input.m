function I = step_input(t, t_on, amp)
% STEP_INPUT  The assignment's protocol: zero current until t_on (ms), then amp (uA/cm^2).
%   I = step_input(t) uses t_on = 50 ms and amp = 10 uA/cm^2.
P = hh_params();
if nargin < 2, t_on = P.T_HOLD; end
if nargin < 3, amp = P.I_STEP; end
I = amp * (t >= t_on);
end
