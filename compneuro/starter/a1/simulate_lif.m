function spike_times = simulate_lif(I, dt, tau_m, sigma_int, P)
% SIMULATE_LIF  Run one trial of a leaky integrate-and-fire neuron.
%
%   I          input R*I at every step, mV (a vector of length n_steps)
%   dt         time step, ms
%   tau_m      membrane time constant, ms
%   sigma_int  size of the intrinsic noise, mV
%   P          a struct with fields E_L, V_TH, V_RESET (mV) and T_REF (ms)
%
%   Returns a row vector of spike times in ms. The intrinsic noise uses
%   randn (one standard normal number per call to randn), which keeps
%   drawing new numbers, so it is different on every trial.

% TODO: write your leaky integrate-and-fire neuron here.
%   Start at V = P.E_L. At each step, take one Euler step of
%   tau_m dV/dt = -(V - E_L) + I, plus the intrinsic noise
%   sigma_int * sqrt(2 dt / tau_m) * randn.
%   If V reaches P.V_TH, record the time, set V to P.V_RESET and hold it
%   there for P.T_REF ms. The equations are on the background page.
%   Test it first with sigma_int = 0 and the rate check in a1_starter.m.
spike_times = zeros(1, 0);   % placeholder: no spikes yet
end
