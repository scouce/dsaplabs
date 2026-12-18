function build_lab1_model_native(overwrite)
%DSAP.SIM.BUILD_LAB1_MODEL_NATIVE Variant A builder: native DSP blocks.
%
% DSAP.SIM.BUILD_LAB1_MODEL_NATIVE() builds models/lab1_sys.slx using the
% DSP System Toolbox blocks (Buffer, FFT, IFFT, Spectrum Analyzer,
% Unbuffer) - the lab's Variant A (SS2, steps 3-17). Called by
% DSAP.SIM.BUILD_LAB1_MODEL (the dispatcher, which checks the license);
% call that one instead. The frame-based speech-enhancement chain,
% organized as four named subsystems so the canvas reads as the signal
% flow (double-click any subsystem: same blocks, same dialogs as the
% flat steps 4-16):
%
%   x_ts --> [STFT front-end] --Y--> |Y|^2 -> Periodogram P --> E --> [VAD decision]
%              |                          |       |                |
%              |                          |       |                vad
%              |                          |       +--> Pmodel, Emodel, SA
%              |                          +--> [Noise PSD (Eq 9.26)] --> lam
%              +--Y--> [OLA identity (Eq 2.87)] --> y --> Scope (vs x)
%
%   Top level keeps the analysis math (|Y|^2 -> 1/U -> E), the five To
%   Workspace logs and the scopes visible; olaRaw logs inside the OLA
%   subsystem (it taps the frame stream before the Unbuffer).
%
% Every dialog parameter references a base-workspace variable produced by
% DSAP.SIM.LAB1_CONSTANTS (course convention: design constants live in one
% script). The model's PreloadFcn adds the repository to the MATLAB path
% (derived from the model file's own location) and then calls the
% constants script, so opening the model is self-contained.
%
% DSAP.SIM.BUILD_LAB1_MODEL_NATIVE(TRUE) replaces an existing
% models/lab1_sys.slx. Prints one OK/FAIL/WARN line per block parameter
% and per connection: a failed line names the exact block + parameter, so
% one paste-back of the console log localizes the fix. Requires Simulink +
% DSP System Toolbox (the dispatcher DSAP.SIM.BUILD_LAB1_MODEL checks).
% Cites: Loizou 2nd ed., SS2.5.3, Eq. 2.87, SS9.1, Eq. 9.26.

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

% --------------------------------------------------------------- libraries
% Library-file paths first (they resolve on any licensed install); the
% Library Browser paths kept as fallbacks.
X_IN  = {'simulink/Sources/From Workspace'};
BUF   = {'dspbuff3/Buffer', ...
         'DSP System Toolbox/Signal Management/Buffers/Buffer', ...
         'DSP System Toolbox/Signal Management/Buffering/Buffer'};
FFT   = {'dspxfrm3/FFT', 'DSP System Toolbox/Transforms/FFT'};
IFFT  = {'dspxfrm3/IFFT', 'DSP System Toolbox/Transforms/IFFT'};
SA    = {'dspsnks4/Spectrum Analyzer', 'DSP System Toolbox/Sinks/Spectrum Analyzer'};
UNBUF = {'dspbuff3/Unbuffer', ...
         'DSP System Toolbox/Signal Management/Buffers/Unbuffer', ...
         'DSP System Toolbox/Signal Management/Buffering/Unbuffer'};
GAIN  = {'simulink/Math Operations/Gain'};
TOWS  = {'simulink/Sinks/To Workspace'};
SCOPE = {'simulink/Sinks/Scope'};
MATHFN = {'simulink/Math Operations/Math Function'};
CTORI = {'simulink/Math Operations/Complex to Real-Imag'};
SUM   = {'simulink/Math Operations/Sum'};
CON   = {'simulink/Sources/Constant'};
REL   = {'simulink/Logic and Bit Operations/Relational Operator'};
NOTB  = {'simulink/Logic and Bit Operations/Logical Operator'};
SW    = {'simulink/Signal Routing/Switch'};
UDELAY = {'simulink/Discrete/Unit Delay'};
MFB   = {'simulink/User-Defined Functions/MATLAB Function'};
SUB   = {'simulink/Ports & Subsystems/Subsystem'};
IN1   = {'simulink/Sources/In1'};
OUT1  = {'simulink/Sinks/Out1'};

% ------------------------------------------------------------- subsystems
subs = { ...
 'STFT front-end',         [170 235 290 335]; ...
 'VAD decision',           [360 500 480 600]; ...
 'Noise PSD (Eq 9.26)',    [700 520 840 620]; ...
 'OLA identity (Eq 2.87)', [360  40 480 140] ...
};
for s = 1:size(subs, 1)
    try
        sp = [mdl '/' subs{s, 1}];
        add_block(SUB{1}, sp, 'MakeNameUnique', 'off', 'Position', subs{s, 2});
        try, delete_line(sp, 'In1/1', 'Out1/1'); catch, end %#ok<CTCH>
        try, delete_block([sp '/In1']);           catch, end %#ok<CTCH>
        try, delete_block([sp '/Out1']);          catch, end %#ok<CTCH>
        fprintf('OK   subsystem %s\n', subs{s, 1});
        nOK = nOK + 1;
    catch me
        fprintf('FAIL subsystem %s: %s\n', subs{s, 1}, me.message);
        nFAIL = nFAIL + 1;
    end
end

% ------------------------------------------------------------------ specs
% {name, {library candidates}, [x y x2 y2], required params, optional params}
% (rows of an N x 5 cell: the semicolon separates rows; do NOT wrap each
% row in braces or the cell becomes N x 1 of cells.)

% ---- top level: source, analysis math, logs, scopes
specTop = { ...
 'Test signal x_ts', X_IN,   [ 30 245 120 305], ...
        {'VariableName','x_ts', 'SampleTime','1/fs'}, ...
        {'FormOutputAfterFinalValue','Holding final value'}; ...
 '|Y|^2',           MATHFN, [360 260 420 302], {'Operator','magnitude^2'}, {}; ...
 'Periodogram P',  GAIN,   [460 260 520 302], ...
        {'Gain','1/U', 'Multiplication','Element-wise(K.*u)'}, {}; ...
 'Frame energy E',  SUM,    [560 252 620 302], {'Inputs','+'}, ...
        {'CollapseMode','All dimensions'}; ...
 'Pmodel',          TOWS,   [700 225 800 265], {'VariableName','Pmodel', 'SaveFormat','Array'}, {}; ...
 'Emodel',          TOWS,   [700 290 800 330], {'VariableName','Emodel', 'SaveFormat','Array'}, {}; ...
 'Spectrum: P',     SA,     [560 350 670 460], {}, {}; ...
 'Scope: VAD',      SCOPE,  [540 470 650 520], {}, {}; ...
 'vadModel',        TOWS,   [540 560 650 600], {'VariableName','vadModel', 'SaveFormat','Array'}, {}; ...
 'Scope: x vs y_hat', SCOPE,[1070  55 1180 115], {'NumInputPorts','2'}, {}; ...
 'lamModel',        TOWS,   [900 545 1000 585], {'VariableName','lamModel', 'SaveFormat','Array'}, {} ...
};

% ---- STFT front-end: framing, window, transform (SS2.5.3)
specFront = { ...
 'x', IN1, [ 30  70  60 100], {'Port','1'}, {}; ...
 'Buffer (N=L, ov=L-R)', BUF, [120  55 190 115], {'N','L', 'V','L-R'}, {}; ...
        % V is the R2026b Buffer's overlap in SAMPLES (L-R = 384 = 75% of
        % L); OverlapPercent is a different (display) parameter with no
        % effect on the hop. The block starts emitting at t=0: one all-zero
        % frame, then L/R-1 partial frames [zeros; leading x], then the
        % first full frame at t=L - the real-time equivalent of the
        % package's front pad (see dsap.sim.capture_lab1_figs).
 'Hann window (win)', GAIN, [240  55 310 115], ...
        {'Gain','win', 'Multiplication','Element-wise(K.*u)'}, {}; ...
 'FFT', FFT, [360  55 420 115], {}, {}; ...
 'Y',  OUT1, [490  70 520 100], {'Port','1'}, {} ...
};
linesFront = { ...
 'x/1', 'Buffer (N=L, ov=L-R)/1'; ...
 'Buffer (N=L, ov=L-R)/1', 'Hann window (win)/1'; ...
 'Hann window (win)/1', 'FFT/1'; ...
 'FFT/1', 'Y/1' ...
};

