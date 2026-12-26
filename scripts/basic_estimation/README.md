# Basic experimental estimation: multiple estimators

Edit `basic_estimation_config.m` for the experiment, processing and estimation run, frequencies, M, step, paths, physical ROI bounds and figure formats. Add the following to an existing local config (before or after the C struct definition):
```matlab
estimators = "all"; % or ["adaptive_req","req_directional","req_intermediate","req_diffuse","aia"]
applyQualityMask = true; % optional; Adaptive REQ only
```
Older configs default to Adaptive REQ with the mask enabled. Defaults in the tracked template remain adaptive-only to avoid unexpectedly launching costly AIA fitting.

From the scripts/basic_estimation directory:
```matlab
run_estimation
run_quality_mask
run_estimation_visualization
run_roi_analysis
run_roi_visualization
% Or run_all (same five stages).
```
All five stages and run_all accept an optional method name/vector or "all", overriding the configured estimator selection. Use the same selection for ROI analysis and plots, e.g. run_roi_analysis("all"); run_roi_visualization("all"). run_estimation_visualization is the unambiguous name; run_visualization is retained as an alias. MATLAB's current directory may override the path.

## Estimators and computation

- adaptive_req: existing published Adaptive REQ v1 (Full21); run_load_models optionally preloads both models once per MATLAB session. Existing adaptive checkpoint layout and identity checks are preserved. The mask is separate, with frozen cutoff 0.35090525793650784; 85% refers to validation, not experimental retention.
- req_directional: published reqml.predictFixedSWS, FieldType="SingleWave".
- req_intermediate: same API, FieldType="PartialDiffuse3D", the arithmetic mean of the discrete directional and diffuse quantiles at the actual acquisition geometry, M and reference speed. It is never an average of the SWS maps.
- req_diffuse: same API, FieldType="Diffuse3D".
- aia: published reqml.predictAiaSWS, aia_xz_boxcar_v1, the k-Wave baseline (boxcar, 180 angles, reference speed 3 m/s, no smoothing; requires Curve Fitting Toolbox; automatically handles anisotropic experimental samples). No ML model. Retains patch fit diagnostics. All-invalid fits fail explicitly.

On already isotropic input, experimental AIA calls the published API unchanged. If abs(dx-dz)>1e-9*max(dx,dz), it keeps the native patch-center grid and window pixel count, interpolating real and imaginary displacement components onto the inscribed physical square at min(dx,dz). No extrapolation, decimation, SWS-map interpolation or source-file modification. The narrower physical support and finer-grid interpolation may affect estimates; interpolation does not improve physical resolution. Native/effective spacing, support and policy native_center_linear_v1 are saved in metadata and the checkpoint identity. Prefer shared isotropic EWP processing for the paper comparisons; the fallback is a safeguard, not an equivalent preprocessing protocol.

All estimators use the same unfiltered zero-SVD EWP input, frequency, reference speed, M and regular patch-center stride. AIA retains its distinct window and fitting rule. The fixed baselines reuse compatible saved adaptive mappings if available (including when adaptive is not selected), or share the first newly computed fixed mapping in memory. Fixed checkpoints store compact maps and metadata only, not duplicate feature tables. If one fixed result is already saved and the other is missing without a compatible adaptive checkpoint, extraction is needed again. Estimators/frequencies are sequential; UseParallel is passed to the public APIs. REQ-ML is read-only; no training/recalibration.

With resume=true, identical existing checkpoints are reused. Conflicts never overwrite saved results. Input file identities use path, size and modification time; new baseline inference also records the tracked Git src tree and checks tracked source cleanliness. Adaptive retains its original strict source/model/input identity; if updating REQ-ML changes the src tree, existing adaptive estimates may require a different estimationRun for inference or mask scoring. Saved map plotting does not require model loading. Per-job inference failures are collected before the combined estimate stage throws. run_all stops on a failed stage, preserving successful checkpoints.

## Outputs

Existing Adaptive REQ output: estimates/<estimationRun>/REQ-ML/adaptive_req_full21_unified_pilot_t160_leaf2_v1/<frequency>Hz/M<M>/step<step>/reqml_result.mat and quality_mask_target85_v1.mat.
Baselines: estimates/<estimationRun>/REQ/directional, REQ/intermediate, REQ/diffuse, or AIA/aia_xz_boxcar_v1, with the same frequency/M/step hierarchy and result.mat. Figures in each job's figures directory. The unmasked maps are always available; mask diagnostics only appear when requested. B-mode overlays support lab and legacy EWP acquisitions. Lab uses explicit metadata.map.bmodeXmm/bmodeZmm; legacy uses dinf.dx/dz in meters, the recorded native IQ variable dimensions and EWP's zero-origin coordinate convention. The processed field must lie within the native legacy B-mode grid. Missing or mismatched metadata still skips overlays with a specific reason. IQ movies are inspected using whos only; no reprocessing or image stretching. Maps have common SWS color limits and depth orientation, with invalid pixels gray.

