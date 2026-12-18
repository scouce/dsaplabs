function [vad, E] = energy_vad(x, cfg)
%DSAP.VAD.ENERGY_VAD Energy-based voice activity detection (Loizou 2nd ed., §9.1).
%
% [VAD, E] = DSAP.VAD.ENERGY_VAD(X, CFG) returns the binary per-frame VAD
% decision (§9.1) and the per-frame energy feature E. The threshold is
% determined from speech-absent statistics by a two-pass robust rule
% (DSAP.VAD.ENERGY_THRESHOLD, z = cfg.vadZ): candidate noise frames -> mu,
% sigma -> T = mu + z*sigma -> relabel, iterated three times; the initial
% candidates are the lowest 25% of frame energies (conservative bootstrap,
% robust to speech-dominated recordings), so no assumption of a silent
% lead-in is made. A 3-point median filter removes isolated blips,
% and the decision state
% rises immediately on speech but falls only after cfg.vadHyst
% consecutive speech-absent frames (hangover): a missed speech frame
% would let the noise estimator update during speech, while a false
% trigger during noise only delays the update (§9.1).

[X, ~] = dsap.stft.analyze(x, cfg);
P = abs(X).^2 / cfg.U;          % normalized periodogram (U = window energy)
E = sum(P, 1)';                 % per-frame energy feature
nF = numel(E);

% --- two-pass robust threshold from speech-absent statistics ---
[~, labels] = dsap.vad.energy_threshold(E, cfg.vadZ);

% --- 3-point median filter: remove isolated one-frame blips ---
lb = double(labels);
lbm = zeros(nF, 1);
for f = 1:nF
    a = lb(max(f-1, 1)); b = lb(f); c = lb(min(f+1, nF));
    lbm(f) = double(a + b + c >= 2);
end

% --- state machine: onset immediate, release after H consecutive zeros ---
H = cfg.vadHyst;
vad = zeros(nF, 1);
state = 0; run = 0;
for f = 1:nF
    if lbm(f) == 1
        state = 1; run = 0;
    else
        run = run + 1;
        if state == 1 && run >= H
            state = 0; run = 0;
        end
    end
    vad(f) = state;
end
end
