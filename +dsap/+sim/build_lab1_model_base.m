function build_lab1_model_base(overwrite)
%DSAP.SIM.BUILD_LAB1_MODEL_BASE Variant B builder: base Simulink only.
%
% DSAP.SIM.BUILD_LAB1_MODEL_BASE() builds models/lab1_sys.slx WITHOUT the
% DSP System Toolbox: the framing (SS2.5.3), the DFT (Eq. 2.65) and the
% overlap-add synthesis (Eq. 2.83-2.87) run as MATLAB Function blocks
% instead of the native Buffer/FFT/IFFT/Unbuffer blocks of Variant A.
% Called by DSAP.SIM.BUILD_LAB1_MODEL (the dispatcher); call that one
% instead - it auto-selects the variant from the license.
%
% Chain (identical quantities to Variant A and to the dsap package):
%
%   x -> stft_frame (sliding window + frame id) -> frame_fft -> |.|^2/U -> P
%        |                                              |
%        |                                              +-> Sum(E) -> E>T -> vad_decision
%        |                                                                  |
%        +-> Scope                                          P,vad -> noise_rec (Eq. 9.26)
%        frame id -> ola_synth(Y, frId) -> y -> Scope / To Workspace
%
% The frame logic (frId) replaces frame-based signals: every block runs at
% the sample rate, and state updates happen only when frId changes (once
% per R samples). The logged shapes and the frame alignment (model frame m
% = package frame m + L/R) are identical to Variant A, so
% DSAP.SIM.CAPTURE_LAB1_FIGS verifies both variants with the same checks.
% Prints one OK/FAIL/WARN line per block parameter and connection.
% Cites: Loizou 2nd ed., SS2.5.3, Eq. 2.65, Eq. 2.83-2.87, SS9.1, Eq. 9.26.

if nargin < 1, overwrite = false; end

here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));              % ...\dsap\+dsap\+sim -> repo
mdl  = 'lab1_sys';
mdir = fullfile(root, 'models');
mdlfile = fullfile(mdir, [mdl '.slx']);

if exist(mdlfile, 'file') > 0 && ~overwrite
    error('dsap:sim:exists', ...
        '%s already exists. Call DSAP.SIM.BUILD_LAB1_MODEL(TRUE) to replace it.', mdlfile);
end
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist(mdlfile, 'file') > 0 && overwrite
    delete(mdlfile);                            % replaced on explicit request
end
if ~exist(mdir, 'dir'), mkdir(mdir); end

new_system(mdl);
open_system(mdl);
nOK = 0; nFAIL = 0; nWARN = 0; nLINES = 0;

% ---------------------------------------------------------------- blocks
GAIN  = {'simulink/Math Operations/Gain'};
TOWS  = {'simulink/Sinks/To Workspace'};

% {name, {library candidates}, position, required params, optional params}
% (rows of a N x 5 cell: the semicolon separates rows; do NOT wrap each
% row in braces or the cell becomes N x 1 of cells.)
spec = { ...
 'x_in',   {'simulink/Sources/From Workspace'}, [ 30  95], ...
              {'VariableName','x_ts', 'SampleTime','1/fs'}, ...
              {'FormOutputAfterFinalValue','Holding final value'}; ...
 'winC',   {'simulink/Sources/Constant'},       [ 30  20], {'Value','win'}, {}; ...
 'RC',     {'simulink/Sources/Constant'},       [ 30 170], {'Value','R'}, {}; ...
 'stft',   {'simulink/User-Defined Functions/MATLAB Function'}, [140  90], {}, {}; ...
 'ffft',   {'simulink/User-Defined Functions/MATLAB Function'}, [280  90], {}, {}; ...
 'absY',   {'simulink/Math Operations/Math Function'}, [400  90], {'Operator','magnitude^2'}, {}; ...
 'normU',  GAIN,       [580 170], {'Gain','1/U', 'Multiplication','Element-wise(K.*u)'}, {}; ...
 'frameE', {'simulink/Math Operations/Sum'},   [720 175], {'Inputs','+'}, ...
                                        {'CollapseMode','All dimensions'}; ...
 'TC',     {'simulink/Sources/Constant'},       [720  40], {'Value','T'}, {}; ...
 'gtT',    {'simulink/Logic and Bit Operations/Relational Operator'}, ...
                                        [830 120], {'Operator','>'}, {}; ...
 'HC',     {'simulink/Sources/Constant'},       [830  30], {'Value','H'}, {}; ...
 'vadd',   {'simulink/User-Defined Functions/MATLAB Function'}, [950 110], {}, {}; ...
 'alphaC', {'simulink/Sources/Constant'},       [990 330], {'Value','alpha'}, {}; ...
 'lam0C',  {'simulink/Sources/Constant'},       [990 270], {'Value','lam0'}, {}; ...
 'nois',   {'simulink/User-Defined Functions/MATLAB Function'}, [1100 240], {}, {}; ...
 'ola',    {'simulink/User-Defined Functions/MATLAB Function'}, [1250  90], {}, {}; ...
 'scopeXY',  {'simulink/Sinks/Scope'},          [1430  90], {'NumInputPorts','2'}, {}; ...
 'scopeVAD', {'simulink/Sinks/Scope'},          [1430 170], {}, {}; ...
 'twP',    TOWS,       [720 350], {'VariableName','Pmodel', 'SaveFormat','Array', ...
                                    'SampleTime','1/125'}, {}; ...
 'twE',    TOWS,       [720 240], {'VariableName','Emodel', 'SaveFormat','Array', ...
                                    'SampleTime','1/125'}, {}; ...
 'twV',    TOWS,       [1100 150], {'VariableName','vadModel', 'SaveFormat','Array', ...
                                    'SampleTime','1/125'}, {}; ...
 'twL',    TOWS,       [1400 260], {'VariableName','lamModel', 'SaveFormat','Array', ...
                                    'SampleTime','1/125'}, {}; ...
 'twY',    TOWS,       [1250 170], {'VariableName','ymodel', 'SaveFormat','Array', ...
                                    'SampleTime','-1'}, {} ...
};

