function lab1_constants()
%DSAP.SIM.LAB1_CONSTANTS Design-time constants for the lab 1 Simulink model.
%
% DSAP.SIM.LAB1_CONSTANTS() writes to the base workspace every constant the
% Simulink model models/lab1_sys.slx reads from its block dialogs, plus the
% reference results of the dsap MATLAB package used as cross-checks. The
% course convention applies (cf. the constants files of the hardware labs):
% design decisions live in ONE MATLAB script; block dialogs reference the
% variables, never literal numbers.
%
% Design-time (offline, this script) vs. run-time (the model):
%   cfg, win, U, C      front-end (16 kHz, 512-pt Hann periodic, 75%; Eq. 2.87)
%   T                   VAD threshold: two-pass calibration from
%                       speech-absent frame statistics (§9.1,
%                       DSAP.VAD.ENERGY_THRESHOLD) - needs the whole signal,
%                       so the model consumes it as a constant
%   lam0                noise-PSD initial condition: mean normalized
%                       periodogram of the first cfg.noiseInit frames
%                       (Eq. 9.26; noise-only lead-in of the test signal)
%   alpha, H            recursion smoothing (Eq. 9.26) and hangover (§9.1)
%   vadRef, lamRef, yRef, E_ref, truth   package references for the §3
%                       cross-checks (the model and the package are two
%                       implementations of the same equations)
% The model itself only runs the per-frame chain: buffering, windowing,
% FFT, energy feature, decision, gated recursion, overlap-add.
%
% Cites: Loizou, Speech Enhancement: Theory and Practice, 2nd ed., §2.5.3,
% Eq. 2.87 (COLA constant), §9.1 (VAD threshold + hangover), Eq. 9.26.

% --- front-end and test signal ---
[x, cfg, truth] = dsap.demo.make_test_signal();   % 3 s seeded signal, 20 dB
[X, ~] = dsap.stft.analyze(x, cfg);
P = abs(X).^2 / cfg.U;              % normalized periodogram (P = |Y|^2/U)
E = sum(P, 1)';                     % per-frame energy feature

% --- design-time calibrations ---
[T, ~] = dsap.vad.energy_threshold(E, cfg.vadZ);  % §9.1 two-pass threshold
vadRef = dsap.vad.energy_vad(x, cfg);             % offline VAD (reference)
lamRef = dsap.noiseest.vad_gated_recursive(P, vadRef, cfg);  % Eq. 9.26
yRef   = dsap.stft.synthesize(X, cfg, numel(x)); % Eq. 2.83-2.87 (reference)

% --- constants consumed by the block dialogs ---
fs    = cfg.fs;
L     = cfg.L;
R     = cfg.R;
nfft  = cfg.nfft;
win   = cfg.win;                     % window as DATA (single source: cfg)
U     = cfg.U;                       % window energy (periodogram normalization)
C     = cfg.colC;                   % COLA constant (Eq. 2.87): 2 at 75%
ovPct = 100 * (L - R) / L;           % Buffer overlap in % (R2026b dialog): 75
alpha = cfg.noiseAlpha;              % Eq. 9.26 smoothing
H     = cfg.vadHyst;                 % §9.1 hangover frames
lam0  = mean(P(:, 1:min(cfg.noiseInit, size(P,2))), 2);   % Eq. 9.26 init
Tstop = numel(x)/fs;                  % exact 3 s: 372 complete model frames

% --- base-workspace export (the model dialogs read these names) ---
x_ts = timeseries(x, (0:numel(x)-1)' / fs);    % model input: timeseries for
                                               % the From Workspace block (a
                                               % plain vector is rejected)
S = struct('cfg',cfg, 'x',x, 'x_ts',x_ts, 'truth',truth, 'P',P, 'E_ref',E, ...
           'fs',fs, 'L',L, 'R',R, 'nfft',nfft, 'win',win, 'U',U, 'C',C, ...
           'ovPct',ovPct, 'alpha',alpha, 'H',H, 'lam0',lam0, 'T',T, 'Tstop',Tstop, ...
           'vadRef',vadRef, 'lamRef',lamRef, 'yRef',yRef);
fn = fieldnames(S);
for k = 1:numel(fn)
    assignin('base', fn{k}, S.(fn{k}));
end

fprintf(['DSAP lab1 design constants -> base workspace\n' ...
    '  front-end : fs=%d Hz | L=%d Hann periodic | R=%d (%d%% ov) | nfft=%d\n' ...
    '  U=%.2f  C=%.4f  |  alpha=%.2f  H=%d\n' ...
    '  VAD threshold T=%.4g (labels %.1f%% of frames as speech)\n' ...
    '  lam0 broadband = %.2f dB vs sigma^2=0.01 (noise-only lead-in)\n' ...
    '  Tstop=%.2f s\n'], ...
    fs, L, R, cfg.overlapPct, nfft, U, C, alpha, H, ...
    T, 100*mean(vadRef), 10*log10(mean(lam0)/0.01), Tstop);
end
