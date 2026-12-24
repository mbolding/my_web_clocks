function kf = fit_kalman(X_train, Yk_train)
% FIT_KALMAN  Fit the Kalman filter on training reaches.
%   X_train  (reaches, NB, 4): hand states [p_x p_y v_x v_y]
%   Yk_train (reaches, NB, neurons): the counts paired with each state
%            (counts_at_lag)
%   Returns whatever kalman_decode needs, for example a struct with A, W,
%   H, Q and the means. Until you write it, it returns [].

% TODO: fit the movement model x_k = A x_(k-1) + w_k, w_k ~ N(0, W), and the
%   encoding model y_k = H x_k + q_k, q_k ~ N(0, Q), by least squares as in
%   "Fitting it" on the A11 page. Subtract the training means first, pair
%   bins within each reach only, and consider a diagonal Q, diag(diag(Q)). The page puts
%   bins in columns; these arrays are (reaches, bins, variables), and
%   reshape(X_train, [], 4) lists bin 1 of every reach first, so pick the
%   bins to pair first, then flatten and transpose. Print the sizes: from the
%   100 training reaches X should be 4 by 2200 and Y neurons by 2200.
kf = [];
end
