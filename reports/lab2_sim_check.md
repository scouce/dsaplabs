# Lab 2 - Simulink model cross-check (lab2_sys vs dsap package)

Model: lab 1 chain (Variant A) + diethorn_gain between FFT and IFFT.
Doctrine: Diethorn Ch. 4 (Huang & Benesty 2004), Eq. 4.29/4.32-4.33, SS5.2.1, Eq. 4.35.

| # | Check | Value | Criterion | Result |
|---|-------|-------|-----------|--------|
| 1 | G model vs package (aligned frames), max abs diff | 5.711e-10 | < 1e-8 | PASS |
| 2 | Yh = G.*Y model vs package, max abs diff | 8.125e-09 | < 1e-8 | PASS |
| 3 | speech core G = 1 exactly (9728 positions) | 0 | < 1e-12 | PASS |
| 4 | noise-only median gain -16.81 dB (floor bound -18.00; min = 1/theta exact) | 0.1259 | median +-3 dB of 1/theta; min = 1/theta | PASS |
| 5 | measured noise-floor reduction, 10log10(mean G^2) | -10.51 | >= 10 dB reduction (reference: 1/theta = -18.06 dB) | PASS |
| 6 | level invariance: max |G(-10 dB) - G| (no recalibration) | 1.066e-14 | < 1e-9 | PASS |
| 7 | OLA synthesis vs dsap.stft.synthesize(Yh_ref), max abs err | 5.046e-11 | < 1e-10 | PASS |
| 8 | baseline intact: Pmodel vs package, max abs diff | 1.441e-11 | < 1e-8 | PASS |

Measured evidence (the lab 2 design decisions, with numbers):
- Pole conversion: per-sample parity with the chapter's 500 Hz subband rate
  (a_att=0.1353, a_dec_s=0.8187, a_up=0.9995, a_dn=0.1353). The wall-clock
  conversion was measured and rejected: the noise floor landed 15 dB above
  the chapter's SS5.3 example (under-smoothed Ybar at 125 Hz).
- gamma >= 1 clamp (Vbar <= Ybar): enforces SS5.2.2's bound gain >= 1/theta.
  Measured: min gain = 1/theta exact; without the clamp the symmetric-pole
  readings dip to -20.6 dB, below the chapter's own bound.
- Noise-only steady state: median -16.81 dB (bound -18.00 dB); measured averaged
  floor reduction 10.5 dB vs the chapter's ~18 dB: the residual is the
  per-bin envelope bias (Question 2) - our bins are 4x narrower (31.25 Hz)
  than the chapter's subbands (125 Hz), so the envelope pair carries more
  chi-square fluctuation per smoothing window.
- Speech protection: G = 1 EXACTLY over 9728 strong-speech positions; weak
  inter-harmonic bins are floored by design (per-band detection, SS5.2).
- Level invariance: a -10 dB input shift (V0 rescaled from its own lead-in,
  no recalibration) leaves G bit-identical - lab 1 Question 2 closed.

Owner-verify items (equation images the PDF text extraction cannot read):
1. Eq. 4.33's substitution (p. 108): implemented as the noise-envelope
   recursion input = the smoothed Ybar (mode 'sub'); mode 'raw' is
   switchable in the constants struct. 2. The typical theta range (p. 110):
   theta = 7.94 derived from SS5.3's -18 dB example. 3. SS5.3's example
   theta and p (p. 111): consistent with theta = 7.94, p = 1.

Figures written to the HTML edition figures folder:
- dsap2_fig01_model.png (auto) - model canvas (lab 1 chain + diethorn_gain)
- dsap2_fig04_envelopes.png (auto) - envelope pair + gamma, one bin
- dsap2_fig05_gain.png (auto) - gain spectrogram (0 dB to the -18 dB floor)
- dsap2_fig06_floor.png (auto) - noise PSD before/after (the SS5.3 number)
- dsap2_fig07_waveform.png (auto) - waveforms + broadband gain
Manual captures (diethorn_gain code window, wiring zoom, dialogs): see the
lab Appendix B shot list.
