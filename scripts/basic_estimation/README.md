# Basic experimental estimation
Generic scripts for EWP processed samples, independent of the historical phantom study manifests and ROIs. REQ-ML is a read-only dependency; nothing here trains a model, modifies acquisition data or recalibrates the mask.

Edit basic_estimation_config.m once, then run:
1. run_estimation.m — Unified V3 SWS and saved features/quantile.
2. run_quality_mask.m — frozen validation classifier/cutoff, no repeat inference.
3. run_visualization.m — original SWS, masked SWS, quantile, risk and binary mask; optional lab B-mode overlay using its own explicitly saved physical axes.
4. run_roi_analysis.m — full-FOV and optional fixed rectangular physical ROIs in mm, descriptive means/medians/spatial SD and coverage. Empty ROIs are retained as zero centers and NaN statistics.

Defaults: 400 Hz, M=2, stride=3, guess=3 m/s. Set experimentRoot, processedRun, estimationRun, frequencies and paths in the shared configuration. No user-specific raw data stored in Git. Choose different estimationRun if processing inputs or estimation settings change; existing results are never overwritten. Figures may be regenerated without inference.

The inference code checks tracked REQ-ML src and the development loader against reviewed V3 commit 5c0e63d3dab9b996b9cbd7d05df899bb57794bff (git diff). Use an unchanged code worktree. No changes to REQ-ML. The frozen contract determines the regressor and classifier paths and checks file size/timestamp identities. Models are local artifacts, not included in this repository. The policy is adaptive_req_unified_mask_target85_v1, read from mask_operating_contract.mat. 85% is validation retention, not a target for new acquisitions. The mask rejects invalid SWS, nonfinite predictors or scores exceeding the frozen cutoff. Unfiltered and zero SVD inputs required; check effective EWP manifest as well as run settings. No ground-truth errors computed.

Outputs: estimates/<estimationRun>/REQ-ML/<model>/<frequency>Hz/M<M>/step<step>/reqml_result.mat and quality_mask_target85_v1.mat, figures in the same job directory. Reports are under analysis/<estimationRun>/<action>_reports/<timestamp>. Figures use depth increasing downward, same SWS color scale before/after, NaN shown gray. B-mode overlay skipped if physical coordinates are unavailable. Spatial SD is descriptive, not uncertainty of mean.

Validation: scripts statically checked against the reviewed V3 and existing frozen-policy application APIs. MATLAB real-data execution and local artifact identities must be verified on the target workstation.

The visualization script exports editable MATLAB FIG via savefig, in addition to the reviewed REQ-ML PNG/PDF/TIFF exporter. The original and masked maps use the same scale.

When a lab B-mode with saved physical coordinates is available, visualization exports `sws_original_bmode`, `sws_masked_bmode`, and `sws_before_after_bmode` with identical SWS limits, depth orientation, B-mode background and overlay opacity. Invalid or rejected estimates are transparent rather than zero-valued. Rerun visualization only to generate these figures.
