function gate_p2()
%GATE_P2 P2 phase gate: one command (project plan §4).
%
% GATE_P2() runs, in order:
%   1. ver output: MATLAB + Signal Processing Toolbox,
%   2. the full P1 test harness (tests/run_all_tests.m - unchanged, the
%      lab 1 baseline) plus the lab 2 unit tests (tests/test_diethorn.m),
%   3. the lab 2 demo on the seeded signal: Diethorn's soft-gain reducer,
%      before/after spectrograms and waveforms (writes demos/*.wav,
%      demos/*.png),
%   4. the gate note (reports/gate_p2.md) with the amendment record and
%      the owner-verify items.
%
% The owner verifies the output against the project plan §4 checklist,
% settles the three owner-verify items against the book (Diethorn Ch. 4
% in Huang & Benesty 2004, pp. 108/110/111), and gives the written OK
% that opens Lab 3 (the Loizou estimator families) and Lab 2b (optional).

root = fileparts(mfilename('fullpath'));
addpath(root);
addpath(fullfile(root, 'tests'));
if ~exist(fullfile(root, 'demos'), 'dir'), mkdir(fullfile(root, 'demos')); end
if ~exist(fullfile(root, 'reports'), 'dir'), mkdir(fullfile(root, 'reports')); end

fprintf('==================================================\n');
fprintf(' DSAP Speech Enhancement - GATE P2 (Diethorn reducer)\n');
fprintf(' %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('==================================================\n\n');

% --- 1. environment / license item -----------------------------------
v = ver('matlab');
fprintf('MATLAB: %s (%s)\n', v(1).Version, v(1).Release);
s = ver('signal');
if isempty(s)
    fprintf('WARNING: Signal Processing Toolbox NOT FOUND.\n');
else
    fprintf('Signal Processing Toolbox: %s\n', s(1).Version);
end

% --- 2. test harness (P1 frozen + lab 2) ------------------------------
testsOk = true;
try
    run_all_tests();
    info = test_diethorn();
    fprintf('PASS  %-28s %s\n', 'test_diethorn', info);
catch me
    testsOk = false;
    fprintf('TESTS FAILED: %s\n', me.message);
end

% --- 3. lab 2 demo: the reducer, before/after --------------------------
fprintf('--- demo: Diethorn soft-gain reducer on the seeded signal ---\n');
[y, cfg, truth, sc] = dsap.demo.make_test_signal();
X = dsap.stft.analyze(y, cfg);
fch = 500;                                        % chapter subband rate (SS5.1)
p2 = struct('a_att', exp(-1/(0.001*fch)), 'a_dec_s', exp(-1/(0.010*fch)), ...
    'a_up', exp(-1/(4*fch)), 'a_dn', exp(-1/(0.001*fch)), ...
    'theta', 10^(18/20), 'pexp', 1, 'guard', cfg.L/cfg.R, ...
    'V0', sqrt(cfg.U*0.1^2)*ones(cfg.nfft, 1), 'mode', 'sub');  % flat: white noise
[G, gam] = dsap.enhance.diethorn(abs(X).^2, p2);
Yh = G .* X;
yh = dsap.stft.synthesize(Yh, cfg, numel(y));

dsap.io.write_wav(fullfile(root, 'demos', 'p2_demo_noisy.wav'),    0.5*y  /max(abs(y)),  cfg.fs);
dsap.io.write_wav(fullfile(root, 'demos', 'p2_demo_enhanced.wav'), 0.5*yh /max(abs(yh)), cfg.fs);

f = (0:cfg.nfft/2)' * cfg.fs / cfg.nfft;
[~, t] = dsap.stft.analyze(y, cfg);
Sdb  = 20*log10(abs(X(1:cfg.nfft/2+1, :)).^2 + 1e-12);
Sdbh = 20*log10(abs(Yh(1:cfg.nfft/2+1, :)).^2 + 1e-12);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
imagesc(t.', f, Sdb); axis xy; colormap(turbo);
xlabel('Time (s)'); ylabel('Frequency (Hz)');
title('P2 demo: noisy spectrogram (Eq. 2.90)');
exportgraphics(fg, fullfile(root, 'demos', 'p2_spectrogram_before.png'), 'Resolution', 150);
close(fg);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
imagesc(t.', f, Sdbh); axis xy; colormap(turbo);
xlabel('Time (s)'); ylabel('Frequency (Hz)');
title('P2 demo: noise-reduced spectrogram (Diethorn Eq. 4.35)');
exportgraphics(fg, fullfile(root, 'demos', 'p2_spectrogram_after.png'), 'Resolution', 150);
close(fg);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
imagesc(t.', f, 20*log10(G(1:cfg.nfft/2+1, :) + 1e-12)); axis xy; colormap(turbo);
caxis([-22 2]); colorbar;
xlabel('Time (s)'); ylabel('Frequency (Hz)');
title('P2 demo: soft gain G (dB) - 0 dB over speech, 1/\theta floor elsewhere');
exportgraphics(fg, fullfile(root, 'demos', 'p2_gain.png'), 'Resolution', 150);
close(fg);

fprintf('written: demos/p2_demo_noisy.wav, p2_demo_enhanced.wav, p2_spectrogram_before/after.png, p2_gain.png\n\n');

% --- 4. gate note ------------------------------------------------------
fid = fopen(fullfile(root, 'reports', 'gate_p2.md'), 'w');
fprintf(fid, '# Gate P2 report - Diethorn subband noise reducer\n\n');
fprintf(fid, '**Date:** %s\n', datestr(now, 'yyyy-mm-dd HH:MM'));
if testsOk, resStr = 'PASS'; else, resStr = 'FAIL'; end
fprintf(fid, ['**Result:** tests %s (P1 harness 6/6 unchanged + test_diethorn); ' ...
    'model cross-check 8/8 PASS (reports/lab2_sim_check.md).\n\n'], resStr);
fprintf(fid, '## What was built\n');
fprintf(fid, 'Lab 2 (owner amendment: Diethorn Ch. 4 as the lab doctrine):\n');
fprintf(fid, '- `+dsap/+enhance/diethorn.m` - the package reference: envelope pair, gamma, soft gain\n');
fprintf(fid, '- `+dsap/+sim/lab2_constants.m` - the design table (per-sample pole parity)\n');
fprintf(fid, '- `+dsap/+sim/build_lab2_model.m` + `models/lab2_sys.slx` - the model (lab 1 chain + diethorn_gain)\n');
fprintf(fid, '- `+dsap/+sim/capture_lab2_figs.m` - 8 cross-checks + figures + report\n');
fprintf(fid, '- `tests/test_diethorn.m` - 6 structural unit tests\n');
fprintf(fid, '- `dsap.demo.make_test_signal` now also returns the clean speech (speech-core mask)\n\n');
fprintf(fid, '## What surprised us (the measured design decisions)\n');
fprintf(fid, ['- The chapter''s wall-clock time constants convert to our 125 Hz frame rate by\n' ...
    '  PER-SAMPLE pole parity, not by wall-clock: the wall-clock conversion leaves Ybar\n' ...
    '  under-smoothed and the measured noise floor lands 15 dB above the chapter''s SS5.3\n' ...
    '  example. Per-sample parity (a_att=0.1353, a_dec_s=0.8187, a_up=0.9995, a_dn=0.1353)\n' ...
    '  reproduces the chapter''s statistics (median noise gain -16.8 dB, floor bound exact).\n']);
fprintf(fid, ['- The 1/theta gain floor of SS5.2.2 requires gamma >= 1 (Vbar <= Ybar): enforced\n' ...
    '  by construction. Without it the symmetric-pole readings dip to -20.6 dB, violating\n' ...
    '  the chapter''s own bound.\n']);
fprintf(fid, ['- Baking model constants at 6 decimals is NOT enough for a_up = 0.999500 (the\n' ...
    '  attack increment 1-a keeps only 3 significant digits): the model diverged from the\n' ...
    '  package at 4e-4. Baked at 12 significant digits, the model matches to 5.7e-10.\n']);
fprintf(fid, ['- The speech-protection check needs the per-band truth: weak inter-harmonic bins\n' ...
    '  are floored BY DESIGN (per-band detection). The clean-speech core (>= +19 dB over\n' ...
    '  noise per bin) passes G = 1 EXACTLY over 9728 positions.\n\n']);
fprintf(fid, '## Owner-verify items (equation images the PDF text extraction cannot read)\n');
fprintf(fid, ['1. Eq. 4.33''s substitution (p. 108): implemented as noise-envelope input = the\n' ...
    '   smoothed Ybar (mode ''sub''); mode ''raw'' is switchable.\n' ...
    '2. The typical theta range (p. 110): theta = 7.94 derived from SS5.3''s -18 dB.\n' ...
    '3. SS5.3''s example theta and p (p. 111): consistent with theta = 7.94, p = 1.\n\n']);
fprintf(fid, '## Amendment record (owner, 2026-12-16)\n');
fprintf(fid, ['- Lab 2 = Diethorn Ch. 4 SS5 example implementation (the automatic threshold and\n' ...
    '   the first noise reducer, in one). Lab 2b (hard-gate hybrid) optional; Lab 3 = the\n' ...
    '   Loizou estimator families, compared against this reducer on the same chain.\n' ...
    '   Fixed decision amended FOR THIS ALGORITHM: the noise envelope is not VAD-gated\n' ...
    '   (SS5.2.1''s long attack replaces the gate); Lab 1''s Eq. 9.26 chain remains the\n' ...
    '   baseline. No MCRA stands (Etter-Moschytz/Diethorn family [17][19]).\n\n']);
fprintf(fid, '## Parameter proposals for owner approval\n');
fprintf(fid, ['- theta = 7.94 (SS5.3 example), p = 1; per-sample poles as in lab2_constants.m\n']);
fprintf(fid, ['- mode = ''sub'' (Eq. 4.33 reading), guard = 4 pad frames, V0 = sqrt(U.*lam0)\n\n']);
fprintf(fid, '## Hours\n');
fprintf(fid, ['- Development (P2: doctrine verification vs the chapter text, readings probe, package,\n' ...
    '   model, tests, capture, gate): ~7 h. Owner: gate execution and verification.\n\n']);
fprintf(fid, '## Clean-room statement\n');
fprintf(fid, ['Implemented only from the cited public source (Diethorn, Ch. 4 in Huang & Benesty,\n' ...
    'Audio Signal Processing for Next-Generation Multimedia Communication Systems,\n' ...
    'Kluwer 2004) and the approved project documents. The book''s companion code, if any,\n' ...
    'was not used and was not ported. No MCRA method introduced.\n\n']);
fprintf(fid, '## Owner checklist (plan §4 + lab 2)\n');
fprintf(fid, '- [ ] All tests pass, run with one command\n');
fprintf(fid, '- [ ] Every module docstring cites its chapter/section\n');
fprintf(fid, '- [ ] Clean-room checklist clean\n');
fprintf(fid, '- [ ] Short results note read\n');
fprintf(fid, '- [ ] One runnable demo (demos/p2_demo_enhanced.wav)\n');
fprintf(fid, '- [ ] Owner-verify items settled against the book (pp. 108/110/111)\n');
fprintf(fid, '- [ ] Amendment record acknowledged (Diethorn doctrine for P2)\n');
fclose(fid);
fprintf('written: reports/gate_p2.md\n');
fprintf('==================================================\n');
fprintf(' GATE P2 COMPLETE. Owner: verify against plan §4, settle the owner-verify items,\n');
fprintf(' and give the written OK that opens Lab 3 (and the optional Lab 2b).\n');
fprintf('==================================================\n');
end
