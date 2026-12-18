function run_all_tests()
%DSAP.TESTS.RUN_ALL_TESTS One-command P1 test harness (project plan §4).
%
% DSAP.TESTS.RUN_ALL_TESTS() runs every unit test of the chain skeleton
% and prints one PASS/FAIL line per test with the measured value. Run it
% from the repository root. Exits with an error if any test fails, so the
% gate log is unambiguous.

tests = {'test_io_roundtrip', 'test_stft_roundtrip', 'test_stft_sine_bin', ...
         'test_cola_constant', 'test_vad_segments', 'test_noiseest_convergence', ...
         'test_diethorn', 'test_spectral_subtraction'};

fprintf('\n=== DSAP P1 test harness ===\n');
npass = 0;
for i = 1:numel(tests)
    try
        info = feval(tests{i});
        fprintf('PASS  %-28s %s\n', tests{i}, info);
        npass = npass + 1;
    catch me
        fprintf('FAIL  %-28s %s\n', tests{i}, me.message);
    end
end
fprintf('=== %d/%d tests passed ===\n\n', npass, numel(tests));
if npass ~= numel(tests)
    error('dsap:tests:failed', '%d test(s) failed.', numel(tests) - npass);
end
end