% ---- VAD decision: threshold + median/hangover (SS9.1)
specVAD = { ...
 'E', IN1, [ 30  70  60 100], {'Port','1'}, {}; ...
 'Threshold T', CON, [120  20 190  50], {'Value','T'}, {}; ...
 'E > T', REL, [240  60 300 110], {'Operator','>'}, {}; ...
 'Hangover H', CON, [120 130 190 160], {'Value','H'}, {}; ...
 'vad_decision', MFB, [380  60 460 110], {}, {}; ...
 'vad', OUT1, [540  70 570 100], {'Port','1'}, {} ...
};
linesVAD = { ...
 'E/1', 'E > T/1'; ...
 'Threshold T/1', 'E > T/2'; ...
 'E > T/1', 'vad_decision/1'; ...
 'Hangover H/1', 'vad_decision/2'; ...
 'vad_decision/1', 'vad/1' ...
};

% ---- Noise PSD: the Eq. 9.26 recursion loop
specNoise = { ...
 'P',   IN1, [ 30  40  60  70], {'Port','1'}, {}; ...
 'vad', IN1, [ 30 130  60 160], {'Port','2'}, {}; ...
 '(1-alpha) P', GAIN, [120  30 180  70], ...
        {'Gain','(1-alpha)', 'Multiplication','Element-wise(K.*u)'}, {}; ...
 'NOT: noise?', NOTB, [120 130 180 170], {'Operator','NOT'}, {}; ...
 'alpha*lam + (1-alpha)*P', SUM, [250  55 310 105], {'Inputs','++'}, {}; ...
 'gate: update only in noise', SW, [400  85 460 135], ...
        {'Criteria','u2 > Threshold', 'Threshold','0.5'}, {}; ...
 'lam(l-1)',   UDELAY, [560  85 620 135], {'InitialCondition','lam0'}, ...
        {'SampleTime','-1'}; ...
 'alpha lam', GAIN, [400 170 460 210], ...
        {'Gain','alpha', 'Multiplication','Element-wise(K.*u)'}, {}; ...
 'lam', OUT1, [700  85 730 115], {'Port','1'}, {} ...
};
linesNoise = { ...
 'P/1', '(1-alpha) P/1'; ...
 'vad/1', 'NOT: noise?/1'; ...
 '(1-alpha) P/1', 'alpha*lam + (1-alpha)*P/2'; ...
 'alpha lam/1', 'alpha*lam + (1-alpha)*P/1'; ...
 'NOT: noise?/1', 'gate: update only in noise/2'; ...  % classic Switch: u2 IS the control port
 'lam(l-1)/1', 'alpha lam/1'; ...
 'lam(l-1)/1', 'gate: update only in noise/3'; ...  % u3 = value passed while frozen (speech)
 'alpha*lam + (1-alpha)*P/1', 'gate: update only in noise/1'; ... % u1 = update branch (noise)
 'gate: update only in noise/1', 'lam(l-1)/1'; ... % Eq. 9.26 feedback loop closes here
 'gate: update only in noise/1', 'lam/1' ...
};

