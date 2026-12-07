# Experimental signal quality analysis

First run EWP `run_signal_quality(experimentRoot,processedRun,Frequencies=frequencies,UseParallel=true)`. It computes signal_quality.mat next to each existing sample from unfiltered Loupas displacement on the exact saved plateau; no modification of the existing sample or estimates. Then, in basic_estimation with the normal config, run `S=run_signal_quality_analysis` or specify methods (e.g. "all"). This is separate from run_all and does not load models or repeat estimation.

Outputs under analysis/<estimationRun>/signal_quality/<timestamp>:

- native_roi_signal_quality.csv: native Loupas pixel statistics by frequency and ROI.
- patch_signal_quality.csv: shared quality metrics at each estimator center, original SWS, validity and adaptive risk/retention where available.
- roi_signal_quality.csv: patch metrics by method, frequency, M, ROI and group (all, valid, invalid, retained, rejected_valid).
- retention_by_snr.csv: SNR bin counts and retention conditional on originally valid adaptive estimates. Nonfinite ratios excluded from binning.
- Native and patch maps and ROI frequency curves, retained/rejected-valid comparisons and retention curves. Default SNR display range -8 to 8 dB; repeatability 0 to 30 dB. All maps use the published SWS colormap. Amplitude and residual upper limits use the 97th and 98th percentiles of the finite native maps at each frequency, shared between native and patch maps. Values outside limits are visually saturated; CSVs unchanged. Amplitude/RMS in micrometers of inter-frame displacement; native amplitude is peak harmonic amplitude, patch amplitude is RMS of local peak amplitudes.

Quality at each patch is pooled from finite valid native pixels inside the nominal rectangular REQ patch support; equal pixel weights, not the estimator-specific Hann/boxcar weights. Ratios are formed from linear powers, never from averaging dB. Patch ROI pooled ratios weight patch centers equally; overlapping windows reuse native pixels and do not constitute independent observations. Native ROI pooled ratio uses native pixels once. Median statistics use finite values, with infinite counts reported. Invalid and zero-power cases remain explicit. The common input diagnostic does not imply that all estimators use the same spatial weighting. Quality ratios describe harmonic fidelity/repeatability, not independently measured noise or true SWS error. No causal inference from the mask association.

Unit tests: runtests("tests/test_signal_quality_patch_maps.m"). Real-data MATLAB execution still required.

## Additional mask diagnostics

Re-run only `run_signal_quality_analysis("adaptive_req")` (or "all") using existing sidecars. Under mask_diagnostics/<ROI>_M..._step.../<frequency>Hz: risk vs harmonic SNR, complex repeatability and amplitude, with retained filled and rejected-valid open markers, and the saved mask cutoff. Each ROI and full FOV are analyzed independently; overlapping ROIs are not assigned exclusive labels. Only originally valid, scoreable patches with finite metric and risk enter risk scatters. Boxes compare retained/rejected-valid finite SNR and repeatability across frequencies, including unscoreable rejected-valid patches; tick labels give group counts. diagnostic_counts.csv records denominators, plotted counts and unscoreable counts. All use the configured figure formats.

Optional variables in basic_estimation_config.m (no need to edit C struct):
```matlab
signalQualityHarmonicSnrCLim = [-8 8]; % use e.g. [-10 25] for higher-SNR acquisitions
signalQualityAmplitudeCLimUM = []; % default native p97, or fixed [0 0.2]
signalQualityResidualRmsCLimUM = []; % default native p98
signalQualityRepeatabilityCLimDB = [0 30];
signalQualityInterfaceType = "none"; % or "circle" or "line"
signalQualityInterfaceParametersMm = []; % circle [cx cz radius]; line [x1 z1 x2 z2]
```

