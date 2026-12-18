function capture_lab1_figs(outdir)
%DSAP.SIM.CAPTURE_LAB1_FIGS Run lab1_sys, export the lab figures, cross-check.
%
% DSAP.SIM.CAPTURE_LAB1_FIGS(OUTDIR) runs the lab 1 Simulink model
% (models/lab1_sys.slx - Variant A 'native' or Variant B 'base', detected
% automatically from the logged shapes), exports the five automatic lab
% figures to OUTDIR (default: the lab HTML edition figure folder) and
% verifies the model against the dsap MATLAB package - the model and the
% package implement the same equations (SS2.5.3, Eq. 2.83-2.87, SS9.1,
% Eq. 9.26), so every run-time quantity must match its offline reference:
%
%   1. periodograms P and frame energies E: identical on aligned frames
%      (model frame m = package frame m + L/R; the package pads L zeros)
%   2. VAD: recall on true speech frames = 1 (hard: the noise estimator
%      must never update during speech) and agreement with the offline
%      pipeline >= 0.95 (boundary frames may differ: the model median is
%      causal/trailing, the package median is centered - lab Question)
%   3. noise PSD: frozen during speech; broadband level of the last 21
%      frames within +/-0.5 dB of the true sigma^2 (Eq. 9.26)
%   4. identity: the OLA output, normalized by the actual pointwise
%      window-sum (Eq. 2.87), reconstructs x and the package
%      dsap.stft.synthesize output to < 1e-10 over the emitted span
%      (the last L-R samples never finish draining - tail effect of the
%      real-time pipeline, lab Question)
%
% Writes reports/lab1_sim_check.md and prints a PASS/FAIL summary. The
% remaining lab figures (block dialogs, Library Browser, MATLAB Function
% code windows, live Scope views) are manual captures: the lab's Appendix
% B shot list says exactly what to shoot.
% Cites: Loizou 2nd ed., SS2.5.3, Eq. 2.83-2.87, SS9.1, Eq. 9.26.

if nargin < 1
    outdir = fullfile(pwd, 'docs', 'html', 'figs');
end
sig2 = 0.1^2;                                  % true noise PSD of the test signal

here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));             % ...\dsap\+dsap\+sim -> repo
mdl  = 'lab1_sys';
mdlfile = fullfile(root, 'models', [mdl '.slx']);
if exist(mdlfile, 'file') == 0
    error('dsap:sim:nobuild', ...
        ['%s not found. Run DSAP.SIM.BUILD_LAB1_MODEL first (lab 1, SS2).'], mdlfile);
end
if ~exist(outdir, 'dir'), mkdir(outdir); end

fprintf('=== LAB 1 SIM: constants, simulation, figures, cross-checks ===\n');
dsap.sim.lab1_constants();                     % design constants + references
open_system(mdlfile);                          % PreloadFcn also loads constants
out = sim(mdl);                                 % StopTime = Tstop (exact 3 s)

% ----------------------------------------------------- variant + retrieval
% Variant A (native): frame-based logs, one column per frame; output is
% logged as 128-sample chunks (olaRaw). Variant B (base): sample-based
% logs decimated to 125 Hz (or full-rate), output as one long stream
% (ymodel). Detect from what exists and from the shapes.
cfg    = evalin('base', 'cfg');
L = cfg.L; R = cfg.R; fs = cfg.fs; win = cfg.win(:);
haveYmodel = false;
try
    ylog = col(getval(out, 'ymodel'));
    haveYmodel = true;
    variant = 'B (base Simulink)';
catch
    yr = col(toFrames(getval(out, 'olaRaw'), R));
    variant = 'A (native DSP blocks)';
end
fprintf('Model variant detected: %s\n', variant);

off = L/R;                                      % model frame m = package frame m+off
if haveYmodel
    nF  = floor((numel(ylog) - L)/R) + 1;      % completed frames
    yst = ylog(L:end);                          % stream: position p at index L-1+p