for b = 1:size(spec, 1)
    nm    = spec{b, 1};
    cands = spec{b, 2};
    pos   = spec{b, 3};
    req   = spec{b, 4};
    opt   = spec{b, 5};
    added = false;
    for c = 1:numel(cands)
        try
            add_block(cands{c}, [mdl '/' nm], 'MakeNameUnique', 'off', ...
                      'Position', [pos(1), pos(2), pos(1)+60, pos(2)+42]);
            added = true;
            fprintf('OK   %s  (%s)\n', nm, cands{c});
            break;
        catch me
            if c == numel(cands)
                fprintf('FAIL %s: no library candidate worked: %s\n', nm, me.message);
            end
        end
    end
    if ~added
        nFAIL = nFAIL + 1; continue;
    end
    nOK = nOK + 1;
    [f1, w1] = trySetParams(mdl, nm, req, true);
    [f2, w2] = trySetParams(mdl, nm, opt, false);
    nFAIL = nFAIL + f1 + f2;  nWARN = nWARN + w1 + w2;
end

% -------------------------------------------- MATLAB Function block scripts
stftCode = strjoin({
 'function [yw, frId] = stft_frame(x, win, R)'
 '%#codegen'
 '% Streaming framing + windowing (Loizou 2nd ed., SS2.5.3, Eq. 2.64):'
 '% keeps the last L samples in a sliding buffer and publishes the'
 '% windowed frame yw = win .* buf; a new frame completes every R'
 '% input samples, and frId counts the completed frames. Downstream'
 '% state updates only when frId changes (Variant B of the lab: the'
 '% native variant uses the DSP System Toolbox Buffer block instead).'
 'persistent buf cnt id'
 'if isempty(buf)'
 '    buf = zeros(numel(win), 1);'
 '    cnt = 0; id = 0;'
 'end'
 'buf = [buf(2:end); double(x)];'
 'cnt = cnt + 1;'
 'if id == 0'
 '    if cnt >= numel(win)      % first frame completes after L samples'
 '        id = 1; cnt = 0;'
 '    end'
 'elseif cnt >= R               % then one new frame every R samples'
 '    id = id + 1; cnt = 0;'
 'end'
 'yw = buf .* win;              % held between frame completions'
 'frId = id;'}, newline);

fftCode = strjoin({
 'function Y = frame_fft(yw, frId)'
 '%#codegen'
 '% Frame-wise DFT (Eq. 2.65, N = L): recomputes only when a new frame'
 '% is published (frId changes). Variant B of the lab: the native'
 '% variant uses the DSP System Toolbox FFT block instead.'
 'persistent Yh lastId'
 'if isempty(Yh)'
 '    Yh = zeros(numel(yw), 1); lastId = -1;'
 'end'
 'if frId ~= lastId'
 '    Yh = fft(yw);'
 '    lastId = frId;'
 'end'
 'Y = Yh;'}, newline);