Combined CSVs: analysis/<estimationRun>/multi_<action>_reports/<timestamp>/summary.csv. ROI statistics: multi_roi_reports/<timestamp>/roi_statistics.csv, with estimator, frequency, M, step, ROI, bounds, native valid count, all geometric centers, coverage, mean/median SWS, sample spatial SD and CV. Masked Adaptive REQ is an extra output category (adaptive_req_masked), never a separate inference. Common-support statistics are defined on the intersection of all selected unmasked valid centers, only for complete groups; masked common statistics are deliberately NaN. Mismatched physical patch grids fail rather than interpolate. Coverage denominators include all geometric ROI centers. Empty ROIs remain NaN, SD/CV undefined with fewer than two samples. No truth-based metrics for experimental data.

ROI figures under analysis/<estimationRun>/roi_figures/<timestamp>/ include per-method and per-ROI comparison curves (mean SWS ± spatial SD, CV, coverage; common-support SWS/CV for unmasked methods), independent physical ROI maps and verified B-mode overlays. The saved ROI signature checks selection, ROI bounds, inputs and result file identities before plotting. Re-run ROI analysis when settings/results change. No model loading during plotting. PNG/PDF/FIG defaults; no TIFF unless explicitly requested. SD is spatial variability, not uncertainty of the mean.

## Compatibility and tests

The old local configuration can be preserved; only the two new settings are needed. Adaptive checkpoint paths, mask policy and model cache are unchanged. New ROI CSV schema is long-format (one row per estimator/ROI) rather than before/after columns; existing historical reports are untouched. To generate new plots from old results, first run the new ROI analysis. The previous low-level adaptive-only functions remain available.

Run the unit test from the repository root:
```matlab
addpath("scripts/basic_estimation");
runtests("scripts/basic_estimation/tests/test_multi_estimation.m")
```
These tests use synthetic map structs and do not require models, acquisitions or Curve Fitting Toolbox. Real-data API execution should be verified on the target MATLAB installation.


## Paper upgrade: add Intermediate REQ and regenerate the maps

Use the four frozen acquisition IDs and their original `not_filtered`
processing/estimation run, M=2, step=2. The shared estimator registry
contains Intermediate REQ by default and keeps the existing checkpoint
paths, unfiltered input, ROI bounds and quality mask unchanged. Update both
repositories to their paper branches (REQ-ML `release/paper-unified-v1`, and
this repository `feature/basic-estimation-scripts`). Preserve your local
`basic_estimation_config.m` settings; no edit is required for this workflow.

```matlab
% From scripts/basic_estimation (or add this folder to the MATLAB path).
Eint=run_paper_experimental_estimation(Mode="plan");
% Optional 400-Hz-only pilot for the manuscript maps:
Eint=run_paper_experimental_estimation(Mode="run",FrequenciesHz=400,UseParallel=true);
% All 16 paper acquisition/frequency combinations, including the pilot:
Eint=run_paper_experimental_estimation(Mode="run",UseParallel=true);
Fmaps=run_paper_experimental_maps(Frequency=400,IncludeIndividual=false);
```

The estimation stage defaults to **only** `req_intermediate`; all methods
can still be explicitly selected through the regular dispatcher. It reuses
compatible saved adaptive mappings when available under the existing source
identity contract, otherwise performs extraction for Intermediate REQ only.
No model loading, IQ reprocessing, quality-mask scoring or old baseline
inversion is needed for the default selection. Existing files are never
overwritten. A new paper report records the selected jobs, source geometry
and per-case fixed quantiles; the expected value is checked against the
existing directional and diffuse quantiles and their matched patch centers.
The standard per-acquisition checkpoints are resumable.

The 400-Hz map exporter retains the full, directional-only and diffuse-like-only
variants and adds a REQ Int. column between REQ Dir. and REQ Diff. Native
coordinates, common axes, ROIs, colors and B-mode transparency are unchanged.
Use `PanelMode="directional"` for the compact directional-like figure alone,
`ResolutionDPI=600` for a higher-resolution export, or
`IncludeIntermediate=false` to reproduce the previous seven-column layout.

For the later quantitative stage, rerun the paper ROI analysis so the common
unmasked support includes Intermediate REQ; no inference is needed. Existing
five-method ROI summaries and figures are untouched. The quantitative plotter
uses the shared yellow Intermediate REQ color without changing the prior
panel design:

```matlab
Pexp=run_paper_experimental_analysis(Mode="run",QualityCases=strings(1,0));
Fquant=run_paper_experimental_final_figures(Pexp.Reports);
```

For legacy reports, pass `IncludeIntermediate=false` to both the paper ROI
analysis (or its ReplotOnly mode) and the final quantitative exporter. Never
mix old and new common-support statistics.


### Corrected fixed theoretical REQ quantiles

Update both this branch and REQ-ML `release/paper-unified-v1` before
recomputing the paper baselines. The corrected calibration accounts for
weighted mean removal and the exact discrete spatial window; the new
fixed maps are stored in each REQ estimator's
`matched_window_demean_covariance_v2` subdirectory. Old fixed maps remain
intact and are not reused. The Adaptive REQ, AIA and quality masks keep
their original locations. Compatible saved Adaptive patch mappings can
be reused despite a theory-only source update; the REQ API verifies the
sample identity and spectral geometry.

