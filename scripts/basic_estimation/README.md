# Basic experimental estimation
Generic scripts for EWP processed samples, independent of the historical phantom study manifests and ROIs. REQ-ML is a read-only dependency; nothing here trains a model, modifies acquisition data or recalibrates the mask.

Edit basic_estimation_config.m once, then run:
1. run_estimation.m — Published Adaptive REQ v1 SWS and saved features/quantile.
2. run_quality_mask.m — frozen validation classifier/cutoff, no repeat inference.
3. run_visualization.m — original SWS, masked SWS, quantile, risk and binary mask; optional lab B-mode overlay using its own explicitly saved physical axes.
4. run_roi_analysis.m — full-FOV and optional fixed rectangular physical ROIs in mm, descriptive means/medians/spatial SD and coverage. Empty ROIs are retained as zero centers and NaN statistics.
5. run_roi_visualization.m — plot saved ROI statistics versus frequency and draw ROI rectangles on the saved SWS maps and, where available, physically aligned B-mode.

Defaults: 400 Hz, M=2, stride=3; the release fixes the guess at 3 m/s. Set experimentRoot, processedRun, estimationRun, frequencies and paths in the shared configuration. No user-specific raw data stored in Git. Choose different estimationRun if processing inputs or estimation settings change; existing results are never overwritten. Figures may be regenerated without inference.

Use the published REQ-ML worktree (default `~/local/req-ml-paper`) and its portable `models/adaptive_req_v1/bundle` containing regressor.mat, quality_mask.mat, operating_spec.mat and manifest.json. No training campaign or development policy file is needed. The public loader validates the release; set verifyHashes=true for an explicit SHA-256 audit. Estimation calls reqml.predictAdaptiveSWS; masking calls reqml.applyQualityMask on saved estimates. Both stages share a session-local model cache. Without preloading, estimation initially loads only the regressor and the first mask stage upgrades the cache to the full bundle. It does not repeat inference. The adapter only exposes the public maps in the existing plot/ROI format.

The pipeline records the Git src tree identity and rejects uncommitted tracked src changes. Resume verifies the source tree, input and model file identities (path, size and modification time), and mask provenance. The new default estimationRun is adaptive_req_v1: old development V3 estimates cannot be reused under this release contract. The policy remains adaptive_req_unified_mask_target85_v1 (frozen cutoff 0.35090525793650784); 85% is validation retention, not a target for new acquisitions. Unfiltered and zero SVD inputs are required; the effective EWP manifest is checked. No ground-truth errors computed.

Outputs: estimates/<estimationRun>/REQ-ML/<model>/<frequency>Hz/M<M>/step<step>/reqml_result.mat and quality_mask_target85_v1.mat, figures in the same job directory. Reports are under analysis/<estimationRun>/<action>_reports/<timestamp>. Figures use depth increasing downward, same SWS color scale before/after, NaN shown gray. B-mode overlay skipped if physical coordinates are unavailable. Spatial SD is descriptive, not uncertainty of mean.

Validation: scripts statically checked against the published Adaptive REQ v1 API; unit tests cover the saved-map adapter and ROI statistics. MATLAB real-data execution and local artifact identities must be verified on the target workstation.

The visualization script exports editable MATLAB FIG via savefig, in addition to the reviewed REQ-ML PNG/PDF/TIFF exporter. The original and masked maps use the same scale.

When a lab B-mode with saved physical coordinates is available, visualization exports `sws_original_bmode`, `sws_masked_bmode`, and `sws_before_after_bmode` with identical SWS limits, depth orientation, B-mode background and overlay opacity. Invalid or rejected estimates are transparent rather than zero-valued. Rerun visualization only to generate these figures.

## ROI figures

After `run_roi_analysis`, run `run_roi_visualization` with the same configuration. The latest ROI CSV must cover the selected frequencies, M, stride and ROI bounds; rerun ROI analysis if these change. Named ROIs are plotted instead of full FOV (full FOV is used only when no named ROI is configured). Inclusion/hard ROIs are blue and background/soft ROIs red. Mean SWS ± spatial sample SD and spatial CV are exported separately before/after masking with matched axes; retention uses the number of all ROI centers as denominator. SD and CV are not plotted for fewer than two valid/retained centers. The script also generates independent before/after SWS maps and optional B-mode with physical ROI rectangles for every selected job. No model loading or inference occurs. Exports and a copy of the plotted table go under `analysis/<estimationRun>/roi_figures/<timestamp>/`, in the configured figure formats. Missing B-mode is warned and skipped; no physical axes are invented.

## Reusing models across experiments

Run `run_load_models` once after opening MATLAB to preload the regressor and classifier into the persistent `basic_estimation_model_cache`. Then run estimation and masking normally for any number of experiments, changing only the experiment configuration. Cache reuse is independent of frequency, M, stride, experiment and ROIs. Code-root/source-tree or bundle artifact path/size/modification-time changes invalidate the cache; setting verifyHashes=true upgrades an unaudited bundle via the public loader. The cache survives ordinary `clear`/`clearvars` in the workspace but not MATLAB restart, `clear all`, `clear functions`, or clearing/editing the cache function. Use `clear basic_estimation_model_cache` to release the cached reference explicitly. Parallel worker transfer may still occur during inference; preloading avoids repeated disk deserialization on the client, not all worker data transfer. Both models occupy memory for the session. Visualization and ROI analysis never load models. Saved inference and mask provenance contracts are unchanged.