% ---- OLA identity: inverse transform, overlap-add, monitoring (Eq. 2.87)
specOLA = { ...
 'Y', IN1, [ 30  70  60 100], {'Port','1'}, {}; ...
 'IFFT', IFFT, [120  55 180 115], {}, {}; ...
 'Re(Y)', CTORI, [240  55 300 115], {'Output','Real'}, {}; ...
 'ola_syn', MFB, [360  55 420 115], {}, {}; ...
 'olaRaw', TOWS, [350 160 450 200], {'VariableName','olaRaw', 'SaveFormat','Array'}, {}; ...
 'COLA gain', GAIN, [480  55 540 115], {'Gain','1/C'}, {}; ...
 'Unbuffer', UNBUF, [600  55 660 115], {}, {}; ...
 'y', OUT1, [730  70 760 100], {'Port','1'}, {} ...
};
linesOLA = { ...
 'Y/1', 'IFFT/1'; ...
 'IFFT/1', 'Re(Y)/1'; ...
 'Re(Y)/1', 'ola_syn/1'; ...
 'ola_syn/1', 'olaRaw/1'; ...
 'ola_syn/1', 'COLA gain/1'; ...
 'COLA gain/1', 'Unbuffer/1'; ...
 'Unbuffer/1', 'y/1' ...
};

% ---- top-level wiring
linesTop = { ...
 'Test signal x_ts/1', 'STFT front-end/1'; ...
 'Test signal x_ts/1', 'Scope: x vs y_hat/1'; ...
 'STFT front-end/1',  '|Y|^2/1'; ...
 'STFT front-end/1',   'OLA identity (Eq 2.87)/1'; ...
 '|Y|^2/1',            'Periodogram P/1'; ...
 'Periodogram P/1',         'Frame energy E/1'; ...
 'Periodogram P/1',         'Pmodel/1'; ...
 'Periodogram P/1',         'Spectrum: P/1'; ...
 'Periodogram P/1',         'Noise PSD (Eq 9.26)/1'; ...
 'Frame energy E/1',   'Emodel/1'; ...
 'Frame energy E/1',   'VAD decision/1'; ...
 'VAD decision/1',     'vadModel/1'; ...
 'VAD decision/1',     'Scope: VAD/1'; ...
 'VAD decision/1',     'Noise PSD (Eq 9.26)/2'; ...
 'Noise PSD (Eq 9.26)/1', 'lamModel/1'; ...
 'OLA identity (Eq 2.87)/1', 'Scope: x vs y_hat/2' ...
};

