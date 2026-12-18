function info = test_noiseest_convergence()
%DSAP.TESTS.TEST_NOISEEST_CONVERGENCE Noise PSD convergence + gating (Eq. 9.26).
%
% Criteria: (1) on pure white noise (sigma^2 = 0.01) with VAD == 0, the
% broadband mean of the estimate over the last 21 frames is within
% +-0.5 dB of the true PSD (the normalized periodogram satisfies
% E[P] = sigma^2 per bin; individual bins fluctuate ~+-1 dB with
% alpha = 0.9); (2) during speech frames the estimate stays frozen:
% consecutive speech frames have identical estimates.

cfg = dsap.config.config_frontend();

% --- convergence on stationary noise ---
rng(42);
n = 0.1 * randn(cfg.fs*3, 1);            % sigma^2 = 0.01
Xn = dsap.stft.analyze(n, cfg);
Pn = abs(Xn).^2 / cfg.U;                % normalized periodogram
Pno = Pn(1:cfg.nfft/2+1, :);             % one-sided
vadN = dsap.vad.energy_vad(n, cfg);
assert(all(vadN == 0), 'VAD flagged speech in pure noise (%d frames).', sum(vadN));

lam = dsap.noiseest.vad_gated_recursive(Pno, vadN, cfg);
err = 10*log10(mean(lam(:, end-20:end), 'all') / 0.01);
assert(abs(err) <= 0.5, 'Broadband convergence error %.2f dB (limit 0.5).', err);

% --- frozen during speech (per contiguous run, robust to multi-segment) ---
[y, cfg2, truth] = dsap.demo.make_test_signal();
Xy = dsap.stft.analyze(y, cfg2);
Py = abs(Xy).^2 / cfg2.U;
Pyo = Py(1:cfg2.nfft/2+1, :);
vadY = dsap.vad.energy_vad(y, cfg2);
lamY = dsap.noiseest.vad_gated_recursive(Pyo, vadY, cfg2);

idx = find(truth == 1 & [false; truth(1:end-1)] == 1);   % speech-after-speech frames
assert(~isempty(idx), 'No consecutive speech frames found in the test signal.');
d = max(abs(lamY(:, idx) - lamY(:, idx-1)), [], 'all');
assert(d == 0, 'Noise estimate moved during speech (max delta %g).', d);

info = sprintf('broadband err %.2f dB; frozen-in-speech OK', err);
end