else
    assert(mod(numel(yr), R) == 0, 'olaRaw length is not a multiple of R');
    % The Buffer with overlap V=L-R starts emitting at t=0: one all-zero
    % frame, then L/R-1 partial frames [zeros; leading x], then the first
    % full frame at t=L (hit off+1 = package frame off+1). The chain emits
    % one R-chunk per frame: chunks 1..off are the IC-era emissions (all
    % zero - the partial content sits in the high taps of the accumulator)
    % and chunks off+1..end are the real OLA stream aligned with x.
    nF  = numel(yr) / R - off;                   % real frames
    assert(nF > 0, 'olaRaw shorter than the L/R initial-condition strip');
    yst = yr(off*R+1:end);                      % strip the IC zero lead
end
nEm = numel(yst);

% frame-aligned extraction of the per-frame logs (three possible shapes)
Pm   = frameLog(getval(out, 'Pmodel'),  L, R, nF, off, 512);
lamm = frameLog(getval(out, 'lamModel'), L, R, nF, off, 512);
Em   = col(frameLog(getval(out, 'Emodel'),   L, R, nF, off, 1));
vadm = col(frameLog(getval(out, 'vadModel'), L, R, nF, off, 1));

x      = evalin('base', 'x');
truth  = evalin('base', 'truth');
P      = evalin('base', 'P');
Eref   = evalin('base', 'E_ref');
vadRef = evalin('base', 'vadRef');
yRef   = evalin('base', 'yRef');
Tcal   = evalin('base', 'T');

