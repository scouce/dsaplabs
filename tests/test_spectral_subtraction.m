function info = test_spectral_subtraction()
%DSAP.TESTS.TEST_SPECTRAL_SUBTRACTION Unit tests for the P3 comparison arm.
%
% Verifies the structural properties of the Ch. 5.1 rule as implemented
% by DSAP.ENHANCE.SPECTRAL_SUBTRACTION, on the seeded project signal and
% on exact synthetic probes:
%   1. Bounds: beta <= G <= 1 everywhere (floor enforced, nothing
%      amplified)
%   2. Noiseless input: lam = 0 leaves G = 1 exactly (nothing to
%      subtract, nothing distorted)
%   3. Monotonicity: at fixed noise, the gain never decreases as the
%      observed magnitude grows (the rule is a ratio)
%   4. Noise-only steady state: where the estimate equals the observed
%      power, G = beta exactly (the spectral floor is the rule's
%      musical-noise brake, Ch. 5.2)
%   5. Speech protection: at +20 dB over the noise, G = 0.9 exactly -
%      the rule's own compromise: unlike Diethorn's exact-1 on strong
%      speech, spectral subtraction always leaves a proportional notch
%   6. Level invariance: scaling signal and estimate by the same factor
%      leaves G unchanged (ratio rule, same property the Diethorn arm
%      had to earn with its V0 rescaling)
% Cites: Loizou Ch. 5.1, 5.2; noise-estimate input Ch. 9.4.

[x, cfg, truth, sc] = dsap.demo.make_test_signal();
X    = dsap.stft.analyze(x, cfg);
P    = abs(X).^2 / cfg.U;                        % energy-normalized periodogram
vad  = dsap.vad.energy_vad(x, cfg);
lam  = dsap.noiseest.vad_gated_recursive(P, vad, cfg);
pS   = struct('alpha', 1, 'beta', 0.02);

G = dsap.enhance.spectral_subtraction(P, lam, pS);

% 1. bounds
assert(min(G(:)) >= pS.beta - 1e-12, ...
    'Ch. 5.2 floor violated: min G = %.4g < beta.', min(G(:)));
assert(max(G(:)) <= 1 + 1e-12, ...
    'Nothing is amplified: max G = %.4g > 1.', max(G(:)));

% 2. noiseless input: nothing to subtract
G0 = dsap.enhance.spectral_subtraction(P, zeros(size(P)), pS);
dG0 = max(abs(G0(:) - 1));
assert(dG0 < 1e-12, ...
    'Noiseless input attenuated: max |G-1| = %.2g with lam = 0.', dG0);

% 3. monotonicity at fixed noise
Yn  = linspace(0, 2, 200).';
Pg  = Yn.^2;
lamg = 0.01 * ones(size(Pg));
Gg  = dsap.enhance.spectral_subtraction(Pg, lamg, pS);
assert(all(diff(Gg) >= -1e-12), ...
    'Gain is not monotone in |Y| at fixed noise.');

% 4. noise-only steady state: estimate == observation -> exactly beta
Pn = 0.05 * rand(50, 20) + 1e-6;
Gn = dsap.enhance.spectral_subtraction(Pn, Pn, pS);
dGn = max(abs(Gn(:) - pS.beta));
assert(dGn < 1e-12, ...
    'Floor not exact when estimate equals power: max |G-beta| = %.2g.', dGn);

% 5. speech protection at +20 dB: G = 1 - 1/10 = 0.9 exactly
lam2 = 0.03 * ones(10, 10);
Pg2  = 100 * lam2;                               % +20 dB over the noise
G2   = dsap.enhance.spectral_subtraction(Pg2, lam2, pS);
dG2  = max(abs(G2(:) - 0.9));
assert(dG2 < 1e-12, ...
    '+20 dB case: expected G = 0.9, max error %.2g.', dG2);

% 6. level invariance: -10 dB shift of signal and estimate together
gs   = 10^(-10/20);
X2   = dsap.stft.analyze(gs*x, cfg);
P2   = abs(X2).^2 / cfg.U;
lamS = gs^2 * lam;                               % power-domain scaling
G2b  = dsap.enhance.spectral_subtraction(P2, lamS, pS);
dGv  = max(abs(G - G2b), [], 'all');
assert(dGv < 1e-12, ...
    'Level invariance violated: max |G - G(-10 dB)| = %.2g.', dGv);

% empirical summary on the seeded signal's noise-only frames
Gnoise = G(:, truth == 0);
medDb  = 20*log10(median(Gnoise(:)));
floorDb = 20*log10(pS.beta);

info = sprintf(['bounds [%.4f, %.4f]; floor beta = %.2f (%.1f dB); ' ...
    'noise-only median %.2f dB; +20 dB -> G = %.3f; invariance dG = %.1e'], ...
    min(G(:)), max(G(:)), pS.beta, floorDb, medDb, 1 - 1/10, dGv);
end
