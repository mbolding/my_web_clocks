function itd = itd_of_azimuth(az_deg, a, c)
% ITD_OF_AZIMUTH  Woodworth's ITD in s, (a / c) (theta + sin theta), for
% azimuth az_deg (degrees, + is left, |az| <= 90), head radius a (m) and speed
% of sound c (m/s). Positive ITD: the right ear hears the sound later.
th = az_deg * pi / 180;
itd = a / c * (th + sin(th));
end