```matlab
S = run_paper_experimental_estimation(Mode="plan");
S = run_paper_experimental_estimation(Mode="run",UseParallel=true);
disp(S.Quantiles)
```

The default batch now includes all three fixed baselines (directional,
intermediate and diffuse), for the original four paper cases and four
frequencies. Re-run the paper maps and quantitative reports using the new
results; do not copy the old fixed estimators into the new directory.


### Compact quantitative paper panels

After all current fixed-REQ maps have been generated, summarize their saved
ROI maps and the existing Adaptive REQ/AIA/quality-masked maps:

```matlab
Pexp = run_paper_experimental_analysis(Mode="run", ...
    PlotROICurves=false,QualityCases=strings(1,0));
Fquant = run_paper_experimental_final_figures(Pexp.Reports,PaperOnly=true);
disp(Fquant.PerformanceTable)
disp(Fquant.FrequencyPanels)
```

The first command reuses an exactly matching ROI signature if available,
otherwise computes ROI statistics from saved maps only. It does not run
inference or generate signal-quality sidecars. The final-figure function
validates the saved source identities and current theory-calibration
directories before drawing. It exports two otherwise identical 2-by-4
frequency panels: `sws_frequency_comparison_2x4_sd` (spatial SD bars)
and `sws_frequency_comparison_2x4_means` (means only), in vector PDF and PNG.
Rows distinguish directional-like/diffuse-like configurations; columns
separate the two material ROIs per phantom. All panels and both variants
share SWS limits and use the existing rounded mechanical reference bands.
The `experimental_performance_table.csv` is a compact native ROI summary
of distance to band (m/s) / spatial CV (%), and masked retention (%);
the long-format CSV records full precision and finite-frequency counts.
No earlier figures are removed; use `PaperOnly=false` for the existing
supplemental plots.

## Experimental quantiles before masking

Run in the same folder as the final paper figures. The plan checks for
saved Adaptive REQ and fixed REQ estimates without loading models or masks.

```matlab
plan = run_paper_experimental_quantiles();
Q = run_paper_experimental_quantiles(Mode="run",Visible=true);
disp(Q.ByConfiguration)
disp(Q.output_directory)
```

Optional DataRoot, CodeRoot, OutputRoot and Formats follow the other paper
entry points. Each run creates a fresh directory with inputs.csv, a figure
in the SWS panel order and two tables.

- quantiles_by_roi.csv reports the saved directional, intermediate and
  diffuse quantiles, the absolute fixed endpoint gap, and the adaptive
  median and quartiles. Each mean_abs_diff column averages absolute
  patchwise differences from one fixed reference. Percentages compare
  the two endpoints only, with numerical ties reported separately.
  All methods use common valid REQ centers inside the physical ROI before
  masking. Missing support gives zero counts and NaN statistics.
- quantiles_by_configuration.csv compares adaptive medians for matched
  phantom, ROI and frequency groups. The signed change is diffuse-like
  minus directional-like. Acquisitions are not paired pixel by pixel.

The bars show spatial quartiles. The comparisons are descriptive and do
not impose an equivalence threshold or assign a propagation regime.

### Angular spectra on the same pre-mask patches

```matlab
Q = run_paper_experimental_quantiles(Mode="run",IncludeAngular=true,Visible=true);
disp(Q.AngularByConfiguration(:,["geometry","roi","frequency_hz", ...
    "delta_H_theta","delta_A1","delta_A2","delta_A4","delta_median"]))
disp(Q.output_directory)
```

IncludeAngular defaults to false for the original quantile-only workflow.
With this option, the saved Adaptive REQ patch table is mapped by map_iz
and map_ix and checked against the saved quantile predictions. Angular
features and quantiles use exactly the same common valid centers. Missing
predictors or mismatched maps stop the analysis. No inference is repeated.

- experimental_angular_quantiles.pdf and .png show angular entropy, circular
  moment magnitudes of orders 1, 2 and 4, and predicted quantile. Columns
  follow the SWS panels. Points and bars show medians and spatial 25th–75th
  percentiles. The two series are offset slightly for visibility only.
- angular_by_roi.csv contains counts and quartiles for each acquisition,
  frequency and ROI. Empty ROIs have zero common centers and NaN summaries.
- angular_by_configuration.csv contains matched medians and differences.
  Column suffixes 1 and 2 identify directional-like and diffuse-like
  excitation, respectively. Each delta is median 2 minus median 1.
  delta_median refers to the adaptive quantile.
- angular_patches.csv contains coordinates (mm), indices, q_hat and all four
  descriptors per included patch, for inspection of the full distributions.

Larger H_theta indicates more dispersed in-plane angular power. A1 measures
directional imbalance. Opposing waves can have small A1 and large A2.
The measurements do not establish isotropy in three dimensions. Overlapping
patches within an acquisition are spatially correlated.
