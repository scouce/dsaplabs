# DSP Labs — MATLAB & Simulink speech enhancement

Two verified speech-enhancement labs. Each lab closes by comparing the
Simulink model against the MATLAB reference implementation: the numbers
must match.

## Lab 1 — the chain

STFT analysis/synthesis with a 512-sample Hann window and 75% overlap,
energy-based VAD and a noise estimator, all frame-based.

## Lab 2 — Diethorn subband noise reducer

The automatic threshold and the noise reduction are the same mechanism:
the long-attack noise envelope decides. Smooth gain, no hard threshold.
Lab 1 sits inside the same model for comparison.

## Verification

Each lab is checked in one pass that compares the model against the
MATLAB package:

```matlab
addpath(genpath(pwd))
dsap.sim.capture_lab1_figs   % 8 checks against models/lab1_sys.slx
dsap.sim.capture_lab2_figs   % 8 checks against models/lab2_sys.slx
```

A clean run reports 8/8 pass. The reports from the recorded runs are in
`reports/` (model cross-check 8/8 PASS, unit tests PASS).

Unit tests:

```matlab
tests/run_all_tests.m
```

## Models

`models/` contains both `.slx` files, ready to open. To regenerate them
from scratch:

```matlab
dsap.sim.build_lab1_model(true)   % generates lab1_sys.slx
dsap.sim.build_lab2_model(true)   % copies lab 1 and adds the Diethorn block
```

Each generator checks every parameter and connection and prints ok/fail
in the console.

## Layout

```
+dsap/    MATLAB package (stft, vad, noiseest, enhance, eval, sim, io, demo, config)
models/   the two Simulink models
tests/    unit tests (run_all_tests.m)
gate_p*.m phase gates
reports/  verification reports
demos/    demo signals and result figures
```

## Requirements

MATLAB with Simulink.

## Status

Lab 1 and Lab 2 verified 8/8. Next: the Loizou families (spectral
subtraction, Wiener, MMSE) against the Diethorn reducer in the same chain.