% ------------------------------------------------------------ add + wire
% Order matters: (1) create every block first - the subsystem In/Out
% port blocks must exist before the top level can wire to the subsystem
% ports; (2) install the MATLAB Function scripts - vad_decision takes TWO
% inputs, and port 2 only exists after its script is installed; (3) wire
% all levels.
lvls = { ...
 mdl,                          specTop,    linesTop; ...
 [mdl '/STFT front-end'],      specFront,  linesFront; ...
 [mdl '/VAD decision'],        specVAD,    linesVAD; ...
 [mdl '/Noise PSD (Eq 9.26)'], specNoise,  linesNoise; ...
 [mdl '/OLA identity (Eq 2.87)'], specOLA,  linesOLA ...
};
for v = 1:size(lvls, 1)
    sys = lvls{v, 1};
    [a, f, w] = addBlocks(sys, lvls{v, 2});
    nOK = nOK + a; nFAIL = nFAIL + f; nWARN = nWARN + w;
    fprintf('OK   %s: %d blocks added\n', sys, a);
end

% (the MATLAB Function scripts install below - vad_decision port 2 must
% exist before anything wires to it - and then every level wires)

% -------------------------------------------- MATLAB Function block scripts
vadCode = strjoin({
 'function f = vad_decision(flag, H)'
 '%#codegen'
 '% Real-time VAD decision (Loizou 2nd ed., SS9.1): ONSET is immediate'
 '% on the raw thresholded flag (SS9.1: a false trigger during noise only'
 '% delays the noise update - and the noise estimator must never update'
 '% on the first frame of a burst, which a purely trailing median would'
 '% miss); the RELEASE path uses a trailing 3-point median (base MATLAB:'
 '% sort, no toolbox) plus the hangover: release after H consecutive'
 '% speech-absent frames.'
 'persistent buf zcnt fdec'
 'if isempty(buf)'
 '    buf = zeros(3, 1); zcnt = 0; fdec = 0;'
 'end'
 'if double(flag) > 0.5'
 '    fdec = 1; zcnt = 0;                  % onset: immediate (SS9.1)'
 '    buf = [buf(2:3); 1];'
 'else'
 '    buf = [buf(2:3); 0];'
 '    s = sort(buf);'
 '    if s(2) > 0.5                         % trailing median still says speech'
 '        fdec = 1; zcnt = 0;'
 '    else'
 '        zcnt = zcnt + 1;'
 '        if zcnt >= H'
 '            fdec = 0;                     % release: median + hangover'
 '        end'
 '    end'
 'end'
 'f = fdec;'}, newline);

% Bake L and R into the listing from the front-end single source: MATLAB
% Function output sizes must be compile-time constants (parameter-scope
% data is not reliable for size analysis). Regenerating the model via this
% builder keeps the listing in sync with the constants file.
cfgB = dsap.config.config_frontend();
Lb = num2str(cfgB.L);  Rb = num2str(cfgB.R);
olaCode = strjoin({
 'function y = ola_syn(fr)'
 '%#codegen'
 ['% Real-time overlap-add synthesis (Loizou 2nd ed., SS2.5.4.2, Eq. 2.83-']
 ['% 2.87): accumulate each inverse-transformed frame into a sliding']
 ['% buffer and emit the first R samples once the overlap is complete.']
 ['% L = ' Lb ' and R = ' Rb ' are baked in from the front-end single']
 ['% source by dsap.sim.build_lab1_model (MATLAB Function output sizes']
 ['% must be compile-time constants). The pointwise window-sum']
 ['% normalization of Eq. 2.87 is applied by dsap.sim.capture_lab1_figs,']
 ['% exactly as in dsap.stft.synthesize.']
 'persistent acc'
 'if isempty(acc)'
 '    acc = zeros(numel(fr), 1);'
 'end'
 'acc = acc + fr;'
 ['y = acc(1:' Rb ');']
 ['acc = [acc(' Rb '+1:' Lb '); zeros(' Rb ', 1)];']}, newline);

mfb = {'VAD decision/vad_decision', vadCode; ...
       'OLA identity (Eq 2.87)/ola_syn', olaCode};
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

% wire all levels last: the subsystem ports and the vad_decision second
% input now exist
[nLINES, nFAIL] = wireAll(lvls, nFAIL);

