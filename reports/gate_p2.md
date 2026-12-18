# Gate P2 report - Diethorn subband noise reducer

**Date:** 2026-12-16 15:27
**Result:** tests PASS (P1 harness 6/6 unchanged + test_diethorn); model cross-check 8/8 PASS (reports/lab2_sim_check.md).

## What was built
Lab 2 (owner amendment: Diethorn Ch. 4 as the lab doctrine):
- `+dsap/+enhance/diethorn.m` - the package reference: envelope pair, gamma, soft gain
- `+dsap/+sim/lab2_constants.m` - the design table (per-sample pole parity)
- `+dsap/+sim/build_lab2_model.m` + `models/lab2_sys.slx` - the model (lab 1 chain + diethorn_gain)
- `+dsap/+sim/capture_lab2_figs.m` - 8 cross-checks + figures + report
- `tests/test_diethorn.m` - 6 structural unit tests
- `dsap.demo.make_test_signal` now also returns the clean speech (speech-core mask)

## What surprised us (the measured design decisions)
- The chapter's wall-clock time constants convert to our 125 Hz frame rate by
  PER-SAMPLE pole parity, not by wall-clock: the wall-clock conversion leaves Ybar
  under-smoothed and the measured noise floor lands 15 dB above the chapter's SS5.3
  example. Per-sample parity (a_att=0.1353, a_dec_s=0.8187, a_up=0.9995, a_dn=0.1353)
  reproduces the chapter's statistics (median noise gain -16.8 dB, floor bound exact).
- The 1/theta gain floor of SS5.2.2 requires gamma >= 1 (Vbar <= Ybar): enforced
  by construction. Without it the symmetric-pole readings dip to -20.6 dB, violating
  the chapter's own bound.
- Baking model constants at 6 decimals is NOT enough for a_up = 0.999500 (the
  attack increment 1-a keeps only 3 significant digits): the model diverged from the
  package at 4e-4. Baked at 12 significant digits, the model matches to 5.7e-10.
- The speech-protection check needs the per-band truth: weak inter-harmonic bins
  are floored BY DESIGN (per-band detection). The clean-speech core (>= +19 dB over
  noise per bin) passes G = 1 EXACTLY over 9728 positions.

## Owner-verify items (equation images the PDF text extraction cannot read)
1. Eq. 4.33's substitution (p. 108): implemented as noise-envelope input = the
   smoothed Ybar (mode 'sub'); mode 'raw' is switchable.
2. The typical theta range (p. 110): theta = 7.94 derived from SS5.3's -18 dB.
3. SS5.3's example theta and p (p. 111): consistent with theta = 7.94, p = 1.

## Amendment record (owner, 2026-12-16)
- Lab 2 = Diethorn Ch. 4 SS5 example implementation (the automatic threshold and
   the first noise reducer, in one). Lab 2b (hard-gate hybrid) optional; Lab 3 = the
   Loizou estimator families, compared against this reducer on the same chain.
   Fixed decision amended FOR THIS ALGORITHM: the noise envelope is not VAD-gated
   (SS5.2.1's long attack replaces the gate); Lab 1's Eq. 9.26 chain remains the
   baseline. No MCRA stands (Etter-Moschytz/Diethorn family [17][19]).

## Parameter proposals for owner approval
- theta = 7.94 (SS5.3 example), p = 1; per-sample poles as in lab2_constants.m
- mode = 'sub' (Eq. 4.33 reading), guard = 4 pad frames, V0 = sqrt(U.*lam0)

## Hours
- Development (P2: doctrine verification vs the chapter text, readings probe, package,
   model, tests, capture, gate): ~7 h. Owner: gate execution and verification.

## Clean-room statement
Implemented only from the cited public source (Diethorn, Ch. 4 in Huang & Benesty,
Audio Signal Processing for Next-Generation Multimedia Communication Systems,
Kluwer 2004) and the approved project documents. The book's companion code, if any,
was not used and was not ported. No MCRA method introduced.

## Owner checklist (plan §4 + lab 2)
- [ ] All tests pass, run with one command
- [ ] Every module docstring cites its chapter/section
- [ ] Clean-room checklist clean
- [ ] Short results note read
- [ ] One runnable demo (demos/p2_demo_enhanced.wav)
- [ ] Owner-verify items settled against the book (pp. 108/110/111)
- [ ] Amendment record acknowledged (Diethorn doctrine for P2)
