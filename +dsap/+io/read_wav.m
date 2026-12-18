function [x, fs] = read_wav(path)
%DSAP.IO.READ_WAV Read a wav file, validating the project rate (proposal §3.1).
%
% [X, FS] = DSAP.IO.READ_WAV(PATH) reads a wav file and errors out if its
% sampling rate is not the project rate (16 kHz). Silent resampling is out
% of scope. Multi-channel files use the first channel with a warning.

[x, fs] = audioread(path);
if fs ~= 16000
    error('dsap:io:badSampleRate', ...
        'Sampling rate %d Hz is not the project rate (16 kHz). Resampling is out of scope.', fs);
end
if size(x, 2) > 1
    warning('dsap:io:multiChannel', 'Multi-channel file: using the first channel.');
    x = x(:,1);
end
end
