function info = test_vad_segments()
%DSAP.TESTS.TEST_VAD_SEGMENTS VAD on constructed segments (§9.1).
%
% Criterion on the seeded test signal: zero missed speech frames
% (recall = 1: the noise estimator must never update during speech) and
% overall frame agreement >= 95%.

[y, cfg, truth] = dsap.demo.make_test_signal();
[vad, ~] = dsap.vad.energy_vad(y, cfg);

recall = mean(vad(truth == 1));
agree  = mean(vad == truth);
assert(recall == 1, 'Missed speech frames: recall %.4f < 1.', recall);
assert(agree >= 0.95, 'Frame agreement %.4f < 0.95.', agree);

info = sprintf('recall %.4f, agreement %.4f', recall, agree);
end
