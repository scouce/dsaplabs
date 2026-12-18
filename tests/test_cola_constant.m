function info = test_cola_constant()
%DSAP.TESTS.TEST_COLA_CONSTANT COLA compliance (Eq. 2.87).
%
% Criterion: at the project hop (75% overlap) the shifted-window sum is
% constant C = 2 with deviation < 1e-12; at 50% overlap it is C = 1
% (Hann periodic). The 75% default satisfies the strict time-sampling
% rule of §2.5.3 (R <= L/4).

cfg = dsap.config.config_frontend();
rep = dsap.stft.cola_constant(cfg);
assert(rep.dev < 1e-12, 'COLA deviation %g at 75%% overlap (limit 1e-12).', rep.dev);
assert(abs(rep.C - 2) < 1e-9, 'COLA constant %g at 75%%, expected 2.', rep.C);

cfgH = cfg; cfgH.R = cfgH.L/2;
repH = dsap.stft.cola_constant(cfgH);
assert(repH.dev < 1e-12, 'COLA deviation %g at 50%% overlap.', repH.dev);
assert(abs(repH.C - 1) < 1e-9, 'COLA constant %g at 50%%, expected 1.', repH.C);

info = sprintf('75%%: C=%.10f dev=%.2e | 50%%: C=%.10f dev=%.2e', ...
    rep.C, rep.dev, repH.C, repH.dev);
end
