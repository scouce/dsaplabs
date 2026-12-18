function info = test_diethorn()
%DSAP.TESTS.TEST_DIETHORN Unit tests for the lab 2 reducer (Diethorn Ch. 4).
%
% Verifies, on the seeded lab signal and on synthetic steps, the
% structural properties of the chapter's example algorithm as
% implemented by DSAP.ENHANCE.DIETHORN (Ch. 4 in Huang & Benesty 2004):
%   1. G <= 1 everywhere (Eq. 4.35's min operator: nothing is amplified)
%   2. G >= 1/theta everywhere (SS5.2.2's floor bound, enforced by the
%      gamma >= 1 clamp - the chapter's musical-noise remedy)
%   3. Level invariance: a +/-10 dB input shift (V0 scaled with it, no
%      other recalibration) leaves G bit-identical - the property lab 1's
%      calibrated threshold never had (Lab 1 Question 2)
%   4. Noise-only steady state: the median gain sits within 3 dB of the
%      1/theta floor (SS5.3's -18 dB example)
%   5. Speech protection: G = 1 exactly on the strong-speech core
%      (clean-speech bins 10*theta over the noise power - per-band
%      detection, SS5.2)
%   6. Envelope dynamics: Ybar follows a step within one frame (attack
%      ~1 ms doctrine); Vbar moves at most (1-a_up^k) of a sustained
%      step (the ~4 s attack that replaces the speech/no-speech logic,
%      SS5.2.1)
% Cites: Diethorn Ch. 4, SS4.3 (Eq. 4.29, 4.32-4.33), SS5.2, SS5.3.

[x, cfg, truth, sc] = dsap.demo.make_test_signal();
X  = dsap.stft.analyze(x, cfg);
P  = abs(X).^2;                                  % raw power (bins x frames)
Sc = dsap.stft.analyze(sc, cfg);
U = cfg.U; sig2 = 0.1^2;
fch = 500;                                       % chapter subband rate (SS5.1)
p = struct('a_att', exp(-1/(0.001*fch)), 'a_dec_s', exp(-1/(0.010*fch)), ...
           'a_up',  exp(-1/(4*fch)),     'a_dn',    exp(-1/(0.001*fch)), ...
           'theta', 10^(18/20), 'pexp', 1, 'guard', cfg.L/cfg.R, ...
           'V0', sqrt(U*sig2)*ones(cfg.nfft, 1), 'mode', 'sub');  % flat: white noise

[G, ~, env] = dsap.enhance.diethorn(P, p);
theta = p.theta; floorDb = 20*log10(1/theta);

% 1. nothing amplified
assert(max(G(:)) <= 1 + 1e-12, 'Eq. 4.35: max G > 1 (min operator violated).');

% 2. the 1/theta floor bound (gamma >= 1 clamp)
assert(min(G(:)) >= 1/theta - 1e-9, ...
    'SS5.2.2 floor bound violated: min G = %.4g < 1/theta.', min(G(:)));

% 3. level invariance (+/-10 dB, V0 scaled, nothing else touched)
g = 10^(-10/20);
X2 = dsap.stft.analyze(g*x, cfg);
p2 = p; p2.V0 = g * p.V0;
G2 = dsap.enhance.diethorn(abs(X2).^2, p2);
dG = max(abs(G - G2), [], 'all');
assert(dG < 1e-9, 'Level invariance violated: max |G - G(-10 dB)| = %.2g.', dG);

% 4. noise-only steady state: median gain within 3 dB of the 1/theta floor
rng(42);
nn = 0.1 * randn(3*cfg.fs, 1);
Pn = abs(dsap.stft.analyze(nn, cfg)).^2;
Gn = dsap.enhance.diethorn(Pn, p);
medDb = 20*log10(median(Gn(:, 10:end), 'all'));
assert(abs(medDb - floorDb) <= 3, ...
    'Noise steady state %.2f dB is more than 3 dB from the 1/theta floor (%.2f dB).', ...
    medDb, floorDb);

% 5. speech protection on the strong-speech core (per-band detection)
mask = abs(Sc).^2 >= 10*theta*(sig2*U);          % clean speech >= +19 dB/bin
fr = find(truth == 1);
mpos = mask(:, fr);
Gsp = G(:, fr);
core = sum(mpos, 'all');
assert(core > 100, 'Strong-speech core unexpectedly small (%d positions).', core);
dSp = max(abs(Gsp(mpos) - 1));
assert(dSp < 1e-12, ...
    'Speech core attenuated: max |G-1| = %.2g over %d positions.', dSp, core);

% 6. envelope dynamics on a synthetic step (one bin, 31 frames)
A = 10;                                          % step to 20 dB over the floor
p1 = p; p1.V0 = sqrt(sig2*U);                    % scalar IC: one-bin probe
Pst = (sig2*U) * ones(1, 10);  Pst(11:31) = A^2;  % power step at frame 11
[Gs, ~, es] = dsap.enhance.diethorn(Pst, p1);
assert(es.Ybar(11) >= 0.86*A, ...
    'Ybar attack too slow: %.3f of the step in one frame (a_att doctrine).', ...
    es.Ybar(11)/A);
k = 20;                                          % sustained step frames (11..30)
riseMax = (1 - p.a_up^k);                         % Vbar attack bound
bound = p1.V0 + riseMax*(A - p1.V0);
assert(es.Vbar(30) <= bound + 1e-6, ...
    'Vbar attack faster than the ~4 s doctrine: Vbar = %.6g after %d frames (bound %.6g).', ...
    es.Vbar(30), k, bound);
assert(es.Ybar(31) >= 0.99*A, 'Ybar does not hold the sustained step.');

info = sprintf(['floor %.2f dB (bound 1/theta = %.2f); noise median %.2f dB; ' ...
    'speech core %d pos, max|G-1| = %.1e; invariance max dG = %.1e'], ...
    20*log10(min(G(:))), floorDb, medDb, core, dSp, dG);
end