vadCode = strjoin({
 'function f = vad_decision(flag, frId, H)'
 '%#codegen'
 '% Real-time VAD decision (Loizou 2nd ed., SS9.1), frame-gated: ONSET'
 '% is immediate on the raw thresholded flag (SS9.1: a false trigger'
 '% during noise only delays the noise update - and the noise estimator'
 '% must never update on the first frame of a burst, which a purely'
 '% trailing median would miss); the RELEASE path uses a trailing'
 '% 3-point median (base MATLAB: sort, no toolbox) plus the hangover:'
 '% release after H consecutive speech-absent frames. Updates once per'
 '% published frame (Variant B of the lab).'
 'persistent buf zcnt lastId fdec'
 'if isempty(buf)'
 '    buf = zeros(3, 1); zcnt = 0; lastId = 0; fdec = 0;'
 'end'
 'if frId ~= lastId'
 '    lastId = frId;'
 '    if double(flag) > 0.5'
 '        fdec = 1; zcnt = 0;             % onset: immediate (SS9.1)'
 '        buf = [buf(2:3); 1];'
 '    else'
 '        buf = [buf(2:3); 0];'
 '        s = sort(buf);'
 '        if s(2) > 0.5                   % trailing median still says speech'
 '            fdec = 1; zcnt = 0;'
 '        else'
 '            zcnt = zcnt + 1;'
 '            if zcnt >= H'
 '                fdec = 0;               % release: median + hangover'
 '            end'
 '        end'
 '    end'
 'end'
 'f = fdec;'}, newline);

noiseCode = strjoin({
 'function lam = noise_rec(P, vadFlag, frId, alpha, lam0)'
 '%#codegen'
 '% VAD-gated recursive noise PSD estimate (Eq. 9.26), frame-gated:'
 '% updates ONLY in speech-absent frames (SS9.1); frozen during speech.'
 '% Frame 1 is pinned to the design-time init lam0 (package parity),'
 '% then lam = alpha*lam + (1-alpha)*P per speech-absent frame.'
 'persistent lamm lastId first'
 'if isempty(lamm)'
 '    lamm = lam0; lastId = 0; first = true;'
 'end'
 'if frId ~= lastId'
 '    lastId = frId;'
 '    if first'
 '        first = false;       % frame 1: hold the init value (package parity)'
 '    elseif vadFlag < 0.5'
 '        lamm = alpha .* lamm + (1-alpha) .* P;'
 '    end'
 'end'
 'lam = lamm;'}, newline);

olaCode = strjoin({
 'function y = ola_synth(Y, frId)'
 '%#codegen'
 '% Streaming overlap-add synthesis (Loizou 2nd ed., SS2.5.4.2, Eq. 2.83-'
 '% 2.87): on each new frame, adds the inverse transform into a sliding'
 '% accumulator; every call emits one reconstructed sample (Variant B:'
 '% the native variant emits R samples per frame and Unbuffers them).'
 '% The pointwise window-sum normalization of Eq. 2.87 is applied by'
 '% dsap.sim.capture_lab1_figs, exactly as in dsap.stft.synthesize.'
 'persistent acc lastId'
 'if isempty(acc)'
 '    acc = zeros(numel(Y), 1); lastId = -1;'
 'end'
 'if frId ~= lastId'
 '    lastId = frId;'
 '    acc = acc + real(ifft(Y));'
 'end'
 'y = acc(1);'
 'acc = [acc(2:end); 0];'}, newline);

mfb = {'stft', stftCode; 'ffft', fftCode; 'vadd', vadCode; ...
       'nois', noiseCode; 'ola', olaCode};
S = sfroot;
for c = 1:size(mfb, 1)
    try
        ch = find(S, '-isa', 'Stateflow.EMChart', 'Path', [mdl '/' mfb{c,1}]);
        ch.Script = mfb{c,2};
        fprintf('OK   %s: MATLAB Function script installed\n', mfb{c,1});
    catch me
        fprintf('FAIL %s: could not install MATLAB Function script: %s\n', ...
            mfb{c,1}, me.message);
        nFAIL = nFAIL + 1;
    end
end

