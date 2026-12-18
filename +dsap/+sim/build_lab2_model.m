function build_lab2_model(overwrite)
%DSAP.SIM.BUILD_LAB2_MODEL Programmatic builder of models/lab2_sys.slx.
%
% DSAP.SIM.BUILD_LAB2_MODEL() builds the lab 2 model: Lab 1's verified
% chain (models/lab1_sys.slx, Variant A - the delivered reference) with
% Diethorn's noise reducer inserted between the FFT and the IFFT
% (lab 2 SS2): one MATLAB Function block, diethorn_gain, applying the
% soft a-posteriori-SNR gain of Eq. 4.35 to the complex spectrum before
% the OLA synthesis:
%
%   x_ts -> [STFT front-end] --Y--> diethorn_gain --> Yh -> [OLA identity] -> y
%                                      |   ^
%                                      G   V0mag (sqrt(U.*lam0))
%                                   Gmodel, Yhmodel
%
%   The analysis leg (|Y|^2 -> Periodogram P -> E -> [VAD decision] ->
%   [Noise PSD (Eq 9.26)]) is untouched: Lab 1's baseline keeps running
%   on the same canvas for the comparison experiment (lab 2 SS3.3).
%   NO threshold constant exists in the decision path of the reducer:
%   the envelope's long attack replaces the speech/no-speech logic
%   (Diethorn SS5.2.1).
%
% Every constant is baked into the MATLAB Function listing from the
% design-time single source (DSAP.SIM.LAB2_CONSTANTS: per-sample poles
% with the chapter's 500 Hz subband rate, theta = 10^(18/20) from the
% SS5.3 example, guard = L/R pad frames) - MATLAB Function constants
% must be compile-time fixed, the same convention as lab 1's ola_syn;
% the V0 initial condition enters as a workspace variable through the
% V0mag Constant block, so the model dialogs still show variables, not
% numbers. The PreloadFcn adds the repository to the MATLAB path (from
% the model file's own location) and runs the lab 2 constants script.
%
% DSAP.SIM.BUILD_LAB2_MODEL(TRUE) replaces an existing models/lab2_sys.slx.
% Prints one OK/FAIL line per block parameter and per connection.
% Cites: Diethorn Ch. 4 (Huang & Benesty 2004) SS4.1-4.3 (Eq. 4.29,
% 4.32-4.33), SS5.2.1-5.2.2 (Eq. 4.35), SS5.3 (theta, the -18 dB floor).

if nargin < 1, overwrite = false; end

here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));              % ...\dsap\+dsap\+sim -> repo
mdl  = 'lab2_sys';
mdir = fullfile(root, 'models');
mdlfile  = fullfile(mdir, [mdl '.slx']);
lab1file = fullfile(mdir, 'lab1_sys.slx');

if exist(mdlfile, 'file') > 0 && ~overwrite
    error('dsap:sim:exists', ...
        '%s already exists. Call DSAP.SIM.BUILD_LAB2_MODEL(TRUE) to replace it.', mdlfile);
end
if exist(lab1file, 'file') == 0
    error('dsap:sim:nolab1', ...
        ['%s not found: lab 2 copies the lab 1 chain. ' ...
         'Run DSAP.SIM.BUILD_LAB1_MODEL first.'], lab1file);
end
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist(mdlfile, 'file') > 0 && overwrite
    delete(mdlfile);
end

copyfile(lab1file, mdlfile);                    % copy-and-rename (course rule)
open_system(mdlfile);                           % loads as lab2_sys

% --- Variant A check: the lab 1 reference has the four named subsystems
subs = find_system(mdl, 'SearchDepth', 1, 'BlockType', 'SubSystem');
names = get_param(subs, 'Name');
if ~any(strcmp(names, 'STFT front-end'))
    error('dsap:sim:variant', ...
        ['models/lab1_sys.slx does not look like the Variant A reference ' ...
         '(subsystem "STFT front-end" not found). Rebuild lab 1 Variant A ' ...
         'first (dsap.sim.build_lab1_model).']);
end
fprintf('OK   template: lab1_sys.slx (Variant A) copied as lab2_sys.slx\n');

nOK = 0; nFAIL = 0;

