function y = synthesize(X, cfg, n)
%DSAP.STFT.SYNTHESIZE Overlap-add synthesis (Loizou 2nd ed., Eq. 2.83-2.87).
%
% Y = DSAP.STFT.SYNTHESIZE(X, CFG, N) reconstructs the time signal from
% the STFT X (as produced by DSAP.STFT.ANALYZE) by the overlap-and-add
% method (§2.5.4.2): the inverse DFTs are summed at their frame positions
% and the result is divided by the actual pointwise window-sum
% sum_r w(rR-n) (Eq. 2.87), which makes the identity chain exact at the
% signal edges too. N is the original signal length in samples; the
% analysis padding is trimmed and Y has exactly N samples.

if nargin < 3, n = []; end
L = cfg.L; R = cfg.R; w = cfg.win(:);
[nfft, nFrames] = size(X);

len = (nFrames-1)*R + L;
y    = zeros(len, 1);
wsum = zeros(len, 1);
for f = 1:nFrames
    i0 = (f-1)*R;
    seg = ifft(X(:,f), nfft);
    y(i0+1 : i0+L)    = y(i0+1 : i0+L)    + seg(1:L);
    wsum(i0+1 : i0+L) = wsum(i0+1 : i0+L) + w;
end
valid = wsum > eps;
y(valid) = y(valid) ./ wsum(valid);

y = y(L+1:end);                          % trim the front analysis pad
if ~isempty(n)
    if numel(y) < n
        error('dsap:stft:length', ...
            'Reconstruction (%d samples) is shorter than the requested length n=%d.', numel(y), n);
    end
    y = y(1:n);
end
end
