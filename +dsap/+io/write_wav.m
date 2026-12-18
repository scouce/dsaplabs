function write_wav(path, x, fs)
%DSAP.IO.WRITE_WAV Write a 16-bit PCM wav file (proposal §3.1).
%
% DSAP.IO.WRITE_WAV(PATH, X, FS) writes x as 16-bit PCM at the project
% rate (16 kHz); any other rate is an error. Samples outside [-1, 1] are
% flagged with a warning (audiowrite clips them).

if fs ~= 16000
    error('dsap:io:badSampleRate', ...
        'Sampling rate %d Hz is not the project rate (16 kHz).', fs);
end
x = x(:);
if max(abs(x)) > 1
    warning('dsap:io:clip', 'Signal exceeds [-1,1]; it will be clipped on write.');
end
audiowrite(path, x, fs, 'BitsPerSample', 16);
end