% --- constants from the design-time single source ---------------------
cfgB = dsap.config.config_frontend();
fch  = 500;                                     % chapter subband rate (SS5.1)
a_att   = exp(-1/(0.001*fch));                  % 0.135335
a_dec_s = exp(-1/(0.010*fch));                  % 0.818731
a_up    = exp(-1/(4    *fch));                  % 0.999500
a_dn    = exp(-1/(0.001*fch));                  % 0.135335
theta   = 10^(18/20);                           % 7.9433 (SS5.3 example)
guard   = cfgB.L / cfgB.R;                      % 4 pad frames

% --- blocks to add ---------------------------------------------------
spec = { ...
 'V0mag', {'simulink/Sources/Constant'}, [210  38 270  72], ...
        {'Value','V0mag'}, {}; ...
 'diethorn_gain', {'simulink/User-Defined Functions/MATLAB Function'}, ...
        [300 40 355 140], {}, {}; ...
 'Yhmodel', {'simulink/Sinks/To Workspace'}, [520 160 620 200], ...
        {'VariableName','Yhmodel', 'SaveFormat','Array'}, {}; ...
 'Gmodel',  {'simulink/Sinks/To Workspace'}, [640 160 740 200], ...
        {'VariableName','Gmodel', 'SaveFormat','Array'}, {} ...
};
for b = 1:size(spec, 1)
    try
        add_block(spec{b,2}{1}, [mdl '/' spec{b,1}], 'MakeNameUnique', 'off', ...
                  'Position', spec{b,3});
        nOK = nOK + 1;
        fprintf('OK   block %s\n', spec{b,1});
    catch me
        fprintf('FAIL block %s: %s\n', spec{b,1}, me.message);
        nFAIL = nFAIL + 1;
    end
    for pp = 1:2:size(spec{b,4}, 2)
        try
            set_param([mdl '/' spec{b,1}], spec{b,4}{pp}, spec{b,4}{pp+1});
            nOK = nOK + 1;
            fprintf('OK   %s: %s = %s\n', spec{b,1}, spec{b,4}{pp}, spec{b,4}{pp+1});
        catch me
            fprintf('FAIL %s: param %s -> %s\n', spec{b,1}, spec{b,4}{pp}, me.message);
            nFAIL = nFAIL + 1;
        end
    end
end

% --- MATLAB Function script (constants baked from the single source) --
dgCode = strjoin({
 'function [Yh, G] = diethorn_gain(Y, V0)'
 '%#codegen'
 ['% Diethorn subband noise reducer, real-time block form (Ch. 4 in Huang &']
 ['% Benesty 2004: SS4.1-4.3 Eq. 4.29/4.32-4.33; SS5.2.1 envelope pair;']
 ['% SS5.2.2 Eq. 4.35 soft gain). The gamma>=1 clamp enforces the SS5.2.2']
 ['% gain floor 1/theta. Constants baked from dsap.sim.lab2_constants by']
 ['% dsap.sim.build_lab2_model: per-sample parity with the chapter''s 500 Hz']
 ['% subband rate (MATLAB Function constants must be compile-time fixed -']
 ['% the same convention as lab 1''s ola_syn). theta = 10^(18/20) from the']
 ['% chapter''s SS5.3 example (-18 dB minimum gain).']
 'persistent Ya Yd Vu Vd ell'
 'if isempty(Ya)'
 '    Ya = V0(:); Yd = V0(:); Vu = V0(:); Vd = V0(:); ell = 0;'
 'end'
 ['A_ATT   = ' num2str(a_att,   '%.12g') ';   % Ybar attack (chapter ~1 ms, per-sample)']
 ['A_DEC_S = ' num2str(a_dec_s, '%.12g') ';   % Ybar decay  (chapter ~10 ms, per-sample)']
 ['A_UP    = ' num2str(a_up,    '%.12g') ';   % Vbar attack (chapter ~4 s, per-sample)']
 ['A_DN    = ' num2str(a_dn,    '%.12g') ';   % Vbar decay  (chapter ~1 ms, per-sample)']
 ['THETA   = ' num2str(theta,   '%.12g') ';   % SS5.3: min gain -18 dB => 1/theta']
 'PEXP    = 1;          % SS5.2.2: gain decays linearly with gamma'
 ['GUARD   = ' num2str(guard)  ';          % startup pad frames (lab 1 SS3.2)']
 'x = abs(Y);                            % per-band magnitude (SS4.1)'
 'Ya = A_ATT   * Ya + (1 - A_ATT)   * x;'
 'Yd = A_DEC_S * Yd + (1 - A_DEC_S) * x;'
 'Ybar = max(Ya, Yd);                    % SS5.2.1: fast attack, slow decay'
 'xin = Ybar;                            % SS5.2.1 substitution (owner-verify #1)'
 'Vu = A_UP * Vu + (1 - A_UP) * xin;     % Eq. 4.29, slow attack'
 'Vd = A_DN * Vd + (1 - A_DN) * xin;     % Eq. 4.29, fast decay'
 'Vbar = min(Vu, Vd);                    % Eqs. 4.32-4.33 (two-sided)'
 'Vbar = min(Vbar, Ybar);                % gamma >= 1: the 1/theta floor bound'
 'ell = ell + 1;'
 'if ell <= GUARD'
 '    Vbar = min(V0(:), Ybar);           % startup guard (SS3.2 pad parity)'
 'end'
 'gam = (Ybar ./ max(Vbar, realmin)).^2;          % a posteriori SNR (SS5.2.2)'
 'G = min(1, (gam / THETA).^PEXP);                % Eq. 4.35'
 'Yh = G .* Y;'
 'end'}, newline);
