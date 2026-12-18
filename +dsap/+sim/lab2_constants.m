function lab2_constants()
%DSAP.SIM.LAB2_CONSTANTS Design-time constants for the lab 2 Simulink model.
%
% DSAP.SIM.LAB2_CONSTANTS() runs DSAP.SIM.LAB2_CONSTANTS (lab 1's table,
% unchanged - lab 2 reuses the whole chain) and then adds the lab 2
% design table: the constants of Diethorn's example noise reducer
% (Ch. 4 in Huang & Benesty 2004, SS5), converted from the chapter's
% subband rate to our frame rate.
%
% POLE CONVERSION (measured doctrine): the chapter's subband runs at
% 500 Hz (L=16, N=64, 8 kHz); ours at 125 Hz (R=128, N=512, 16 kHz).
% Both are 4x-oversampled uniform DFT filter banks (SS5.1 - our STFT
% front-end IS the chapter's architecture at a 2x scale), so the poles
% convert PER SAMPLE (statistical parity: a_chapter = exp(-1/(tau*500))
% is used directly; the wall-clock meanings scale by 4 at 125 Hz:
% 1 ms -> 8 ms, 10 ms -> 80 ms, 4 s -> 16 s). The wall-clock conversion
% was measured and rejected: at 125 Hz it under-smooths Ybar and the
% noise floor lands 15 dB above the chapter's SS5.3 example.
%
%   a_att    Ybar attack pole   (chapter ~1 ms  -> 0.1353 per sample)
%   a_dec_s  Ybar decay pole    (chapter ~10 ms -> 0.8187 per sample)
%   a_up     Vbar attack pole   (chapter ~4 s   -> 0.9995 per sample)
%   a_dn     Vbar decay pole    (chapter ~1 ms  -> 0.1353 per sample)
%   theta    detection threshold: SS5.3's example has a minimum gain of
%            -18 dB => 1/theta = 10^(-18/20) => theta = 7.943 (SS5.2.2:
%            the gain floor is the chapter's musical-noise remedy)
%   pexp     gain expansion factor = 1 (linear decay, SS5.2.2)
%   guard    startup pad frames (lab 1 SS3.2): the chapter's filter bank
%            starts with real signal; our Buffer emits the pad frames -
%            holding Vbar at V0 for those frames restores parity
%   V0mag    per-bin noise-envelope IC in RAW magnitude units
%            (sqrt(U.*lam0)): the envelopes track |Y|, not the
%            normalized periodogram
% plus the package references for the SS3 cross-checks (G_ref, gam_ref,
% Yh_ref, Xraw). The struct P2 carries everything to
% DSAP.ENHANCE.DIETHORN; the model's diethorn_gain block bakes the same
% numbers (MATLAB Function sizes/constants must be compile-time fixed).
%
% Cites: Diethorn Ch. 4 (Huang & Benesty 2004) SS4.1-4.3, SS5.1-5.3.

dsap.sim.lab1_constants();                 % lab 1 table + references (base ws)

% --- lab 2 design table (per-sample poles from the chapter's 500 Hz) ---
cfg2  = evalin('base', 'cfg');
x2    = evalin('base', 'x');
fch   = 500;                                % chapter subband rate (SS5.1)
a_att   = exp(-1/(0.001*fch));             % Ybar attack  (~1 ms):  0.1353
a_dec_s = exp(-1/(0.010*fch));             % Ybar decay   (~10 ms): 0.8187
a_up    = exp(-1/(4    *fch));             % Vbar attack  (~4 s):   0.9995
a_dn    = exp(-1/(0.001*fch));             % Vbar decay   (~1 ms):  0.1353
theta   = 10^(18/20);                       % SS5.3 example: min gain -18 dB
pexp    = 1;                                % SS5.2.2: linear decay
guard   = cfg2.L / cfg2.R;                 % 4 pad frames (lab 1 SS3.2)

U2    = evalin('base', 'U');
lam02 = evalin('base', 'lam0');
V0mag = sqrt(U2 .* lam02);                 % magnitude IC, raw |Y| units

p2 = struct('a_att', a_att, 'a_dec_s', a_dec_s, 'a_up', a_up, 'a_dn', a_dn, ...
            'theta', theta, 'pexp', pexp, 'guard', guard, ...
            'V0', V0mag, 'mode', 'sub');

% --- package references (raw power domain: |Y|^2, not normalized) ---
Xraw  = dsap.stft.analyze(x2, cfg2);       % complex spectrogram (bins x frames)
Praw  = abs(Xraw).^2;
[G_ref, gam_ref, env_ref] = dsap.enhance.diethorn(Praw, p2);
Yh_ref = G_ref .* Xraw;                     % the gain multiplies the spectrum

% --- base-workspace export ---
S = struct('p2', p2, 'fch', fch, 'a_att', a_att, 'a_dec_s', a_dec_s, ...
           'a_up', a_up, 'a_dn', a_dn, 'theta', theta, 'pexp', pexp, ...
           'guard', guard, 'V0mag', V0mag, ...
           'Xraw', Xraw, 'Praw', Praw, 'G_ref', G_ref, ...
           'gam_ref', gam_ref, 'env_ref', env_ref, 'Yh_ref', Yh_ref);
fn = fieldnames(S);
for k = 1:numel(fn)
    assignin('base', fn{k}, S.(fn{k}));
end

fprintf(['DSAP lab2 design constants -> base workspace (layer on lab 1)\n' ...
    '  pole conversion: per-sample parity with the chapter (f_chapter=%d Hz, ours %d Hz)\n' ...
    '  Ybar: a_att=%.4f (1 ms) | a_dec_s=%.4f (10 ms)\n' ...
    '  Vbar: a_up=%.5f (4 s) | a_dn=%.4f (1 ms)\n' ...
    '  theta=%.3f (SS5.3: -18 dB floor => 1/theta) | pexp=%d | guard=%d frames\n' ...
    '  V0mag: sqrt(U.*lam0), raw |Y| units | mode=''%s'' (owner-verify #1)\n'], ...
    fch, cfg2.fs/cfg2.R, a_att, a_dec_s, a_up, a_dn, theta, pexp, guard, p2.mode);
end
