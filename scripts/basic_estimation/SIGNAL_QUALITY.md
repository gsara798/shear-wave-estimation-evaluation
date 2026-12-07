# Experimental signal quality analysis

First run EWP `run_signal_quality(experimentRoot,processedRun,Frequencies=frequencies,UseParallel=true)`. It computes signal_quality.mat next to each existing sample from unfiltered Loupas displacement on the exact saved plateau; no modification of the existing sample or estimates. Then, in basic_estimation with the normal config, run `S=run_signal_quality_analysis` or specify methods (e.g. "all"). This is separate from run_all and does not load models or repeat estimation.

Outputs under analysis/<estimationRun>/signal_quality/<timestamp>:

- native_roi_signal_quality.csv: native Loupas pixel statistics by frequency and ROI.
- patch_signal_quality.csv: shared quality metrics at each estimator center, original SWS, validity and adaptive risk/retention where available.
- roi_signal_quality.csv: patch metrics by method, frequency, M, ROI and group (all, valid, invalid, retained, rejected_valid).
- retention_by_snr.csv: SNR bin counts and retention conditional on originally valid adaptive estimates. Nonfinite ratios excluded from binning.
- Native and patch maps and ROI frequency curves, retained/rejected-valid comparisons and retention curves. SNR display range -10 to 30 dB; values outside are visually saturated, CSVs unchanged. Amplitude/RMS in micrometers of inter-frame displacement; native amplitude is peak harmonic amplitude, patch amplitude is RMS of local peak amplitudes.

Quality at each patch is pooled from finite valid native pixels inside the nominal rectangular REQ patch support; equal pixel weights, not the estimator-specific Hann/boxcar weights. Ratios are formed from linear powers, never from averaging dB. Patch ROI pooled ratios weight patch centers equally; overlapping windows reuse native pixels and do not constitute independent observations. Native ROI pooled ratio uses native pixels once. Median statistics use finite values, with infinite counts reported. Invalid and zero-power cases remain explicit. The common input diagnostic does not imply that all estimators use the same spatial weighting. Quality ratios describe harmonic fidelity/repeatability, not independently measured noise or true SWS error. No causal inference from the mask association.

Unit tests: runtests("tests/test_signal_quality_patch_maps.m"). Real-data MATLAB execution still required.
