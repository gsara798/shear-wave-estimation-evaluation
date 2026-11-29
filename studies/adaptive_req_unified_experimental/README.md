# Unified Adaptive REQ experimental development evaluation

Independent study comparing saved original Full21 V1 with the new
unified 120-geometry, 160-tree, leaf-2 development model. No new IQ
processing, spatial filtering, quality mask, model fitting or tuning.
No old outputs are overwritten. Historical V1 is read, not inferred
through the new V3 feature extractor. These previously inspected
experiments are development evaluation, not blind external TEST.

## Setup and first run

Pull SWSEval branch feature/adaptive-req-final-experimental-20261117
and REQ-ML code worktree feature/kwave-face-normal-control.
Start in MATLAB (original data and code worktree may be separate):

~~~matlab
cd("/Users/sara/local/shear-wave-estimation-evaluation")
addpath(fullfile(pwd,"studies","adaptive_req_unified_experimental"))
argsE={"MValues",2,"StepPixels",3,"FrequenciesHz",[300 400 500 600]};
E=run_01_estimate_sws(argsE{:},Mode="plan");
E=run_01_estimate_sws(argsE{:},Mode="run",UseParallel=true);
R=run_02_analyze_rois(argsE{:},Mode="run");
F=run_03_plot_maps(argsE{:},Mode="run");
P=run_04_plot_sws_vs_frequency(StatisticsFile=R.statistics_file);
~~~

All eight acquisitions: 5% and 10% homogeneous, bilayer and inclusion,
SP and four-side clustered (rswe). Defaults M=2, step=3, 300/400/500/600
Hz, guess speed 3 m/s. For a pilot use SelectedCaseIDs and FrequenciesHz
in argsE. For the full sweep change MValues to [1 2 3] and reuse outputs.
DataRoot, ReqMLCodeRoot and ModelFile may be overridden. By default
data root and V3 code root are sibling experimental-data-reorganized
and req-ml-face-normal, and the model is under sibling req-ml /
dataset/adaptive_req_unified/outputs/campaign_v1/training_regressor_v2/
pilot_t160_leaf2_v1/model_bundle.mat. Use the same explicit code root
in the frequency plot if overridden.

## Input and output

EWP input: processed/adaptive_req_final_unfiltered_v1/<Hz>Hz/
wavefield_sample.mat with processing_manifest.json and run_config.json.
Checks no spatial filter, donut disabled and SVD modes removed=0.
The V1 estimate is read from estimates/adaptive_req_final_experimental_v1/
REQ-ML/adaptive_req_full21_unfiltered_v1/<Hz>Hz/M<M>/step3/reqml_result.mat.
Unified writes to a new estimates/adaptive_req_unified_experimental_v1/
REQ-ML/adaptive_req_full21_unified_pilot_t160_leaf2_v1/<Hz>Hz/M<M>/
step<step>/reqml_result.mat. Reuse only if model and input identity
match (file size/date, not cryptographic hash). Missing samples and
failed jobs are reported. Missing V1 does not prevent Unified inference
but prevents paired analysis; do not silently substitute step5.

All reports are under DataRoot/analysis/adaptive_req_unified_experimental_v1:
- estimation_reports/<timestamp>/estimation_summary.csv
- roi_reports/<timestamp>/roi_statistics.csv, paired_roi_changes.csv,
  frequency_slopes.csv, input_manifest.csv, roi_analysis.mat
- map_reports/<timestamp>/.../sws, quantile, sws_bmode, with figure and
  saturation manifests (B-mode only when the historical loader verifies
  its physical grid against the processed acquisition).
- frequency_figures in the ROI report directory.

ROIs come from the original adaptive_req_final_case_rois helper and
QMV2 manifest, including only central, soft/hard or inclusion_core/
background_ref, depending on phantom. Paired metrics use common-valid
physical centers at each frequency/M; model-specific coverage and
common counts are reported separately. No equality of historical and
new spectral features is imposed. Missing pairs are reported, not
fabricated. SWS mean, median, spatial SD, CV, IQR and p05/p95, median q,
and paired SWS/q changes are saved. Frequency slope is descriptive
linear regression, not a viscoelastic fit. The number of matched
centers may vary across frequency; inspect the reported counts.
Neither SWS differences nor q differences are ground-truth errors.

Figures use reqml.viz.figureTheme, mapColormap, applyFigureStyle,
applyAxisConfig, applyColorbarConfig and exportFigure from V3.
Maps use fixed SWS [1.5,3.5] m/s and q [0,1] with configurable limits.
Differences are Unified minus V1, not accuracy improvements.
PNG/PDF use the same display limits; PDF uses image export to preserve
transparency. Frequency curves use soft=red, hard=blue from the paper
palette, V1 dashed circles, Unified solid squares, and spatial SD
error bars (not SEM or CI). Missing frequencies are not interpolated.

Mechanical reference is disabled by default. To explicitly show the
approximate published text envelopes (not exact SLS measurements):

~~~matlab
P=run_04_plot_sws_vs_frequency(StatisticsFile=R.statistics_file,UseApproximateReference=true);
~~~

Alternatively provide ReferenceCSV with frequency_hz, material (soft/hard),
lower_m_s, upper_m_s from the independent six-specimen SLS extrema.
No MAPE without independent truth. Use different OutputDirectory for
alternative frequency render settings if retaining both versions.

MATLAB runtime and private workstation files have not been inspected.
Run plan, one-case pilot, then all cases; check input_manifest and
estimation_summary before interpreting plots.
