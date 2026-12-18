function build_lab1_model(overwrite, variant)
%DSAP.SIM.BUILD_LAB1_MODEL Programmatic builder of the lab 1 Simulink model.
%
% DSAP.SIM.BUILD_LAB1_MODEL() builds models/lab1_sys.slx - the frame-based
% speech-enhancement front-end chain of lab 1, used to VISUALIZE every
% stage. Two variants implement the same chain (SS2.5.3, Eq. 2.83-2.87,
% SS9.1, Eq. 9.26), and the dsap MATLAB package remains the numeric
% reference for both:
%
%   'native'  Variant A (lab SS2, steps 3-17): the DSP System Toolbox
%             blocks - Buffer, FFT, IFFT, Spectrum Analyzer, Unbuffer -
%             plus base Simulink blocks.
%   'base'    Variant B (lab Appendix D): base Simulink only. The framing,
%             the FFT/IFFT and the overlap-add run as MATLAB Function
%             blocks (stft_frame, frame_fft, ola_synth), so the model runs
%             on licenses without the DSP System Toolbox.
%   'auto'    (default) picks 'native' when the DSP System Toolbox is
%             licensed, 'base' otherwise.
%
% DSAP.SIM.BUILD_LAB1_MODEL(TRUE) replaces an existing models/lab1_sys.slx.
% DSAP.SIM.BUILD_LAB1_MODEL(TRUE, 'base') forces Variant B.
% The builder prints one OK/FAIL line per block parameter and connection,
% so a paste-back of the console log localizes any fix. After building,
% DSAP.SIM.CAPTURE_LAB1_FIGS runs the model, exports the lab figures and
% cross-checks both variants against the package (it auto-detects the
% variant from the logged shapes).
% Cites: Loizou 2nd ed., SS2.5.3, Eq. 2.87, SS9.1, Eq. 9.26.

if nargin < 1, overwrite = false; end
if nargin < 2, variant = 'auto'; end

% The DSP System Toolbox's license feature is registered under its legacy
% name 'Signal_Blocks' in this installation (R2026b trial); test all three
% known names so the check does not depend on the alias.
hasNative = license('test', 'Signal_Blocks') || ...
            license('test', 'DSP_Toolbox') || ...
            license('test', 'DSP_System_Toolbox');

switch lower(variant)
    case 'auto'
        if hasNative, v = 'native'; else, v = 'base'; end
    case {'native', 'dsp'}
        v = 'native';
    case {'base', 'fallback'}
        v = 'base';
    otherwise
        error('dsap:sim:variant', ...
            'Unknown variant ''%s'': use ''auto'', ''native'' or ''base''.', variant);
end

if strcmp(v, 'native') && ~hasNative
    error('dsap:sim:nodsp', ['DSP System Toolbox is not licensed, so Variant A ' ...
        '(native Buffer/FFT/Spectrum Analyzer blocks) cannot be built. Use the ' ...
        'auto/base variant: DSAP.SIM.BUILD_LAB1_MODEL(OVERWRITE, ''base'').']);
end

fprintf(['LAB 1 MODEL BUILDER - variant: %s (DSP System Toolbox licensed: %d)\n'], ...
    upper(v), hasNative);
if strcmp(v, 'native')
    dsap.sim.build_lab1_model_native(overwrite);
else
    dsap.sim.build_lab1_model_base(overwrite);
end
end
