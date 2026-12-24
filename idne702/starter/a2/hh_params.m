function P = hh_params()
% HH_PARAMS  The A2 model's parameters (the table on the background page).
%   P = hh_params() returns a struct with the same names as the constants in
%   a2_starter.py. Units: ms, mV, mS/cm^2, uF/cm^2, uA/cm^2, channels per
%   square micrometer.
P.CM = 1.0;                       % membrane capacitance, uF/cm^2
P.G_NA = 120.0; P.E_NA = 50.0;    % mS/cm^2, mV
P.G_K = 36.0;   P.E_K = -77.0;
P.G_L = 0.3;    P.E_L = -54.4;
P.RHO_NA = 60;  P.RHO_K = 18;     % channels per square micrometer
P.V_REST = -65.0;                 % mV
P.DT = 0.01;                      % ms
P.T_HOLD = 50.0; P.T_END = 150.0; % ms: hold at zero current, then the step until T_END
P.I_STEP = 10.0;                  % uA/cm^2, per unit area whatever the patch size
end