assert(numel(Eref) >= nF + off, 'package reference shorter than model frames');
t_m  = ((0:nF-1)' * R + L/2) / fs;              % model frame center times (s)
truthm = truth(off+1:off+nF);                   % true labels on model frames

% ------------------------------------------------------------- cross-checks
C = struct('name', {}, 'value', {}, 'pass', {}, 'crit', {});

% 1. periodograms and frame energies identical on aligned frames
dP = max(abs(Pm - P(:, off+1:off+nF)), [], 'all');
dE = max(abs(Em - Eref(off+1:off+nF)));
C(end+1) = chk('P model vs package (aligned frames), max abs diff', dP, dP < 1e-8, '< 1e-8');
C(end+1) = chk('E model vs package (aligned frames), max abs diff', dE, dE < 1e-8, '< 1e-8');

% 2. VAD: recall on true speech frames is 1; agreement with offline >= 0.95
recall = mean(vadm(truthm == 1));
agree  = mean(vadm == vadRef(off+1:off+nF));
C(end+1) = chk('VAD recall on true speech frames', recall, recall == 1, '= 1');
C(end+1) = chk('VAD agreement vs offline pipeline', agree, agree >= 0.95, '>= 0.95');

% 3. noise PSD: frozen during speech; broadband within +/-0.5 dB
sp2 = vadm(2:end) == 1 & vadm(1:end-1) == 1;    % consecutive speech frames
idx = find(sp2) + 1;
if isempty(idx)
    dFreeze = 0;
else
    dFreeze = max(abs(lamm(:, idx) - lamm(:, idx-1)), [], 'all');
end
broad = 10*log10(mean(lamm(:, end-20:end), 'all') / sig2);
C(end+1) = chk('noise PSD frozen during speech, max abs diff', dFreeze, dFreeze == 0, '= 0');
C(end+1) = chk('noise PSD broadband, last 21 frames (dB re sigma^2)', broad, abs(broad) <= 0.5, '|dB| <= 0.5');

% 4. identity: OLA output normalized by the actual window-sum (Eq. 2.87)
assert(nEm <= nF*R + R, 'emitted stream longer than nF*R');
% Variant A's Buffer starts emitting at t=0: after one all-zero frame it
% outputs L/R-1 partial frames [zeros; leading x] until the first full
% frame at t=L. Those partial frames carry exactly the pad content, so
% the accumulated stream has FULL window coverage from sample 1 (the
% real-time equivalent of the package's L-zero front pad) - the window
% sum must include the L/R-1 virtual frames f <= 0. Variant B logs the
% raw stream with no pad, so its sum starts at f = 1.
f0 = 1;
if ~haveYmodel
    f0 = 2 - L/R;                   % virtual pad frames (variant A)
end
wsum = zeros(nEm, 1);
for f = f0:nF
    i0 = (f-1)*R;
    j = max(i0+1, 1) : min(i0+L, nEm);
    if isempty(j), continue; end
    wsum(j) = wsum(j) + win(j - i0);
end
% as in dsap.stft.synthesize: normalize only where the window-sum is
% nonzero (the emitted tail beyond the last frame is only partially
% covered - the last L-R samples stay inside the accumulator - Q4)
valid  = wsum > eps;
ymodel = zeros(nEm, 1);
ymodel(valid) = yst(valid) ./ wsum(valid);
errX = max(abs(x(valid) - ymodel(valid)));
errP = max(abs(yRef(valid) - ymodel(valid)));
C(end+1) = chk('identity vs x, max abs error', errX, errX < 1e-10, '< 1e-10');
C(end+1) = chk('identity vs dsap.stft.synthesize, max abs error', errP, errP < 1e-10, '< 1e-10');

% leave the model outputs inspectable in the base workspace for the lab
% questions (Q3 needs vadModel, Q4 ymodel, Q5 lamModel)
assignin('base', 'vadModel', vadm);
assignin('base', 'Emodel',   Em);
assignin('base', 'lamModel', lamm);
assignin('base', 'ymodel',   ymodel);

% ------------------------------------------------------------------ figures
fSpect = fullfile(outdir, 'dsap1_fig10_spectrogram.png');
fVAD   = fullfile(outdir, 'dsap1_fig11_vad.png');
fNoise = fullfile(outdir, 'dsap1_fig12_noise.png');
fIdent = fullfile(outdir, 'dsap1_fig13_identity.png');
fModel = fullfile(outdir, 'dsap1_fig06_model.png');

set(groot, 'defaultFigureVisible', 'off');      % offscreen, as the gate demo

% Figure: spectrogram of the model periodograms (Eq. 2.90)
figure('Position', [50 50 900 420]);
nf2 = floor(size(Pm,1)/2);
imagesc(t_m.', (0:nf2).' * fs / size(Pm,1), ...
        20*log10(abs(Pm(1:nf2+1,:)) + 1e-12));
axis xy; colormap(turbo); colorbar;
xlabel('Time (s)'); ylabel('Frequency (Hz)');
title('Model spectrogram: normalized periodogram P = |Y|^2/U (dB)');
exportgraphics(gcf, fSpect, 'Resolution', 150);

% Figure: VAD feature, threshold, decision, truth
figure('Position', [50 50 900 480]);
subplot(2,1,1);
plot(t_m, 10*log10(Em), 'k-', 'LineWidth', 0.8); hold on;
yl = ylim;
for s = 1:numel(t_m)-1
    if truthm(s) == 1
        patch([t_m(s) t_m(s+1) t_m(s+1) t_m(s)], ...
              [yl(1) yl(1) yl(2) yl(2)], [1 0.9 0.75], ...
              'EdgeColor', 'none', 'FaceAlpha', 0.35);
    end
end
yline(10*log10(Tcal), 'r--', 'T = mu + z*sigma (SS9.1)', 'LineWidth', 1.2);
ylabel('Frame energy (dB)'); grid on;
title('Frame energy, calibrated threshold, true speech (shaded)');
subplot(2,1,2);
stairs(t_m, vadm, 'b-', 'LineWidth', 1.2); hold on;
stairs(t_m, truthm, 'r--', 'LineWidth', 1.0);
xlabel('Time (s)'); ylabel('VAD decision'); ylim([-0.1 1.3]); grid on;
legend('model VAD (real-time)', 'true labels', 'Location', 'east');
exportgraphics(gcf, fVAD, 'Resolution', 150);

% Figure: broadband evolution of the noise PSD estimate
figure('Position', [50 50 900 360]);
hLine = plot(t_m, 10*log10(mean(lamm,1).' / sig2), 'b-', 'LineWidth', 1.2); hold on;
yline(0, 'k--', 'true level: sigma^2');
for s = 1:numel(t_m)-1
    if truthm(s) == 1
        patch([t_m(s) t_m(s+1) t_m(s+1) t_m(s)], [-5 -5 5 5], ...
              [1 0.9 0.75], 'EdgeColor', 'none', 'FaceAlpha', 0.35);
    end
end
uistack(hLine, 'top');
xlabel('Time (s)'); ylabel('Broadband noise PSD (dB re sigma^2)');
ylim([-5 5]); grid on;
title('Eq. 9.26 noise estimate: frozen during speech (shaded)');
exportgraphics(gcf, fNoise, 'Resolution', 150);

% Figure: identity reconstruction
figure('Position', [50 50 900 480]);
subplot(2,1,1);
nZ = min(4000, nEm);
plot((0:nZ-1)/fs, x(1:nZ), 'k-', 'LineWidth', 0.8); hold on;
plot((0:nZ-1)/fs, ymodel(1:nZ), 'r--', 'LineWidth', 0.8);
legend('x (input)', 'model OLA output (window-sum normalized)');
xlabel('Time (s)'); grid on;
title('Identity chain: first 250 ms');
subplot(2,1,2);
tAll = (0:nEm-1)/fs;
semilogy(tAll(valid), abs(x(valid) - ymodel(valid)) + 1e-20, 'b-');
xlabel('Time (s)'); ylabel('|x - y|'); grid on;
title('Reconstruction error over the emitted span (valid window-sum positions)');
exportgraphics(gcf, fIdent, 'Resolution', 150);
close all;
set(groot, 'defaultFigureVisible', 'on');

% Figure: model canvas
okCanvas = false;
try
    print('-s', mdl, '-dpng', '-r150', fModel);
    okCanvas = true;
catch
    try
        print(['-s' mdl], '-dpng', '-r150', fModel);
        okCanvas = true;
    catch me
        fprintf(['WARN model canvas not exported (%s). Capture it manually: ' ...
                 'select the model window -> File > Print to File, or Win+Shift+S ' ...
                 '(lab Appendix B shot list).\n'], me.message);
    end
end

% ------------------------------------------------------------------ report
rep = fullfile(root, 'reports', 'lab1_sim_check.md');
fid = fopen(rep, 'w');
fprintf(fid, '# Lab 1 - Simulink model cross-check (lab1_sys vs dsap package)\n\n');
fprintf(fid, 'Model variant: %s.\n\n', variant);
fprintf(fid, 'Model frames: %d (package frames: %d; model frame m = package frame m+%d). ', ...
    nF, size(P,2), off);
fprintf(fid, ['Emitted OLA span: %d of %d samples - the final L-R=%d samples stay ' ...
    'inside the accumulator when the file ends (real-time tail effect).\n\n'], nEm, numel(x), L-R);
fprintf(fid, '| # | Check | Value | Criterion | Result |\n');
fprintf(fid, '|---|-------|-------|-----------|--------|\n');
for k = 1:numel(C)
    fprintf(fid, '| %d | %s | %.4g | %s | %s |\n', k, C(k).name, C(k).value, ...
        C(k).crit, tfstr(C(k).pass));
end
fprintf(fid, ['\nNotes: (1) Variant A starts the recursion from lam0 and updates from\n' ...
    'frame 1, while the package and Variant B pin frame 1 to the init value\n' ...
    '(lam0 = design-time mean of the first %d periodograms);\n' ...
    '(2) the model VAD median is causal (trailing 3-point), the package median\n' ...
    'is centered - expect 1-2 frame disagreements at segment boundaries;\n' ...
    '(3) identity is computed where the window-sum is nonzero.\n' ...
    '   (Variant A note) the Buffer emits one zero frame plus L/R-1 partial\n' ...
    '   frames [zeros; leading x] before the first full frame - the real-time\n' ...
    '   equivalent of the package front pad - so the OLA reconstructs x from\n' ...
    '   the very first sample; the emitted tail is only partially covered (the\n' ...
    '   last L-R samples stay inside the accumulator - Q4).\n\n'], ...
    cfg.noiseInit);
fprintf(fid, ['Figures written to %s:\n' ...
    '- dsap1_fig06_model.png (auto, if exported) - complete model canvas\n' ...
    '- dsap1_fig10_spectrogram.png (auto) - spectrogram of P\n' ...
    '- dsap1_fig11_vad.png (auto) - energy, threshold, decision, truth\n' ...
    '- dsap1_fig12_noise.png (auto) - Eq. 9.26 estimate evolution\n' ...
    '- dsap1_fig13_identity.png (auto) - identity reconstruction\n' ...
    'Manual captures (dialogs, Library Browser, code windows, live scopes):\n' ...
    'see the lab Appendix B shot list.\n'], outdir);
fclose(fid);

nPass = sum([C.pass]);
fprintf('\n=== LAB 1 SIM CHECK: %d/%d PASS | variant: %s | report: %s ===\n', ...
    nPass, numel(C), variant, rep);
for k = 1:numel(C)
    if ~C(k).pass
        fprintf('FAIL %s -> %.4g (criterion %s)\n', C(k).name, C(k).value, C(k).crit);
    end
end
fprintf('Figures written to: %s\n', outdir);
fprintf(['Note: the simulation also writes lab1_sys.slxc and a slprj folder (the compilation\n' ...
    'cache of the MATLAB Function blocks) next to the model or in the current folder.\n' ...
    'They are regenerable derived files - never the model itself - and are gitignored.\n' ...
    'Open only models\\lab1_sys.slx (the .slxc namesake opens a cache-content dialog).\n']);
if nPass < numel(C)
    fprintf('Review the console output above for diagnosis.\n');
end
end

% ------------------------------------------------------------------ helpers
function v = getval(out, name)
try
    v = out.(name);
catch
    v = evalin('base', name);
end
end

function F = frameLog(V, L, R, nF, off, rowsPerFrame)
%FRAMELOG Normalize a per-frame log to (rowsPerFrame x nF) columns=frames.
% Handles the shapes the two variants produce:
%  - To Workspace 'Array' stores vector signals 3-D, time along dim 3,
%    and scalars either as a column or 3-D: normalized first.
%  - one column per frame already (nF hits: Variant A frame-based log)
%  - sampled at 125 Hz including the pre-frame lead (nF+off hits)
%  - full-rate log (W hits: subsample at the frame completion instants)
V = asMatrix(V, rowsPerFrame);
nc = size(V, 2);
if nc == nF
    F = V;
elseif nc == nF + off
    F = V(:, off+1:end);
elseif nc > 4*nF                                   % full-rate sample log
    idx = L + R*(0:nF-1);                          % completion instants (samples)
    F = V(:, idx);
else
    error('dsap:sim:logshape', ...
        'Log has %d columns (expected nF=%d, nF+off=%d, or full-rate).', ...
        nc, nF, nF+off);
end
end

function Y = asMatrix(V, nRows)
%ASMATRIX Normalize a log variable to (nRows x hits): 3-D Array-format logs
% come as [rows 1 hits] and scalars as a column [hits 1] or [1 1 hits].
if ~ismatrix(V) && ndims(V) == 3
    Y = reshape(V, size(V,1), size(V,3));          % [rows x hits]
elseif ismatrix(V) && size(V,1) ~= nRows && size(V,2) == nRows
    Y = V.';                                       % rows = nRows
else
    Y = V;
end
end

function Y = toFrames(V, nRows)
%TOFRAMES Orient a log so frames are columns (nRows x nHits); 3-D
% Array-format logs come as [rows 1 hits].
if ~ismatrix(V) && ndims(V) == 3
    Y = reshape(V, size(V,1), size(V,3));
    return
end
if ismatrix(V) && size(V,1) == nRows
    Y = V;
elseif ismatrix(V) && size(V,2) == nRows
    Y = V.';
elseif isvector(V) && mod(numel(V), nRows) == 0
    Y = reshape(V, nRows, []);
else
    error('dsap:sim:shape', ...
        'Variable has unexpected shape %dx%d (expected frames of %d rows).', ...
        size(V,1), size(V,2), nRows);
end
end

function v = col(V)
v = V(:);
end

function c = chk(name, value, pass, crit)
c = struct('name', name, 'value', value, 'pass', pass, 'crit', crit);
end

function s = tfstr(p)
if p, s = 'PASS'; else, s = 'FAIL'; end
end
