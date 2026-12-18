function info = test_io_roundtrip()
%DSAP.TESTS.TEST_IO_ROUNDTRIP wav write/read roundtrip + fs validation.
%
% Criterion: 16-bit PCM roundtrip error <= 2/32767 (1 LSB), and a file at
% a foreign sampling rate is rejected with an error (proposal §3.1).

rng(42);
x = randn(16000, 1) * 0.2;
x = max(min(x, 0.99), -0.99);
tmp = [tempname '.wav'];
dsap.io.write_wav(tmp, x, 16000);
[y, fs] = dsap.io.read_wav(tmp);
delete(tmp);

assert(fs == 16000, 'Returned fs = %d, expected 16000.', fs);
err = max(abs(x - y));
assert(err <= 2/32767, 'Roundtrip error %g exceeds 1 LSB (2/32767).', err);

% foreign rate must be rejected (no silent resampling)
tmp2 = [tempname '.wav'];
audiowrite(tmp2, y, 8000);
rejected = false;
try
    dsap.io.read_wav(tmp2);
catch
    rejected = true;
end
delete(tmp2);
assert(rejected, 'An 8 kHz file was not rejected.');

info = sprintf('max err %.2e (<= 1 LSB); 8 kHz file rejected', err);
end
