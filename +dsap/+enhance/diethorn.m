function [G, gam, env] = diethorn(P, p)
%DSAP.ENHANCE.DIETHORN Diethorn's subband noise reducer (soft a-posteriori-SNR gain).
%
%   [G, GAM] = DSAP.ENHANCE.DIETHORN(P, PSTRUCT) implements the example
%   noise-reduction algorithm of E. J. Diethorn, "Subband Noise Reduction
%   Methods for Speech Enhancement," Ch. 4 in Huang & Benesty (eds.),
%   Audio Signal Processing for Next-Generation Multimedia Communication
%   Systems (Kluwer, 2004) - the lab 2 doctrine:
%     SS4.1              over-bar quantities are averaged MAGNITUDES
%     SS4.2 Eq.4.29      one-pole recursion
%     SS4.3 Eq.4.32-4.33 two-sided single-pole recursion (attack/decay
%                        coefficient selection)
%     SS5.2.1            per-band envelope pair: noisy-speech envelope
%                        Ybar (attack ~1 ms, decay ~10 ms) and noise
%                        envelope Vbar (attack ~4 s, decay ~1 ms)
%     SS5.2.2 Eq.4.35    soft gain  G = min(1, (gamma/theta)^pexp),
%                        gamma = a-posteriori SNR of the envelope pair
%   The long attack of the noise envelope replaces the speech/no-speech
%   logic (SS5.2.1): no VAD, no calibrated threshold, level-invariant.
%   The gain multiplies the complex spectrum: Yh = G.*Y.
%
%   POLE CONVERSION (rate doctrine, measured in lab 2): the chapter's
%   subband runs at 500 Hz (L=16, N=64, 8 kHz); ours at 125 Hz (R=128,
%   N=512, 16 kHz). The poles are converted PER SAMPLE (statistical
%   parity: both banks are 4x-oversampled DFT filter banks, so identical
%   per-sample poles reproduce the chapter's envelope statistics; the
%   wall-clock meanings scale by 500/125 = 4: 1 ms->8 ms, 10 ms->80 ms,
%   4 s->16 s). The wall-clock conversion was measured and rejected: at
%   125 Hz it under-smooths Ybar and the noise floor lands 15 dB above
%   the chapter's SS5.3 example (the probe evidence is in the lab 2
%   report; owner-verify item #4).
%
%   GAMMA BOUND: SS5.2.2 states the gain "is bounded below by the
%   reciprocal of the detection threshold". The bound requires
%   gamma >= 1, i.e. Vbar <= Ybar (the noise reference cannot exceed the
%   signal that contains it - the a-posteriori SNR of a signal over its
%   own noise content is >= 1 by construction). The clamp
%   Vbar = min(Vbar, Ybar) enforces the chapter's own bound pointwise;
%   without it the symmetric-pole readings dip below the bound
%   (measured: min gain -20.6 dB < 1/theta).
%
%   Inputs:
%     P       - |Y|^2 power spectrogram, bins x frames (columns are
%               frames - the package convention of DSAP.STFT.ANALYZE),
%               RAW units (gamma is a ratio, so U cancels - but P.V0
%               must be in the SAME raw magnitude units)
%     p       - struct from DSAP.SIM.LAB2_CONSTANTS:
%                 a_att    Ybar attack pole   (chapter 1 ms -> 0.1353)
%                 a_dec_s  Ybar decay pole    (chapter 10 ms -> 0.8187)
%                 a_up     Vbar attack pole   (chapter 4 s -> 0.99950)
%                 a_dn     Vbar decay pole    (chapter 1 ms -> 0.1353)
%                 theta    detection threshold (SS5.3 example: -18 dB
%                          minimum gain => theta = 10^(18/20) = 7.943)
%                 pexp     gain expansion factor (1: linear decay, SS5.2.2)
%                 guard    startup pad frames where Vbar is held at V0
%                          (lab 1 SS3.2 alignment; the chapter's filter
%                          bank starts with real signal, our Buffer
%                          emits the pad frames - the guard restores
%                          parity)
%                 V0       per-bin noise-envelope initial condition
%                          (magnitude, raw units: sqrt(U.*lam0))
%                 mode     'sub' (default): the noise-envelope recursion
%                          input is the SMOOTHED noisy-speech envelope
%                          Ybar - the SS5.2.1 substitution reading
%                          ("(4.33) uses [.] in place of [.]"; the long
%                          attack replaces the decision logic); 'raw':
%                          the recursion input is the instantaneous
%                          magnitude x. Owner-verify item #1.
%
%   Outputs:
%     G       - gain matrix (bins x frames), amplitude-domain (Eq. 4.35)
%     gam     - a-posteriori SNR gamma = (Ybar/Vbar)^2 (bins x frames)
%     env     - struct with the envelope history (.Ybar, .Vbar), for
%               the lab figures and the Question-2 bias measurement
%
%   Cites: Diethorn Ch. 4 (Huang & Benesty 2004) SS4.1-4.3, SS5.1-5.3,
%   Eq. 4.29, 4.32-4.33, 4.35. No MCRA (plan fixed decision): the
%   two-sided recursion is the Etter-Moschytz/Diethorn family [17][19].
%
%   See also DSAP.SIM.LAB2_CONSTANTS, DSAP.SIM.BUILD_LAB2_MODEL.

