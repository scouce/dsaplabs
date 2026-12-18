function info = test_stft_sine_bin()
%DSAP.TESTS.TEST_STFT_SINE_BIN A 1 kHz sine lands in bin 32 (Eq. 2.65).
%
% Criterion: peak bin k = f0*N/fs = 1000*512/16000 = 32, and peak
% magnitude equals the window coherent gain sum(w)/2 = 128 for a
% unit-amplitude cosine (Eq. 2.54-2.65, windowing).

cfg = dsap.config.config_frontend();
n = (0:cfg.fs-1)';
s = cos(2*pi*1000*n/cfg.fs);
S = dsap.stft.analyze(s, cfg);
[~, k] = max(abs(S(:, 10)));
assert(k-1 == 32, 'Peak bin %d, expected 32.', k-1);

peak = max(abs(S(:, 10)));
expPeak = sum(cfg.win)/2;
assert(abs(peak - expPeak) <= 1e-9*max(1, expPeak), ...
    'Peak magnitude %.6f, expected coherent gain %.6f.', peak, expPeak);

info = sprintf('bin %d, peak %.4f (expected %.4f)', k-1, peak, expPeak);
end
