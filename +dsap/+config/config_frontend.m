function cfg = config_frontend()
%DSAP.CONFIG.CONFIG_FRONTEND Front-end parameters: the single source of truth.
%
% CFG = DSAP.CONFIG.CONFIG_FRONTEND() returns every parameter of the
% project front-end and its derived values. All chain modules read the
% configuration from here; nothing else hard-codes parameters.
%
% Cites: proposal §3.1 (defaults under validation in P1); Loizou, Speech
% Enhancement: Theory and Practice, 2nd ed., §2.5.3 (time sampling of the
% STFT: for the Hann/Hamming window family the hop must satisfy R <= L/4,
% i.e. 75% overlap) and Eq. 2.87 (COLA constant C).

% --- front-end parameters ---
cfg.fs   = 16000;                    % sampling rate (Hz)
cfg.L    = 512;                      % frame length (samples) = 32 ms
cfg.win  = hann(cfg.L, 'periodic');  % analysis window (Signal Processing Toolbox)
cfg.R    = 128;                      % hop (samples): 75% overlap
cfg.nfft = 512;                      % DFT length, >= L (Eq. 2.65)

% --- derived values ---
cfg.frameDurMs = 1000 * cfg.L / cfg.fs;
cfg.overlapPct = 100 * (1 - cfg.R / cfg.L);
cfg.U = sum(cfg.win.^2);             % window energy: periodogram normalization

% COLA constant (Eq. 2.87): pointwise sum of the window shifted by hops of R
F = ceil(cfg.L / cfg.R);
wsum = zeros(cfg.R, 1);
for f = 0:F-1
    idx = (1:cfg.R)' + f*cfg.R;
    ok = idx <= cfg.L;
    wsum(ok) = wsum(ok) + cfg.win(idx(ok));
end
cfg.colC    = mean(wsum);            % expected 2 for Hann periodic at 75%
cfg.colCdev = max(wsum) - min(wsum); % expected ~0 (COLA holds)

% --- module parameters (proposed defaults, owner approves at the gate) ---
cfg.vadZ      = 3;      % VAD threshold: T = mu + z*sigma (Ch. 9.1)
cfg.vadHyst   = 2;      % VAD hangover frames on release (Ch. 9.1)
cfg.noiseAlpha = 0.9;   % smoothing factor alpha (Eq. 9.26)
cfg.noiseInit  = 10;    % init frames for the noise estimate (Eq. 9.26)

fprintf('DSAP front-end: fs=%d Hz | L=%d (%.1f ms) Hann periodic | R=%d (%d%% overlap) | nfft=%d | U=%.2f | COLA C=%.4f (dev %.2e)\n', ...
    cfg.fs, cfg.L, cfg.frameDurMs, cfg.R, cfg.overlapPct, cfg.nfft, cfg.U, cfg.colC, cfg.colCdev);
end