% ------------------------------------------------------------ model setup
% The PreloadFcn first puts the repository on the MATLAB path (derived from
% the model file's own location, so it works whatever the current folder
% is), then runs the constants script. Without the addpath, opening the
% .slx from a session that has never seen the repo fails on the undefined
% dsap.sim package.
pre = ['addpath(genpath(fileparts(fileparts(get_param(gcs,''FileName''))))); ' ...
       'dsap.sim.lab1_constants();'];
try
    set_param(mdl, 'StopTime', 'Tstop', 'SolverType', 'Fixed-step', ...
              'Solver', 'FixedStepDiscrete', 'PreloadFcn', pre);
    fprintf(['OK   model config: fixed-step discrete, StopTime=Tstop, ' ...
             'PreloadFcn=self-path+constants\n']); %#ok<NASGU>
catch me
    fprintf('FAIL model config: %s\n', me.message);
    nFAIL = nFAIL + 1;
end

save_system(mdl, mdlfile);
fprintf('\nModel saved: %s\n', mdlfile);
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
function [nOK, nFAIL, nWARN] = addBlocks(sys, spec)
%ADDBLOCKS Add spec rows into system sys; count OK/FAIL/WARN.
nOK = 0; nFAIL = 0; nWARN = 0;
for b = 1:size(spec, 1)
    nm    = spec{b, 1};
    cands = spec{b, 2};
    rect  = spec{b, 3};
    req   = spec{b, 4};
    opt   = spec{b, 5};
    added = false;
    for c = 1:numel(cands)
        try
            add_block(cands{c}, [sys '/' nm], 'MakeNameUnique', 'off', ...
                      'Position', rect);
            added = true;
            fprintf('OK   %s/%s\n', sys, nm);
            break;
        catch me
            if c == numel(cands)
                fprintf('FAIL %s/%s: no library candidate worked: %s\n', ...
                    sys, nm, me.message);
            end
        end
    end
    if ~added
        nFAIL = nFAIL + 1; continue;
    end
    nOK = nOK + 1;
    [f1, w1] = trySetParams([sys '/' nm], req, true);
    [f2, w2] = trySetParams([sys '/' nm], opt, false);
    nFAIL = nFAIL + f1 + f2;  nWARN = nWARN + w1 + w2;
end
end

function [nLINES, nFAIL] = addLines(sys, lines)
%ADDLINES Wire port pairs inside system sys with autorouting.
nLINES = 0; nFAIL = 0;
for w = 1:size(lines, 1)
    try
        add_line(sys, lines{w,1}, lines{w,2}, 'autorouting', 'on');
        nLINES = nLINES + 1;
    catch me
        fprintf('FAIL line %s -> %s: %s\n', lines{w,1}, lines{w,2}, me.message);
        nFAIL = nFAIL + 1;
    end
end
end

function [nLINES, nFAIL] = wireAll(lvls, nFAIL)
%WIREALL Wire every level once blocks and MFB scripts are in place.
nLINES = 0;
for v = 1:size(lvls, 1)
    sys = lvls{v, 1};
    [nl, f] = addLines(sys, lvls{v, 3});
    nLINES = nLINES + nl; nFAIL = nFAIL + f;
    fprintf('OK   %s: %d connections\n', sys, nl);
end
end

function [nfail, nwarn] = trySetParams(bp, pairs, required)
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
            set_param(bp, cands{c}, val);
            ok = true; break;
        catch me
            msg = me.message;
        end
    end
    if ~ok
        if required
            fprintf('FAIL %s: param %s = %s -> %s\n', bp, key, val, msg);
            nfail = nfail + 1;
        else
            fprintf('WARN %s: param %s not set -> %s (dialog default kept)\n', ...
                bp, key, msg);
            nwarn = nwarn + 1;
        end
    end
end
end

function cands = paramAliases(key)
%PARAMALIASES Known alternative dialog parameter names (per release).
switch key
    case 'N',             cands = {'N', 'OutputBufferSize', 'BufferSize'};
    case 'V',             cands = {'V', 'BufferOverlap'};
    case 'Value',         cands = {'Value', 'ConstantValue'};
    case 'NumInputPorts', cands = {'NumInputPorts', 'NInputs'};
    case 'Output',        cands = {'Output', 'OutputSignalType'};
    case 'SaveFormat',    cands = {'SaveFormat', 'SaveFormatMode'};
    case 'FormOutputAfterFinalValue', ...
                          cands = {'OutputAfterFinalValue', 'FormOutputAfterFinalValue', 'OutFinalTime'};
    case 'CollapseMode',  cands = {'CollapseMode', 'SumAll'};
    otherwise,            cands = {key};
end
end
