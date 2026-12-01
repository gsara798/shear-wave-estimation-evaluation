# Shear Wave Estimation Evaluation (SWS-Eval)

Independent MATLAB framework for ROI-based analysis of shear-wave-speed (SWS) maps from any estimator. Does not compute SWS or process acquisitions.

## Quick start

```matlab
cd('/Users/sara/local/shear-wave-estimation-evaluation')
addpath(fullfile(pwd,'src'))
map=swseval.io.loadReqmlResult('/path/to/reqml_result.mat');
rois=[swseval.roi.rectangle('ROI1',Center=[18 24],Size=[7 7],Units='mm'); ...
      swseval.roi.rectangle('ROI2',Center=[30 24],Size=[7 7],Units='mm')];
T=swseval.analyzeROIs(map,rois,OutputDir='results/example');
```

`Center=[x,z]`, `Size=[width,height]`; `Units='pixel'` means **1-based pixel indices of the SWS estimation map**, not raw RF/IQ pixels. ROI boundaries are inclusive at pixel centers. Map axes in mm may be nonuniform but must increase.

## Input contract

An estimator adapter returns a scalar struct with `cs_map` (2-D `[z,x]`), `x_mm` and `z_mm` (physical 1-D axes), `valid_mask` and `metadata`. Invalid/nonpositive SWS are excluded from ROI statistics. ROIs outside the field remain present in outputs with zero valid coverage.

## Figures and statistics

Per-ROI `mean`, `median`, `std`, `CV`, `IQR`, `p05`, `p95`, min/max, valid coverage, selected/valid pixel counts. Overlapping windows are correlated; spatial variation is **not** an uncertainty-of-the-mean estimate. The SWS map and labeled ROIs use the matching palette, font, and export conventions of REQ-ML's figure templates (source palette documented in `docs/theme.md`). Exports PNG, PDF, TIFF. Results use CSV and MAT.

## Package boundaries

- `+io`: estimator adaptors, canonical map validation
- `+roi`: geometry and pixel masks
- `+metrics`: robust descriptive statistics
- `+viz`: reusable visual templates
- `+analysis`: frequency/model comparisons (planned)

Run `runtests('tests')` after adding `src` to the MATLAB path.

Not yet a publication-level uncertainty-analysis tool. No model-specific fields required and no training/test data accessed.


## Multi-frequency, multi-model ROI analysis

`swseval.analyzeSweep` applies a **single fixed ROI definition** to all
available REQ-ML predictions with layout
`estimates/<run>/REQ-ML/<model>/<frequency>Hz/M<M>/reqml_result.mat`.
Physical ROI coordinates in millimeters are recommended for comparisons
across maps with different spatial sampling.

```matlab
cd('/Users/sara/local/shear-wave-estimation-evaluation')
addpath(fullfile(pwd,'src'))
root="/Users/sara/local/experimental-data-reorganized/2026-02-19/2026Feb19_inc_sp/estimates/lowpass_1ms";
rois=[
 swseval.roi.rectangle("ROI1",Center=[18 24],Size=[7 7],Units="mm")
 swseval.roi.rectangle("ROI2",Center=[18 10],Size=[7 7],Units="mm")
];
T=swseval.analyzeSweep(rois,EstimatesRoot=root, ...
 Models=["candidate","candidate10"],Frequencies=[300 400 500 600], ...
 MValues=[2 3],SWSColorLimits=[1 4],ContinueOnMissing=true);
```

Outputs are written to `<EstimatesRoot>/evaluation/roi_analysis`:
`roi_statistics_all.csv`, `roi_sweep.mat`, per-file ROI-overlay maps,
and SWS-versus-frequency figures for each model/M. Curves show ROI **mean +/- spatial standard deviation** (not confidence intervals; neighboring windows are correlated). The x-axis shows only requested frequencies and the y-axis uses two decimals by default. Set `FrequencyYLim=[1 4]` to enforce the same vertical scale across models, or `YDecimals=1` for one decimal. SWS map colorbars use one decimal. Figure titles are disabled by default. Summary files use `roi_mean_std_vs_frequency_<model>_M<M>`; map overlays use `sws_map_with_rois_<model>_M<M>_<frequency>Hz`. Missing files are reported,
not silently filled in. To generate just tables without overlay maps,
use `ExportMaps=false`.


### Combined M comparison

By default, `swseval.analyzeSweep` also exports a **separate plot for each
ROI and model**, overlaying every requested M with a legend (`M=1`,
`M=1.5`, etc.). The y value is mean SWS; error bars are the within-ROI
spatial standard deviation. M curves use the canonical paperTheme colors
(blue, red, green, purple, teal, orange). The frequency ticks match
`Frequencies`, the y limits follow `FrequencyYLim`, and no title is
drawn. Outputs are named
`figures/roi_mean_std_vs_frequency_by_M_<model>_<ROI>.{png,pdf,tiff}`.

Use `PlotCombinedM=false` to disable these plots, or call
`swseval.viz.plotROICombinedM(T,OutputDir="...",Frequencies=[300 400 500 600],MValues=[1 1.5 2 3],YLim=[1 4])`
on an existing sweep table without reloading estimation files.


### ROI geometry in CSV outputs

Both `roi_statistics.csv` and `roi_statistics_all.csv` include the ROI
`center_x`, `center_z`, `width`, `height`, and requested
`xmin`, `xmax`, `zmin`, `zmax` coordinates in the input `units`
(`mm` or `pixel`). Columns `selected_xmin_mm`,
`selected_xmax_mm`, `selected_zmin_mm`, and `selected_zmax_mm`
record the physical extent of the **actual selected pixel centers** in the
output map. These can differ slightly from the requested boundaries because
of discrete spatial sampling. All selected-extents are NaN if the ROI
selects zero pixels.

## Reproducible experimental studies

- [REQ-ML SP phantom comparison (M=2)](studies/reqml_sp_comparison/README.md): reproducible 5-arm comparison (raw/filtered reduced16, filtered-v2, candidate10, candidate) across the February 2026 `*_sp` acquisitions. Study scripts orchestrate EWP IQ processing, REQ-ML inference, and SWS-Eval ROI/figure analysis while preserving the original per-experiment outputs and resumable checkpoints. Study-specific code is deliberately outside `src/+swseval`.

- [REQ-ML frequency-dependent bias in 3D k-Wave](studies/reqml_frequency_bias_kwave/README.md): planned controlled homogeneous and bilayer simulations using facing x-driven disks, 50×50 mm observation FOV and 0.2 mm x/z sampling. Includes safe preflight, per-run configuration generation, gated single-run execution and an explicit custom-run-to-wavefield-sample converter. No completed 3-D simulations yet; the bilayer + opposed-source combination still needs validated solver support.

## Generic experimental estimation entry points

[Basic estimation scripts](scripts/basic_estimation/README.md) orchestrate read-only REQ-ML Unified V3 inference, frozen quality masking, visualization and descriptive ROIs for any compatible EWP sample. No estimator algorithm is implemented in SWS-Eval.
