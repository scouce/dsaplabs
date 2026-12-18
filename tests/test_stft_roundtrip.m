function info = test_stft_roundtrip()
%DSAP.TESTS.TEST_STFT_ROUNDTRIP Identity chain: exact reconstruction.
%
% Criterion: analyze -> synthesize (no gain) reconstructs the input with
% max abs error < 1e-10 (overlap-add, Eq. 2.83-2.87; normalization by
% the actual pointwise window-sum, Eq. 2.87).

cfg = dsap.config.config_frontend();
rng(42);
x = randn(2*cfg.fs, 1) * 0.1;
X = dsap.stft.analyze(x, cfg);
y = dsap.stft.synthesize(X, cfg, numel(x));
err = max(abs(x - y));
assert(err < 1e-10, 'Identity-chain error %g >= 1e-10.', err);
info = sprintf('max abs err %.2e (< 1e-10)', err);
end
