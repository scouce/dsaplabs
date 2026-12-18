function [X, t] = analyze(x, cfg)
%DSAP.STFT.ANALYZE STFT analysis (Loizou 2nd ed., Eq. 2.64-2.65).
%
% [X, T] = DSAP.STFT.ANALYZE(X, CFG) computes the discrete STFT of the
% signal x with the front-end of CFG: the N-point DFT (Eq. 2.65, N >= L)
% of each L-sample windowed frame, hopped by R samples. Edges are
% zero-padded (front pad L, back pad L) so every sample of x is covered
% by a full set of overlapping windows.
%
% Outputs: X (nfft x nFrames, full complex spectrum) and T (nFrames x 1)
% with the frame-center times in seconds, relative to the start of x.

x = x(:);
n = numel(x);
L = cfg.L; R = cfg.R; nfft = cfg.nfft; w = cfg.win(:);

xp = [zeros(L,1); x; zeros(L,1)];        % edge padding (front L, back L)
nFrames = floor((numel(xp) - L)/R) + 1;
X = zeros(nfft, nFrames);
for f = 1:nFrames
    i0 = (f-1)*R;
    seg = xp(i0+1 : i0+L) .* w;
    X(:,f) = fft(seg, nfft);
end
t = ((0:nFrames-1)'*R + L/2 - L) / cfg.fs;   % frame centers (s)
end