if ~isfield(p, 'mode') || isempty(p.mode), p.mode = 'sub'; end

[nK, nF] = size(P);            % bins x frames (package convention)
G   = zeros(nK, nF);
gam = zeros(nK, nF);
env.Ybar = zeros(nK, nF);
env.Vbar = zeros(nK, nF);

Ya = p.V0(:);  Yd = p.V0(:);   % Ybar's two one-pole states (attack/decay)
Vu = p.V0(:);  Vd = p.V0(:);   % Vbar's two one-pole states (attack/decay)

for l = 1:nF
    x = sqrt(P(:, l));         % per-band magnitude (SS4.1)

    % --- noisy-speech envelope (SS5.2.1: attack ~1 ms, decay ~10 ms):
    % two-sided recursion (Eq. 4.32 coefficient selection) realized as
    % the MAX of the two poles - fast pole follows rises (speech onset),
    % slow pole holds the release (Eq. 4.29 poles, per-sample converted).
    Ya = p.a_att   * Ya + (1 - p.a_att)   * x;
    Yd = p.a_dec_s * Yd + (1 - p.a_dec_s) * x;
    Ybar = max(Ya, Yd);

    % --- noise envelope (SS5.2.1: attack ~4 s, decay ~1 ms): the MIN of
    % the two poles - rises with the slow pole (speech cannot inflate
    % it: SS5.2.1's "long attack time ... in place of the logic"), falls
    % with the fast one. Input: the smoothed Ybar ('sub', the SS5.2.1
    % substitution reading) or the raw magnitude ('raw').
    switch p.mode
        case 'sub', xin = Ybar;
        case 'raw', xin = x;
        otherwise
            error('dsap:enhance:mode', 'p.mode must be ''sub'' or ''raw''.');
    end
    Vu = p.a_up * Vu + (1 - p.a_up) * xin;
    Vd = p.a_dn * Vd + (1 - p.a_dn) * xin;
    Vbar = min(Vu, Vd);

    % gamma >= 1 clamp: enforces SS5.2.2's bound (gain >= 1/theta)
    Vbar = min(Vbar, Ybar);

    if l <= p.guard
        Vbar = p.V0(:);        % startup guard (lab 1 SS3.2 pad parity)
        Vbar = min(Vbar, Ybar);
    end

    env.Ybar(:, l) = Ybar;
    env.Vbar(:, l) = Vbar;

    gam(:, l) = (Ybar ./ max(Vbar, realmin)).^2;         % a-posteriori SNR
    G(:, l)   = min(1, (gam(:, l) / p.theta).^p.pexp);    % Eq. 4.35
end
end
