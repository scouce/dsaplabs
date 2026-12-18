# Lab 1 - Simulink model cross-check (lab1_sys vs dsap package)

Model variant: A (native DSP blocks).

Model frames: 372 (package frames: 380; model frame m = package frame m+4). Emitted OLA span: 47616 of 48000 samples - the final L-R=384 samples stay inside the accumulator when the file ends (real-time tail effect).

| # | Check | Value | Criterion | Result |
|---|-------|-------|-----------|--------|
| 1 | P model vs package (aligned frames), max abs diff | 1.441e-11 | < 1e-8 | PASS |
| 2 | E model vs package (aligned frames), max abs diff | 2.435e-10 | < 1e-8 | PASS |
| 3 | VAD recall on true speech frames | 1 | = 1 | PASS |
| 4 | VAD agreement vs offline pipeline | 0.9946 | >= 0.95 | PASS |
| 5 | noise PSD frozen during speech, max abs diff | 0 | = 0 | PASS |
| 6 | noise PSD broadband, last 21 frames (dB re sigma^2) | 0.1268 | |dB| <= 0.5 | PASS |
| 7 | identity vs x, max abs error | 1.54e-11 | < 1e-10 | PASS |
| 8 | identity vs dsap.stft.synthesize, max abs error | 1.54e-11 | < 1e-10 | PASS |

Notes: (1) Variant A starts the recursion from lam0 and updates from
frame 1, while the package and Variant B pin frame 1 to the init value
(lam0 = design-time mean of the first 10 periodograms);
(2) the model VAD median is causal (trailing 3-point), the package median
is centered - expect 1-2 frame disagreements at segment boundaries;
(3) identity is computed where the window-sum is nonzero.
   (Variant A note) the Buffer emits one zero frame plus L/R-1 partial
   frames [zeros; leading x] before the first full frame - the real-time
   equivalent of the package front pad - so the OLA reconstructs x from
   the very first sample; the emitted tail is only partially covered (the
   last L-R samples stay inside the accumulator - Q4).

Figures written to the HTML edition figures folder:
- dsap1_fig06_model.png (auto, if exported) - complete model canvas
- dsap1_fig10_spectrogram.png (auto) - spectrogram of P
- dsap1_fig11_vad.png (auto) - energy, threshold, decision, truth
- dsap1_fig12_noise.png (auto) - Eq. 9.26 estimate evolution
- dsap1_fig13_identity.png (auto) - identity reconstruction
Manual captures (dialogs, Library Browser, code windows, live scopes):
see the lab Appendix B shot list.
