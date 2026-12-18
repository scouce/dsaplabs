function T = compare_p3()
%DSAP.DEMO.COMPARE_P3 P3 demo: matched-condition comparison of the gain arms.
%
%   T = DSAP.DEMO.COMPARE_P3() runs every implemented arm over the same
%   chain instance of the seeded project signal and prints one measured
%   row per arm (DSAP.EVAL.COMPARE_ARMS). Adding a new estimator to the
%   comparison is one entry in the ARMS table below.
%
%   The two arms of the proposal:
%     - Diethorn's automatic threshold (Ch. 4): envelope pair only, no
%       decision stage (deps = 1).
%     - Spectral subtraction (Loizou Ch. 5.1): consumes the VAD-gated
%       noise estimate, i.e. it carries a decision stage (deps = 2).
%
%   Demo, not a gate: prints the table and returns it. The gate notes
%   live in reports/.

[x, cfg, truth, sc] = dsap.demo.make_test_signal();

% Diethorn parameters (chapter poles at its 500 Hz subband rate, theta
% from the SS5.3 example, flat V0 for the white-noise floor of the test
% signal) - the same table the lab 2 model bakes.
sig2 = 0.1^2;                                  % test-signal noise variance
fch  = 500;
p = struct('a_att', exp(-1/(0.001*fch)), 'a_dec_s', exp(-1/(0.010*fch)), ...
           'a_up',  exp(-1/(4*fch)),     'a_dn',    exp(-1/(0.001*fch)), ...
           'theta', 10^(18/20), 'pexp', 1, 'guard', cfg.L/cfg.R, ...
           'V0', sqrt(cfg.U*sig2)*ones(cfg.nfft, 1), 'mode', 'sub');

arms = struct( ...
    'name', {'diethorn (Ch. 4, envelope only)', ...
             'spectral subtraction (Ch. 5.1, alpha=1, beta=0.02)'}, ...
    'gain', {@(ctx) dsap.enhance.diethorn(ctx.P, p), ...
             @(ctx) dsap.enhance.spectral_subtraction(ctx.Pn, ctx.lam, ...
                      struct('alpha', 1, 'beta', 0.02))}, ...
    'deps', {1, 2});

T = dsap.eval.compare_arms(x, sc, cfg, truth, arms);

fprintf('\n=== DSAP P3 comparison (matched conditions, seeded signal) ===\n');
disp(T);
fprintf(['deps: 1 = envelope only (no decision stage); 2 = needs the ' ...
         'VAD-gated estimate (decision stage).\n']);
fprintf(['chatter: binary-mask transitions per second summed over bins ' ...
         '(the gate/hysteresis lesson).\n\n']);
end
