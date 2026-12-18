function [y, cfg, truth, sclean] = make_test_signal()
%DSAP.DEMO.MAKE_TEST_SIGNAL Seeded speech-like test signal with true VAD labels.
%
% [Y, CFG, TRUTH] = DSAP.DEMO.MAKE_TEST_SIGNAL() builds the deterministic
% test signal of the P1 lab (rng(42)): 3 s at the project front-end
% (16 kHz): a white Gaussian noise floor (sigma = 0.1, so sigma^2 = 0.01)
% plus two "speech" segments ([0.25, 1.25) s and [1.75, 2.75) s) built as
% a harmonic-burst signal (f0 = 120 Hz, harmonics decaying as 1/h up to
% 4 kHz, syllabic amplitude envelope; cf. the harmonic speech model
% of Ch. 2-3), calibrated so that speech frames sit 20 dB above the noise
% floor in frame energy. The envelope is FLOORED (0.75 + 0.25*cos at 3 Hz):
% a 0.5*(1-cos) envelope dips to zero amplitude every 1/3 s, and those
% frames contain no detectable speech while TRUTH still labels them as
% speech - the recall=1 contract of the VAD would be unreachable. With
% the floor, every in-segment frame stays >= 14 dB above the floor.
% TRUTH labels the frames whose center time falls inside a speech
% segment (VAD test construction, §9.1).
%
% [Y, CFG, TRUTH, SCLEAN] additionally returns the clean speech component
% (lab 2: the per-band speech-protection cross-check needs the bins where
% speech is actually detectable - Diethorn's detector is per-band, and
% high-order harmonics (1/h decay) sit below the noise floor).

cfg = dsap.config.config_frontend();
rng(42);
n = round(3 * cfg.fs);
tt = (0:n-1)' / cfg.fs;
y = 0.1 * randn(n, 1);                 % noise floor: sigma = 0.1 (sigma^2 = 0.01)

% harmonic speech-like signal, gated to the two segments
seg = (tt >= 0.25 & tt < 1.25) | (tt >= 1.75 & tt < 2.75);
sp = zeros(n, 1);
f0 = 120;
for h = 1:floor(4000/f0)
    sp = sp + (1/h) * sin(2*pi*f0*h*tt);
end
sp = sp / max(abs(sp));
env = 0.75 + 0.25*cos(2*pi*3*tt);      % floored 3 Hz syllabic envelope (>= 0.5)
sp = sp .* env .* seg;

% calibrate: full-overlap speech frames 20 dB over the noise floor
% (a * rms(speech) = 10 * sigma  =>  frame-energy ratio = 10^2 = 20 dB)
rms_sp = sqrt(mean(sp(seg).^2));
a = (10 * 0.1) / rms_sp;
y = y + a * sp;

% true VAD labels: frame centers inside a speech segment
[~, tf] = dsap.stft.analyze(y, cfg);
truth = double((tf >= 0.25 & tf < 1.25) | (tf >= 1.75 & tf < 2.75));
sclean = a * sp;                   % the clean speech component (lab 2)
end
