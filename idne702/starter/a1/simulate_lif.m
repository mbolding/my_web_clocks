function [spike_times, V_trace] = simulate_lif(I, dt, tau_m, sigma_int, P)
% SIMULATE_LIF  Run one trial of a leaky integrate-and-fire neuron.
%
%   I          input R*I at every step, mV (a vector, one number per step)
%   dt         time step, ms
%   tau_m      membrane time constant, ms
%   sigma_int  size of the neuron's own noise, mV (0 turns it off)
%   P          a struct with fields E_L, V_TH, V_RESET (mV) and T_REF (ms)
%
%   Returns the spike times (ms) and the voltage at every step (mV). The
%   noise uses randn, which keeps drawing new numbers, so it is different on
%   every trial.

noise_size = sigma_int * sqrt(2 * dt / tau_m);   % explained on the background page
n_ref = round(P.T_REF / dt);     % the refractory period, counted in steps
V = P.E_L;                       % start at rest
wait = 0;                        % steps still to wait after a spike (for step 2)
spike_times = zeros(1, 0);       % an empty list, to add spike times to
V_trace = zeros(1, numel(I));    % the voltage at every step, for the picture

for i = 1:numel(I)
    % Given: one small step of tau_m dV/dt = -(V - E_L) + R*I, plus the noise.
    V = V + (dt / tau_m) * (-(V - P.E_L) + I(i)) + noise_size * randn;

    % TODO step 2, the refractory period. (Do step 1, below, first.)
    %   Here: if wait is more than 0, set V to P.V_RESET and take 1 off wait.
    %   Then, inside the if of step 1, also set wait to n_ref.

    % TODO step 1, the spike. If V is at or above P.V_TH:
    %   - add the time to the list, with spike_times(end + 1) = i * dt;
    %   - set V back to P.V_RESET
    %   and close the if with its own end

    V_trace(i) = V;
end
end
