function [snr, snrFrames] = segsnr(y, ref, cfg)
%DSAP.EVAL.SEGSNR Segmental SNR in dB (Loizou 2nd ed., §11.1.1).
%
%   SNR = DSAP.EVAL.SEGSNR(Y, REF, CFG) averages the per-frame SNR of the
%   processed signal Y against the clean reference REF:
%
%       SNR_m = 10*log10( sum(ref_m.^2) / sum((ref_m - y_m).^2) )   (§11.1.1)
%
%   in frames of CFG.L samples (the project's front-end frame, 512
%   samples ~= 32 ms; the chapter's typical 15-25 ms prescription is met
%   within the same order and the frame matches the analysis chain, so
%   segmental SNR and the STFT operate on the same grid). Per-frame
%   values are clipped to [-10, +35] dB before averaging, as §11.1.1
%   prescribes (silence frames would otherwise dominate the mean).
%
%   SNRFRAMES returns the unclipped per-frame values (diagnostics).
%
%   Cites: Loizou 2nd ed. §11.1.1 (segmental SNR, clipping range).

L = cfg.L;
n = min(numel(y), numel(ref));
y   = y(1:n);
ref = ref(1:n);

nF = floor(n / L);
snrFrames = nan(nF, 1);
for f = 1:nF
    i0 = (f-1)*L + 1;
    r  = ref(i0 : i0+L-1);
    e  = ref(i0 : i0+L-1) - y(i0 : i0+L-1);
    pe = sum(e.^2);
    ps = sum(r.^2);
    if ps <= eps
        snrFrames(f) = NaN;            % no reference energy: excluded
    elseif pe <= eps
        snrFrames(f) = 35;             % exact reconstruction: clip ceiling
    else
        snrFrames(f) = 10*log10(ps / pe);
    end
end
v = snrFrames(~isnan(snrFrames));
v = min(max(v, -10), 35);              % §11.1.1 clipping
snr = mean(v);
end
