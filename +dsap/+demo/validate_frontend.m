function T = validate_frontend()
%DSAP.DEMO.VALIDATE_FRONTEND Front-end validation grid (proposal §3.1; Ch. 2).
%
% T = DSAP.DEMO.VALIDATE_FRONTEND() sweeps L in {256, 512, 1024} x
% overlap in {50%, 75%} and, for each configuration, measures:
%   - COLA deviation of the shifted-window sum (Eq. 2.87),
%   - identity-chain reconstruction error (Eq. 2.83-2.87),
%   - frequency resolution: two tones at 1.0 and 1.1 kHz (the 10%-apart
%     pair of the Ch. 2 windowing example, Eq. 2.62-2.63), reported as
%     the valley depth in dB between the two spectral peaks,
%   - time resolution: a 1-sample click, reported as the number of
%     frames whose energy is above -40 dB relative to the peak frame.
% Prints the table and writes reports/frontend_validation.md (run from
% the repository root); returns the table as a struct array.

base = dsap.config.config_frontend();
rows = struct('L',{},'ov',{},'colaDev',{},'identErr',{},'valley_dB',{},'clickFrames',{});
i = 0;
for L = [256 512 1024]
    for ovp = [50 75]
        i = i + 1;
        cfgL = base;
        cfgL.L = L;
        cfgL.win = hann(L, 'periodic');
        cfgL.R = round(L * (1 - ovp/100));   % 50% -> L/2, 75% -> L/4
        cfgL.nfft = L;
        cfgL.U = sum(cfgL.win.^2);

        rep = dsap.stft.cola_constant(cfgL);
        rows(i).L = L; rows(i).ov = ovp;
        rows(i).colaDev = rep.dev;

        rng(42); x = randn(round(cfgL.fs), 1) * 0.1;
        X = dsap.stft.analyze(x, cfgL);
        yr = dsap.stft.synthesize(X, cfgL, numel(x));
        rows(i).identErr = max(abs(x - yr));

        t2 = (0:round(0.5*cfgL.fs)-1)' / cfgL.fs;
        s2 = cos(2*pi*1000*t2) + cos(2*pi*1100*t2);
        X2 = dsap.stft.analyze(s2, cfgL);
        P2 = 20*log10(abs(X2(1:cfgL.nfft/2+1, round(size(X2,2)/2))) + eps);
        k1 = round(1000*cfgL.nfft/cfgL.fs) + 1;
        k2 = round(1100*cfgL.nfft/cfgL.fs) + 1;
        rows(i).valley_dB = max(P2(k1), P2(k2)) - min(P2(k1:k2));

        xc = zeros(round(0.5*cfgL.fs), 1); xc(100) = 1;
        Xc = dsap.stft.analyze(xc, cfgL);
        Ec = sum(abs(Xc).^2, 1)';
        rows(i).clickFrames = sum(Ec > max(Ec)/1e4);
    end
end

fprintf('\n=== Front-end validation grid (proposal defaults under test: 512 / Hann / 75%%) ===\n');
fprintf('%6s %6s %12s %12s %12s %14s\n', 'L', 'ov%', 'COLA dev', 'ident err', 'valley dB', 'click frames');
for r = 1:numel(rows)
    fprintf('%6d %6d %12.2e %12.2e %12.2f %14d\n', ...
        rows(r).L, rows(r).ov, rows(r).colaDev, rows(r).identErr, rows(r).valley_dB, rows(r).clickFrames);
end

if ~exist('reports', 'dir'), mkdir('reports'); end
fid = fopen('reports/frontend_validation.md', 'w');
fprintf(fid, '# Front-end validation (P1)\n\n');
fprintf(fid, 'Grid: L in {256, 512, 1024} x overlap in {50%%, 75%%}. Metrics per the P1 lab (Loizou 2nd ed., Eq. 2.87; Eq. 2.62-2.63 example).\n\n');
fprintf(fid, '| L | overlap %% | COLA dev | identity err | valley depth (dB) | click frames |\n|---|---|---|---|---|---|\n');
for r = 1:numel(rows)
    fprintf(fid, '| %d | %d | %.2e | %.2e | %.2f | %d |\n', ...
        rows(r).L, rows(r).ov, rows(r).colaDev, rows(r).identErr, rows(r).valley_dB, rows(r).clickFrames);
end
fprintf(fid, '\nDefaults locked unless the owner amends: 16 kHz / 512 / Hann periodic / 75%%.\n');
fclose(fid);
fprintf('Written: reports/frontend_validation.md\n\n');
T = rows;
end
