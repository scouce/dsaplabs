function lam = vad_gated_recursive(P, vad, cfg)
%DSAP.NOISEEST.VAD_GATED_RECURSIVE VAD-gated recursive noise PSD estimate.
%
% LAM = DSAP.NOISEEST.VAD_GATED_RECURSIVE(P, VAD, CFG) implements the
% time-recursive averaging form of Eq. 9.26 (Loizou 2nd ed., §9.4) with a
% fixed smoothing factor alpha = cfg.noiseAlpha, updating the noise PSD
% estimate ONLY in speech-absent frames (VAD == 0), per the "simplest
% approach" of §9.1: during speech the estimate stays frozen. The
% per-bin SNR-dependent variant of §9.4.1 (Eq. 9.27-9.29) is out of the
% project scope by fixed decision.
%
% P is the energy-normalized periodogram (P = |Y|^2/U, U = sum(w.^2)),
% so for white noise E[P(k)] = sigma^2 in every bin. Initialization: the
% mean periodogram of the first cfg.noiseInit frames (noise-only lead-in
% of the test signals; the assumption is documented here and in the lab).

alpha = cfg.noiseAlpha;
M = cfg.noiseInit;
[~, nF] = size(P);
lam = zeros(size(P));
lam(:,1) = mean(P(:, 1:min(M,nF)), 2);
for f = 2:nF
    if vad(f) == 0
        lam(:,f) = alpha*lam(:,f-1) + (1-alpha)*P(:,f);
    else
        lam(:,f) = lam(:,f-1);      % frozen during speech (§9.1)
    end
end
end