Specify the interface independently from the SWS or risk maps, e.g. using calibrated B-mode geometry or phantom design. Use the same physical coordinate system as the estimator. For circle, distance is negative inside and positive outside. For a line, the signed perpendicular distance is positive on the left of the directed line in physical x/z coordinates; the line is infinite. Distance is to the idealized boundary, not an automatically segmented interface. When configured, patch_signal_quality.csv includes signed/absolute distance, nominal circular REQ support radius and crossing flag. A patch is marked crossing if abs(distance) < radius (boundary tangency excluded); radius uses the nominal circular Hann support (gamma times half-span on the finer axis), not the rectangular quality-pooling window. This describes the nominal REQ support even for AIA. Interface scatter figures show SNR and risk against signed distance with vertical lines at zero and +/- radius, different markers for crossing vs noncrossing. interface_group_statistics.csv reports descriptive counts and medians by group, ROI and frequency. No distance figures are generated when no interface is configured; the other diagnostics still run. Geometry and color settings saved in signal_quality_settings.mat. No inference of interface from the risk or SWS maps. Counts and correlations are descriptive, not independent statistical samples or evidence of true estimation error.

Interface geometry tests: runtests("tests/test_signal_quality_interface.m").

## Standalone visually selected inclusion / interface / background zones

`S=run_signal_quality_zones(signalResult.output_directory,[20 26],4,12)`
(example coordinates/radii only; replace with independent B-mode measurements, in mm).
No edit to basic_estimation_config.m. Reads the existing patch_signal_quality.csv
with adaptive quality mask, requires the published visualization package only.
Optional BoundsMm=[xmin xmax zmin zmax] excludes external phantom boundaries;
Formats, ReqmlCodeRoot, MinBinCount (default 10), SnrEdges and
RepeatabilityEdges can be overridden as name-value arguments.

Three disjoint center zones use fixed physical radii at all frequencies and M:
r <= inner = inclusion, inner < r < outer = interface, r >= outer = background.
This is a visual center-based stratification, not a measured patch purity or
proof that a patch is homogeneous. Choose geometry without looking at risk/SWS,
save it and avoid tuning after inspecting retention. Window support still varies
with frequency. Check the exported zone maps. Optional BoundsMm restricts
centers only, not their entire support.

Each new zone_analysis/<timestamp> contains the settings, patch_zone_quality.csv,
zone_summary.csv (all centers, originally valid, retained/rejected),
zone_quality_distributions.csv (finite counts and quartiles, including risk),
zone_retention_bins.csv (conditional retention, denominator and plot flag),
zone maps, retained/rejected boxplots for SNR/repeatability/amplitude/residual,
and retention vs SNR/repeatability by zone across frequencies and by frequency
across zones. Empty groups remain explicit in tables, no fictitious boxes.
Bins with fewer than MinBinCount finite originally valid patches are not drawn
but remain in the CSV. Missing bins break lines. Counts are descriptive;
overlapping patches are not independent. No re-estimation or mask changes.
Tests: runtests("tests/test_signal_quality_radial_zones.m").

### B-mode zone verification

By default the standalone zone analysis also exports bmode_zone_overlay in the
requested formats (PNG/PDF/FIG by default), using the lowest completed adaptive
frequency in the same report's summary.csv. ReferenceSampleFile can select
another sample from that report. The existing verified lab/legacy B-mode
loader reads the original image and physical axes, not the IQ movie. No
re-estimation, no resampling of SWS. The same radial zone classifier is applied
to the native B-mode grid; colors are disjoint and limited to BoundsMm. Circle
outlines, center and finite bounds are drawn for geometry checking. The
shading describes geometric center zones, not the availability of estimated
patches or the quality mask. ShowPatchCenters=true adds unique analysis
centers from the reference frequency (all reported M/step combinations).
Optional BModeDBRange=[-60 0], ZoneAlpha=0.18, ShowBModeOverlay=false.
If native axes or sample provenance cannot be verified, the overlay is skipped
with a warning and status in S.BModeOverlay and zone_settings.mat; other
statistics and plots still run. PDFs of this transparency map use image export.
Tests: runtests("tests/test_signal_quality_zone_reference.m").
