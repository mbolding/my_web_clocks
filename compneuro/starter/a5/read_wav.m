function [x, fs, info] = read_wav(path)
% READ_WAV  Read a WAV file without toolboxes (and in GNU Octave without
% audioread). Handles PCM 8, 16, 24 and 32 bit and 32 or 64 bit float, any
% sampling rate, mono or stereo. Returns the first channel as a row vector of
% doubles in -1 to 1, the sampling rate in Hz, and info with fields
% fs_file, seconds, peak and clipped (the fraction of samples at full scale).
fid = fopen(path, 'r', 'ieee-le');
if fid < 0
    error('read_wav: cannot open %s', path);
end
riff = fread(fid, 4, 'uint8=>char')';
fread(fid, 1, 'uint32');
wave = fread(fid, 4, 'uint8=>char')';
if ~strcmp(riff, 'RIFF') || ~strcmp(wave, 'WAVE')
    fclose(fid);
    error('read_wav: %s is not a RIFF WAVE file', path);
end
fmt_tag = []; n_chan = []; fs = []; bits = []; x = [];
while true
    id = fread(fid, 4, 'uint8=>char')';
    if numel(id) < 4
        break;
    end
    len = fread(fid, 1, 'uint32');
    if strcmp(id, 'fmt ')
        fmt_tag = fread(fid, 1, 'uint16');
        n_chan = fread(fid, 1, 'uint16');
        fs = fread(fid, 1, 'uint32');
        fread(fid, 1, 'uint32');           % byte rate
        fread(fid, 1, 'uint16');           % block align
        bits = fread(fid, 1, 'uint16');
        if len > 16
            ext = fread(fid, len - 16, 'uint8');
            if fmt_tag == 65534 && numel(ext) >= 10   % WAVE_FORMAT_EXTENSIBLE: the real tag is in the subformat
                fmt_tag = ext(9) + 256 * ext(10);
            end
        end
    elseif strcmp(id, 'data')
        if isempty(fmt_tag)
            fclose(fid);
            error('read_wav: no fmt chunk before the data');
        end
        if fmt_tag == 3 && bits == 32
            x = fread(fid, len / 4, 'float32')';
        elseif fmt_tag == 3 && bits == 64
            x = fread(fid, len / 8, 'float64')';
        elseif fmt_tag == 1 && bits == 8
            x = (fread(fid, len, 'uint8')' - 128) / 128;
        elseif fmt_tag == 1 && bits == 16
            x = fread(fid, len / 2, 'int16')' / 32768;
        elseif fmt_tag == 1 && bits == 24
            b = fread(fid, len, 'uint8')';
            b = reshape(b(1:3 * floor(numel(b) / 3)), 3, []);
            v = b(1, :) + 256 * b(2, :) + 65536 * b(3, :);
            v(v >= 2^23) = v(v >= 2^23) - 2^24;
            x = v / 2^23;
        elseif fmt_tag == 1 && bits == 32
            x = fread(fid, len / 4, 'int32')' / 2^31;
        else
            fclose(fid);
            error('read_wav: format %d with %d bits is not handled', fmt_tag, bits);
        end
        break;
    else
        fseek(fid, len + mod(len, 2), 'cof');   % skip other chunks (they are padded to an even length)
    end
end
fclose(fid);
if isempty(x)
    error('read_wav: no data chunk in %s', path);
end
x = x(1:n_chan:end - mod(numel(x), n_chan));    % the first channel
info.fs_file = fs;
info.seconds = numel(x) / fs;
info.peak = max(abs(x));
info.clipped = mean(abs(x) >= 0.999);
end
