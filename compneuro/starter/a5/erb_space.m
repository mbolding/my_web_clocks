function fcs = erb_space(f_lo, f_hi, n)
% ERB_SPACE  n center frequencies (Hz) evenly spaced on the ERB-number scale,
% 21.4 log10(4.37 f / 1000 + 1), from f_lo to f_hi. A row vector.
e = @(f) 21.4 * log10(4.37 * f / 1000 + 1);
e_inv = @(E) (10 .^ (E / 21.4) - 1) * 1000 / 4.37;
fcs = e_inv(linspace(e(f_lo), e(f_hi), n));
end
