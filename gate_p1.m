function gate_p1()
%GATE_P1 P1 phase gate: one command (project plan §4).
%
% GATE_P1() runs, in order:
%   1. ver output: MATLAB + Signal Processing Toolbox (settles the
%      license open item in one paste-back of the log),
%   2. the full test harness (tests/run_all_tests.m),
%   3. the lab demo on the seeded signal: identity chain, spectrogram,
%      VAD decisions, noise PSD estimate (writes demos/*.wav, demos/*.png),
%   4. the front-end validation grid (writes reports/frontend_validation.md),
%   5. the gate note (reports/gate_p1.md).
%
% The owner verifies the output against the project plan §4 checklist
% and gives the written OK that opens P2.

root = fileparts(mfilename('fullpath'));
addpath(root);
addpath(fullfile(root, 'tests'));
if ~exist(fullfile(root, 'demos'), 'dir'), mkdir(fullfile(root, 'demos')); end
if ~exist(fullfile(root, 'reports'), 'dir'), mkdir(fullfile(root, 'reports')); end

fprintf('==================================================\n');
fprintf(' DSAP Speech Enhancement - GATE P1 (chain skeleton)\n');
fprintf(' %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('==================================================\n\n');

% --- 1. environment / license item -----------------------------------
v = ver('matlab');
fprintf('MATLAB: %s (%s)\n', v(1).Version, v(1).Release);
s = ver('signal');
if isempty(s)
    fprintf('WARNING: Signal Processing Toolbox NOT FOUND - P1 requires it.\n');
else
    fprintf('Signal Processing Toolbox: %s\n', s(1).Version);
end

% --- 2. test harness -------------------------------------------------
testsOk = true;
try
    run_all_tests();
catch me
    testsOk = false;
    fprintf('TESTS FAILED: %s\n', me.message);
end

% --- 3. lab demo on the seeded signal --------------------------------
fprintf('--- demo: identity chain, spectrogram, VAD, noise PSD ---\n');
[y, cfg, truth] = dsap.demo.make_test_signal();
[X, t] = dsap.stft.analyze(y, cfg);
yid = dsap.stft.synthesize(X, cfg, numel(y));
idErr = max(abs(y - yid));
fprintf('identity chain max abs error: %.2e (criterion < 1e-10)\n', idErr);

[vad, E] = dsap.vad.energy_vad(y, cfg);
P = abs(X).^2 / cfg.U;
Po = P(1:cfg.nfft/2+1, :);
lam = dsap.noiseest.vad_gated_recursive(Po, vad, cfg);
err_dB = 10*log10(mean(lam(:, end-20:end), 'all') / 0.01);
fprintf('noise PSD broadband error (last 21 frames): %.2f dB (criterion +/-0.5 dB)\n', err_dB);

dsap.io.write_wav(fullfile(root, 'demos', 'p1_demo_noisy.wav'), 0.5*y/max(abs(y)), cfg.fs);
dsap.io.write_wav(fullfile(root, 'demos', 'p1_identity.wav'), 0.5*yid/max(abs(yid)), cfg.fs);

f = (0:cfg.nfft/2)' * cfg.fs / cfg.nfft;
Sdb = 20*log10(abs(X(1:cfg.nfft/2+1, :)).^2 + 1e-12);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
imagesc(t.', f, Sdb); axis xy;
xlabel('Time (s)'); ylabel('Frequency (Hz)');
title('P1 demo: spectrogram of the test signal (Eq. 2.90)');
colorbar; exportgraphics(fg, fullfile(root, 'demos', 'p1_spectrogram.png'), 'Resolution', 150);
close(fg);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
plot(t, 10*log10(E/max(E)), 'b'); hold on;
plot(t, vad, 'r', 'LineWidth', 1.2);
xlabel('Time (s)'); legend('frame energy (dB rel)', 'VAD', 'Location', 'southeast');
title('P1 demo: VAD decisions on the test signal (§9.1)');
exportgraphics(fg, fullfile(root, 'demos', 'p1_vad.png'), 'Resolution', 150);
close(fg);

fg = figure('Visible', 'off', 'Position', [100 100 900 420]);
plot(f, 10*log10(lam(:, end)), 'b'); hold on;
yline(10*log10(0.01), 'r--', '\sigma^2 = 0.01');
xlabel('Frequency (Hz)'); ylabel('PSD (dB)');
title('P1 demo: VAD-gated noise PSD estimate, last frame (Eq. 9.26)');
exportgraphics(fg, fullfile(root, 'demos', 'p1_noise_psd.png'), 'Resolution', 150);
close(fg);

fprintf('written: demos/p1_demo_noisy.wav, demos/p1_identity.wav, demos/p1_spectrogram.png, demos/p1_vad.png, demos/p1_noise_psd.png\n\n');

% --- 4. front-end validation grid -------------------------------------
T = dsap.demo.validate_frontend();

% --- 5. gate note ------------------------------------------------------
fid = fopen(fullfile(root, 'reports', 'gate_p1.md'), 'w');
fprintf(fid, '# Gate P1 report - chain skeleton\n\n');
fprintf(fid, '**Date:** %s\n', datestr(now, 'yyyy-mm-dd HH:MM'));
if testsOk, resStr = 'PASS'; else, resStr = 'FAIL'; end
fprintf(fid, '**Result:** tests %s; identity-chain error %.2e; noise-PSD broadband error %.2f dB.\n\n', ...
    resStr, idErr, err_dB);
fprintf(fid, '## What was built\n');
fprintf(fid, 'The common chain per Lab Assignment 1: +dsap.{+config,+io,+stft,+vad,+noiseest,+demo}, ');
fprintf(fid, 'tests/run_all_tests.m (6 unit tests), gate_p1.m. No estimators yet (P2+).\n\n');
fprintf(fid, '## What surprised us\n');
fprintf(fid, '- The periodogram must be energy-normalized (P = |Y|^2/U, U = sum w^2): ');
fprintf(fid, 'without it every noise-level acceptance criterion would carry a systematic ');
fprintf(fid, '+22.8 dB window-shape bias. Found in review, fixed in lab and code.\n');
fprintf(fid, '- The frozen-during-speech check must compare consecutive speech frames ');
fprintf(fid, '(idx pattern): a plain diff across all speech frames crosses the silence between ');
fprintf(fid, 'segments and reports false failures.\n');
fprintf(fid, '- With alpha = 0.9 the per-bin estimate fluctuates about +-1 dB; the acceptance ');
fprintf(fid, 'criterion is on the broadband mean, and that trade-off is Question 5 of the lab.\n\n');
fprintf(fid, '## Front-end validation\n');
fprintf(fid, 'See reports/frontend_validation.md (grid 256/512/1024 x 50%%/75%%). ');
fprintf(fid, 'Defaults locked unless the owner amends: 16 kHz / 512-point Hann periodic / 75%% overlap.\n\n');
fprintf(fid, '## Parameter proposals for owner approval\n');
fprintf(fid, '- VAD threshold z = 3 (Ch. 9.1), hangover = 2 frames\n');
fprintf(fid, '- noise estimator alpha = 0.9 (Eq. 9.26), init frames M = 10\n');
fprintf(fid, '- test seed rng(42)\n\n');
fprintf(fid, '## Hours\n');
fprintf(fid, '- Development (P1: plan, lab, review, implementation): ~8 h. Owner: gate execution and verification (this run).\n\n');
fprintf(fid, '## Clean-room statement\n');
fprintf(fid, 'Implemented only from the cited public source (Loizou, Speech Enhancement: Theory and Practice, ');
fprintf(fid, '2nd ed.: Eq. 2.64-2.65, 2.83-2.87, 2.90, §2.5.3, §9.1, Eq. 9.26) and the approved project documents. ');
fprintf(fid, 'The book''s companion MATLAB code was not used and was not ported.\n\n');
fprintf(fid, '## Owner checklist (plan §4)\n');
fprintf(fid, '- [ ] All tests pass, run with one command\n');
fprintf(fid, '- [ ] Every module docstring cites its book chapter/section\n');
fprintf(fid, '- [ ] Clean-room checklist clean\n');
fprintf(fid, '- [ ] Short results note read\n');
fprintf(fid, '- [ ] One runnable demo\n');
fprintf(fid, '- [ ] No new dependencies or scope changes\n');
fclose(fid);
fprintf('written: reports/gate_p1.md\n');
fprintf('==================================================\n');
fprintf(' GATE P1 COMPLETE. Owner: verify against plan §4 and give the written OK that opens P2.\n');
fprintf('==================================================\n');
end