% ---------------------------------------------------------------- wiring
lines = { ...
 'x_in/1',   'stft/1'; ...
 'winC/1',   'stft/2'; ...
 'RC/1',     'stft/3'; ...
 'stft/1',   'ffft/1'; ...
 'stft/2',   'ffft/2'; ...
 'ffft/1',   'absY/1'; ...
 'absY/1',   'normU/1'; ...
 'normU/1',  'frameE/1'; ...
 'normU/1',  'twP/1'; ...
 'normU/1',  'nois/1'; ...
 'frameE/1', 'gtT/1'; ...
 'frameE/1', 'twE/1'; ...
 'TC/1',     'gtT/2'; ...
 'gtT/1',    'vadd/1'; ...
 'stft/2',   'vadd/2'; ...
 'HC/1',     'vadd/3'; ...
 'vadd/1',   'nois/2'; ...
 'stft/2',   'nois/3'; ...
 'alphaC/1', 'nois/4'; ...
 'lam0C/1',  'nois/5'; ...
 'vadd/1',   'scopeVAD/1'; ...
 'vadd/1',   'twV/1'; ...
 'nois/1',   'twL/1'; ...
 'ffft/1',   'ola/1'; ...
 'stft/2',   'ola/2'; ...
 'ola/1',    'scopeXY/2'; ...
 'x_in/1',   'scopeXY/1'; ...
 'ola/1',    'twY/1' ...
};

for w = 1:size(lines, 1)
    try
        add_line(mdl, lines{w,1}, lines{w,2}, 'autorouting', 'on');
        nLINES = nLINES + 1;
    catch me
        fprintf('FAIL line %s -> %s: %s\n', lines{w,1}, lines{w,2}, me.message);
        nFAIL = nFAIL + 1;
    end
end
fprintf('OK   %d connections\n', nLINES);

% ------------------------------------------------------------ model setup
pre = ['addpath(genpath(fileparts(fileparts(get_param(gcs,''FileName''))))); ' ...
       'dsap.sim.lab1_constants();'];
try
    set_param(mdl, 'StopTime', 'Tstop', 'SolverType', 'Fixed-step', ...
              'Solver', 'FixedStepDiscrete', 'PreloadFcn', pre);
    fprintf(['OK   model config: fixed-step discrete, StopTime=Tstop, ' ...
             'PreloadFcn=self-path+constants\n']);
catch me
    fprintf('FAIL model config: %s\n', me.message);
    nFAIL = nFAIL + 1;
end

save_system(mdl, mdlfile);
fprintf('\nModel saved (Variant B): %s\n', mdlfile);
fprintf('Blocks OK: %d | FAIL: %d | WARN: %d\n', nOK, nFAIL, nWARN);
if nFAIL == 0
    fprintf(['Next: open the model (its PreloadFcn loads the constants), then run\n' ...
             '      dsap.sim.capture_lab1_figs for the figures and the cross-check report\n']);
else
    fprintf(['There are FAIL lines above: review this whole console log\n' ...
             '(each FAIL names the block/parameter to fix) and do NOT run the\n' ...
             'model yet.\n']);
end
end

% ------------------------------------------------------------------ helpers
function [nfail, nwarn] = trySetParams(mdl, nm, pairs, required)
%TRYSETPARAMS Set name/value pairs; on failure try known aliases.
nfail = 0; nwarn = 0;
p = 1;
while p < numel(pairs)
    key = pairs{p}; val = pairs{p+1}; p = p + 2;
    ok = false;
    msg = '';
    cands = paramAliases(key);
    for c = 1:numel(cands)
        try
            set_param([mdl '/' nm], cands{c}, val);
            ok = true; break;
        catch me
            msg = me.message;
        end
    end
    if ~ok
        if required
            fprintf('FAIL %s: param %s = %s -> %s\n', nm, key, val, msg);
            nfail = nfail + 1;
        else
            fprintf('WARN %s: param %s not set -> %s (dialog default kept)\n', ...
                nm, key, msg);
            nwarn = nwarn + 1;
        end
    end
end
end

function cands = paramAliases(key)
%PARAMALIASES Known alternative dialog parameter names (per release).
switch key
    case 'Value',         cands = {'Value', 'ConstantValue'};
    case 'NumInputPorts', cands = {'NumInputPorts', 'NInputs'};
    case 'SaveFormat',    cands = {'SaveFormat', 'SaveFormatMode'};
    case 'SampleTime',    cands = {'SampleTime', 'SampTime'};
    case 'FormOutputAfterFinalValue', ...
                          cands = {'OutputAfterFinalValue', 'FormOutputAfterFinalValue', 'OutFinalTime'};
    case 'CollapseMode',  cands = {'CollapseMode', 'SumAll'};
    otherwise,            cands = {key};
end
end
