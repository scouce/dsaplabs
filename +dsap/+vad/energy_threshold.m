function [T, labels] = energy_threshold(E, z)
%DSAP.VAD.ENERGY_THRESHOLD Robust two-pass VAD threshold (Loizou 2nd ed., §9.1).
%
% [T, LABELS] = DSAP.VAD.ENERGY_THRESHOLD(E, Z) determines the VAD decision
% threshold from speech-absent statistics (§9.1): candidate noise frames
% -> mu, sigma -> T = mu + z*sigma (z = Z) -> relabel, iterated three
% times. The initial candidates are the lowest 25% of frame energies:
% a CONSERVATIVE bootstrap of the speech-absent set, so the iteration is
% robust even when speech dominates the recording (the lab test signal is
% 2/3 speech; a lowest-40% bootstrap lets speech into the first candidate
% set and the threshold collapses). The degenerate guard (labels > 60% of
% frames) resets to this same conservative bucket. Returns the threshold
% T and the final thresholded labels.
%
% This is a DESIGN-TIME (offline) calibration: the frame statistics of the
% whole recording are needed, so the real-time model of lab 1 consumes T
% as a constant produced by DSAP.SIM.LAB1_CONSTANTS, mirroring how the
% course's hardware labs compute their design constants once in a script.

nF = numel(E);
labels = false(nF, 1);
Es = sort(E);
k25 = max(2, round(0.25*nF));
p25 = Es(min(k25, nF));          % 25th percentile (base MATLAB, no toolbox)
for it = 1:3
    if it == 1
        cand = E <= p25;
    else
        cand = ~labels;
    end
    if nnz(cand) < 2 || mean(labels) > 0.6   % degenerate guard
        cand = E <= p25;
    end
    mu = mean(E(cand));
    sd = std(E(cand));
    T = mu + z*sd;
    labels = E > T;
end
end
