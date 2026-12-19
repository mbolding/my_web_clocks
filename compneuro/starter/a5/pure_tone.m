function s = pure_tone(f, fs, dur, amp)
% PURE_TONE  A tone of f Hz, dur seconds long, amplitude amp, with 5 ms
% raised-cosine ramps. A row vector.
tt = (0:round(dur * fs) - 1) / fs;
s = amp * sin(2 * pi * f * tt);
r = round(0.005 * fs);
ramp = 0.5 - 0.5 * cos(pi * (0:r - 1) / r);
s(1:r) = s(1:r) .* ramp;
s(end - r + 1:end) = s(end - r + 1:end) .* fliplr(ramp);
end
