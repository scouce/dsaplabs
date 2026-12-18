function [G, gam] = spectral_subtraction(P, lam, p)
%DSAP.ENHANCE.SPECTRAL_SUBTRACTION Basic spectral subtraction (magnitude rule), as a gain.
%
%   [G, GAM] = DSAP.ENHANCE.SPECTRAL_SUBTRACTION(P, LAM, PSTRUCT) is the
%   P3 comparison arm: Loizou's basic spectral subtraction (Speech
%   Enhancement, 2nd ed., Ch. 5.1), the magnitude subtraction rule
%
%       |S(k)| = max( |Y(k)| - alpha*|D(k)| , beta*|D(k)| )      (Ch. 5.1)
%
%   written as a per-bin gain so it is a drop-in plug-in over the same
%   STFT chain as DSAP.ENHANCE.DIETHORN:
%
%       G(k) = max( 1 - alpha*|D(k)|/|Y(k)| , beta )   clipped to [0,1]
%       Yh   = G .* Y
%
%   ALPHA is the oversubtraction factor: alpha = 1 is the plain rule;
%   alpha > 1 subtracts more and is the classical answer to residual
%   noise (Ch. 5.2's standard variant). BETA is the spectral floor: it
%   keeps the gain away from zero and is the rule's first line against
%   musical noise (beta = 0 leaves the isolated residual peaks that give
%   the algorithm its name).
%
%   The rule has no speech/non-speech logic of its own: it consumes the
%   noise PSD estimate of the VAD-gated estimator
%   (DSAP.NOISEEST.VAD_GATED_RECURSIVE, Eq. 9.26). The VAD is therefore
%   part of this arm's cost, which is exactly what the comparison
%   against Diethorn measures - the chapter's long-attack envelope
%   replaces the decision stage entirely.
%
%   Inputs:
%     P     - energy-normalized periodogram |Y|^2/U (bins x frames),
%             the same domain as DSAP.NOISEEST.VAD_GATED_RECURSIVE
%             (U = sum(w.^2); for white noise E[P] = sigma^2 per bin)
%     lam   - noise PSD estimate, same normalization, bins x frames
%     p     - struct (optional): alpha oversubtraction (default 1),
%             beta spectral floor (default 0.02)
%
%   Outputs:
%     G     - per-bin gain in [beta, 1]
%     gam   - a-posteriori SNR P./lam (diagnostics, same name as the
%             Diethorn arm's gamma)
%
%   Cites: Loizou 2nd ed. Ch. 5.1 (magnitude subtraction), Ch. 5.2
%   (oversubtraction alpha and spectral floor beta), Ch. 9.4 (noise
%   estimate input, Eq. 9.26).

alpha = 1;
beta  = 0.02;
if nargin >= 3 && isstruct(p)
    if isfield(p, 'alpha') && ~isempty(p.alpha), alpha = p.alpha; end
    if isfield(p, 'beta')  && ~isempty(p.beta),  beta  = p.beta;  end
end

Yn = sqrt(max(P, 0));
Dn = sqrt(max(lam, 0));

G = 1 - alpha * (Dn ./ max(Yn, realmin));   % magnitude subtraction, as a gain
G = max(G, beta);                            % spectral floor (Ch. 5.2)
G = min(G, 1);                               % nothing amplified

if nargout > 1
    gam = P ./ max(lam, realmin);
end
end
