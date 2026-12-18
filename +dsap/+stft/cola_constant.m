function rep = cola_constant(cfg)
%DSAP.STFT.COLA_CONSTANT COLA compliance check (Loizou 2nd ed., Eq. 2.87).
%
% REP = DSAP.STFT.COLA_CONSTANT(CFG) computes the pointwise sum of the
% analysis window shifted by hops of R samples, over one hop period, and
% reports its minimum, maximum, deviation and mean C. Overlap-add
% reconstruction is exact (within the constant C = W(0)/R, Eq. 2.87) when
% the deviation is zero. For the project window (Hann periodic) the
% expected values are C = 2 at 75% overlap and C = 1 at 50%.

L = cfg.L; R = cfg.R; w = cfg.win(:);
F = ceil(L/R);
wsum = zeros(R, 1);
for f = 0:F-1
    idx = (1:R)' + f*R;
    ok = idx <= L;
    wsum(ok) = wsum(ok) + w(idx(ok));
end
rep = struct('min', min(wsum), 'max', max(wsum), ...
             'dev', max(wsum) - min(wsum), 'C', mean(wsum));
end
