# Basic experimental estimation: multiple estimators

Edit `basic_estimation_config.m` for the experiment, processing and estimation run, frequencies, M, step, paths, physical ROI bounds and figure formats. Add the following to an existing local config (before or after the C struct definition):
```matlab
estimators = "all"; % or ["adaptive_req","req_directional","req_diffuse","aia"]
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
- req_diffuse: same API, FieldType="Diffuse3D".
- aia: published reqml.predictAiaSWS, aia_xz_boxcar_v1, the k-Wave baseline (boxcar, 180 angles, reference speed 3 m/s, no smoothing; requires Curve Fitting Toolbox; automatically handles anisotropic experimental samples). No ML model. Retains patch fit diagnostics. All-invalid fits fail explicitly.

On already isotropic input, experimental AIA calls the published API unchanged. If abs(dx-dz)>1e-9*max(dx,dz), it keeps the native patch-center grid and window pixel count, interpolating real and imaginary displacement components onto the inscribed physical square at min(dx,dz). No extrapolation, decimation, SWS-map interpolation or source-file modification. The narrower physical support and finer-grid interpolation may affect estimates; interpolation does not improve physical resolution. Native/effective spacing, support and policy native_center_linear_v1 are saved in metadata and the checkpoint identity. Prefer shared isotropic EWP processing for the paper comparisons; the fallback is a safeguard, not an equivalent preprocessing protocol.

All estimators use the same unfiltered zero-SVD EWP input, frequency, reference speed, M and regular patch-center stride. AIA retains its distinct window and fitting rule. The fixed baselines reuse compatible saved adaptive mappings if available (including when adaptive is not selected), or share the first newly computed fixed mapping in memory. Fixed checkpoints store compact maps and metadata only, not duplicate feature tables. If one fixed result is already saved and the other is missing without a compatible adaptive checkpoint, extraction is needed again. Estimators/frequencies are sequential; UseParallel is passed to the public APIs. REQ-ML is read-only; no training/recalibration.

With resume=true, identical existing checkpoints are reused. Conflicts never overwrite saved results. Input file identities use path, size and modification time; new baseline inference also records the tracked Git src tree and checks tracked source cleanliness. Adaptive retains its original strict source/model/input identity; if updating REQ-ML changes the src tree, existing adaptive estimates may require a different estimationRun for inference or mask scoring. Saved map plotting does not require model loading. Per-job inference failures are collected before the combined estimate stage throws. run_all stops on a failed stage, preserving successful checkpoints.

## Outputs

Existing Adaptive REQ output: estimates/<estimationRun>/REQ-ML/adaptive_req_full21_unified_pilot_t160_leaf2_v1/<frequency>Hz/M<M>/step<step>/reqml_result.mat and quality_mask_target85_v1.mat.
Baselines: estimates/<estimationRun>/REQ/directional, REQ/diffuse, or AIA/aia_xz_boxcar_v1, with the same frequency/M/step hierarchy and result.mat. Figures in each job's figures directory. The unmasked maps are always available; mask diagnostics only appear when requested. B-mode overlays support lab and legacy EWP acquisitions. Lab uses explicit metadata.map.bmodeXmm/bmodeZmm; legacy uses dinf.dx/dz in meters, the recorded native IQ variable dimensions and EWP's zero-origin coordinate convention. The processed field must lie within the native legacy B-mode grid. Missing or mismatched metadata still skips overlays with a specific reason. IQ movies are inspected using whos only; no reprocessing or image stretching. Maps have common SWS color limits and depth orientation, with invalid pixels gray.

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
