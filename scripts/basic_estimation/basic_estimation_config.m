%% Shared settings for the four basic scripts
% Edit this file once, then run each run_*.m independently.
experimentRoot = "/path/to/experiment";
processedRun = "not_filtered_concat";
estimationRun = "adaptive_req_unified_v3";

% Read-only REQ-ML code and trained model artifacts (separate worktrees).
reqmlCodeRoot = fullfile(getenv("HOME"),"local","req-ml-face-normal");
campaignDirectory = fullfile(getenv("HOME"),"local","req-ml","dataset", ...
    "adaptive_req_unified","outputs","campaign_v1");
policyFile = fullfile(campaignDirectory,"quality_mask_v1", ...
    "operating_policy_v1","mask_operating_contract.mat");

frequencies = 400; % numeric vector or "all"
MValues = 2;       % e.g. [1 2 3]
stepPixels = 3;
csGuess = 3;
useParallel = true;
resume = true;     % reuse identical inference/mask results, never overwrite

% Visualization
swsLimits = [1 4]; % m/s; same scale before and after mask
figureFormats = ["png","pdf","fig"];
showBmode = true;
overwriteFigures = true;

% ROI definitions: rows are [xmin xmax zmin zmax], all in physical mm.
% Empty means full FOV only. Use the map figures to select coordinates.
roiNames = strings(0,1);
roiBoundsMm = zeros(0,4);
% Example (replace with your own coordinates):
% roiNames = ["inclusion";"background"];
% roiBoundsMm = [-5 5 20 30; -15 -8 20 30];

C=struct("experiment_root",string(experimentRoot),"processed_run",string(processedRun), ...
    "estimation_run",string(estimationRun),"code_root",string(reqmlCodeRoot), ...
    "policy_file",string(policyFile),"frequencies",frequencies,"M_values",MValues, ...
    "step_pixels",stepPixels,"cs_guess",csGuess,"use_parallel",useParallel, ...
    "resume",resume,"sws_limits",swsLimits,"formats",figureFormats, ...
    "show_bmode",showBmode,"overwrite_figures",overwriteFigures, ...
    "roi_names",roiNames,"roi_bounds_mm",roiBoundsMm);
