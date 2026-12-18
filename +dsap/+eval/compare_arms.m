function [T, res] = compare_arms(x, sc, cfg, truth, arms)
%DSAP.EVAL.COMPARE_ARMS Matched-condition comparison of gain arms.
%
%   [T, RES] = DSAP.EVAL.COMPARE_ARMS(X, SC, CFG, TRUTH, ARMS) runs every
%   arm over one shared chain instance and returns one measured row per
%   arm. This is the project's capability layer: a new estimator is
%   added by writing its gain function and one ARMS entry - the
%   comparison, the synthesis and the metrics stay identical by
%   construction (same front-end, same frame grid, same noise estimate,
%   same reference), which is the fairness argument the proposal makes.
%
%   Inputs:
%     x      - noisy test signal
%     sc     - clean speech reference (segmental SNR target)
%     cfg    - front-end configuration (DSAP.CONFIG.CONFIG_FRONTEND)
%     truth  - per-frame VAD labels (1 = speech), from the test signal
%     arms   - struct array of arms, each with fields:
%                name  - row label
%                gain  - function handle G = gain(ctx), where ctx carries
%                        X (complex spectrogram), P (raw power |Y|^2),
%                        Pn (energy-normalized |Y|^2/U), lam (VAD-gated
%                        noise PSD, normalized), vad (labels), cfg
%
%   Metrics (one column each, measured on the seeded signal):
%     Floor dB      - 20*log10(min G), the worst-case attenuation
%     Noise med dB  - median gain on speech-absent frames
%     Speech med dB - median gain on speech frames (the notch cost:
%                     0 dB = speech untouched; negative = proportional
%                     attenuation, the spectral-subtraction signature)
%     segSNR in dB  - segmental SNR of the unprocessed signal (§11.1.1)
%     segSNR out dB - segmental SNR of the arm's output
%     dSegSNR dB    - improvement over the unprocessed signal
%     Chatter /s    - binary-mask (G >= 0.5) state transitions per second
%                     summed over bins: the gate lesson (Return/Hold
%                     exist to suppress this), a musical-noise symptom
%     Deps          - how many stages the arm needs beyond the chain
%                     (1 = envelope only, no decision; 2 = needs the
%                     VAD-gated estimate, i.e. a decision stage)
%
%   The table is data, not a verdict: no assertion here. A gate that
%   fails should fail in the tests, not in the comparison.
%
%   Cites: Loizou 2nd ed. §11.1.1 (segSNR); Diethorn Ch. 4 (the
%   envelope-only arm); the chatter metric follows the gate-parameter
%   lesson of the Ableton/Dafx note (hysteresis exists to suppress
%   state chatter - measure it instead of trusting the ear).

U  = cfg.U;
X  = dsap.stft.analyze(x, cfg);
Pn = abs(X).^2 / U;
P  = abs(X).^2;
vad = dsap.vad.energy_vad(x, cfg);
lam = dsap.noiseest.vad_gated_recursive(Pn, vad, cfg);

ctx = struct('X', X, 'P', P, 'Pn', Pn, 'lam', lam, 'vad', vad, 'cfg', cfg);

nA  = numel(arms);
nF  = size(X, 2);
dur = nF * cfg.R / cfg.fs;                 % seconds covered by the frames
sp  = truth(:) == 1;

% unprocessed reference row (G = 1)
base = rows0(x, sc, cfg, truth, ones(size(P)));

names  = cell(nA + 1, 1);
floorDb = zeros(nA + 1, 1); noiseDb = zeros(nA + 1, 1); speechDb = zeros(nA + 1, 1);
snrIn  = zeros(nA + 1, 1); snrOut = zeros(nA + 1, 1); dSnr = zeros(nA + 1, 1);
chatt  = zeros(nA + 1, 1); deps   = zeros(nA + 1, 1);

names{1} = 'unprocessed'; floorDb(1) = 0; noiseDb(1) = 0; speechDb(1) = 0;
snrIn(1) = base.snrIn; snrOut(1) = base.snrOut; dSnr(1) = 0; chatt(1) = 0; deps(1) = 0;

for a = 1:nA
    arm = arms(a);
    G   = arm.gain(ctx);
    r   = rows0(x, sc, cfg, truth, G);
    i   = a + 1;
    names{i}     = arm.name;
    floorDb(i)   = 20*log10(max(min(G(:)), realmin));
    noiseDb(i)   = 20*log10(median(G(:, ~sp), 'all'));
    speechDb(i)  = 20*log10(median(G(:,  sp), 'all'));
    snrIn(i)     = r.snrIn;
    snrOut(i)    = r.snrOut;
    dSnr(i)      = r.snrOut - r.snrIn;
    mask         = G >= 0.5;
    chatt(i)     = sum(abs(diff(mask, 1, 2)), 'all') / dur;
    if isfield(arm, 'deps'), deps(i) = arm.deps; else, deps(i) = NaN; end
    if nargout > 1
        res.outputs{a} = r.yh;
        res.gains{a}   = G;
    end
end

T = table(names, floorDb, noiseDb, speechDb, snrIn, snrOut, dSnr, chatt, deps, ...
    'VariableNames', {'arm', 'floorDb', 'noiseMedDb', 'speechMedDb', ...
                      'segSNRinDb', 'segSNRoutDb', 'dSegSNRDb', 'chatterPerS', 'deps'});
if nargout > 1
    res.ctx = ctx;
end
end

% ---------------------------------------------------------------------
function r = rows0(x, sc, cfg, truth, G)
% Single-arm measurement: synthesis + segmental SNR.
X  = dsap.stft.analyze(x, cfg);
Yh = G .* X;
yh = dsap.stft.synthesize(Yh, cfg, numel(x));
r.yh    = yh;
r.snrIn  = dsap.eval.segsnr(x,  sc, cfg);
r.snrOut = dsap.eval.segsnr(yh, sc, cfg);
end