try
    S = sfroot;
    ch = find(S, '-isa', 'Stateflow.EMChart', 'Path', [mdl '/diethorn_gain']);
    ch.Script = dgCode;
    fprintf('OK   diethorn_gain: MATLAB Function script installed\n');
    nOK = nOK + 1;
catch me
    fprintf('FAIL diethorn_gain script: %s\n', me.message);
    nFAIL = nFAIL + 1;
end

% --- rewiring: FFT -> diethorn_gain -> IFFT ---------------------------
try
    delete_line(mdl, 'STFT front-end/1', 'OLA identity (Eq 2.87)/1');
    fprintf('OK   line removed: STFT front-end -> OLA identity (lab 1 wiring)\n');
    nOK = nOK + 1;
catch me
    fprintf('FAIL removing lab 1 line: %s\n', me.message);
    nFAIL = nFAIL + 1;
end
lines = { ...
 'STFT front-end/1', 'diethorn_gain/1'; ...
 'V0mag/1',          'diethorn_gain/2'; ...
 'diethorn_gain/1',  'OLA identity (Eq 2.87)/1'; ...
 'diethorn_gain/1',  'Yhmodel/1'; ...
 'diethorn_gain/2',  'Gmodel/1' ...
};
for w = 1:size(lines, 1)
    try
        add_line(mdl, lines{w,1}, lines{w,2}, 'autorouting', 'on');
        fprintf('OK   line %s -> %s\n', lines{w,1}, lines{w,2});
        nOK = nOK + 1;
    catch me
        fprintf('FAIL line %s -> %s: %s\n', lines{w,1}, lines{w,2}, me.message);
        nFAIL = nFAIL + 1;
    end
end

% --- configuration: PreloadFcn -> lab 2 constants --------------------
pre = ['addpath(genpath(fileparts(fileparts(get_param(gcs,''FileName''))))); ' ...
       'dsap.sim.lab2_constants();'];
try
    set_param(mdl, 'PreloadFcn', pre);          % StopTime/Solver inherited
    fprintf('OK   PreloadFcn: self-path + dsap.sim.lab2_constants\n');
    nOK = nOK + 1;
catch me
    fprintf('FAIL PreloadFcn: %s\n', me.message);
    nFAIL = nFAIL + 1;
end

save_system(mdl, mdlfile);
fprintf('\nModel saved: %s\n', mdlfile);
fprintf('Blocks OK: %d | FAIL: %d\n', nOK, nFAIL);
if nFAIL == 0
    fprintf(['Next: open the model (its PreloadFcn loads the lab 2 constants), then run\n' ...
             '      dsap.sim.capture_lab2_figs for the figures and the cross-check report\n']);
else
    fprintf(['There are FAIL lines above: review this whole console log\n' ...
             'and do NOT run the model yet.\n']);
end
end
