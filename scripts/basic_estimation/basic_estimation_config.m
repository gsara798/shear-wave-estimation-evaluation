%% Shared settings for experimental estimators
% Edit this file once, then run each run_*.m independently.
experimentRoot = "/path/to/experiment";
processedRun = "not_filtered_concat";
estimationRun = "adaptive_req_v1";

% Select a subset, or "all". Existing local configs default to adaptive_req.
estimators = "adaptive_req"; % ["adaptive_req","req_directional","req_diffuse","aia"]
applyQualityMask = true; % adaptive REQ only

% Published REQ-ML source and portable trained-model bundle.
reqmlCodeRoot = fullfile(getenv("HOME"),"local","req-ml-paper");
modelDirectory = fullfile(reqmlCodeRoot,"models","adaptive_req_v1","bundle");
verifyHashes = false; % true for an explicit SHA-256 integrity audit

frequencies = 400; % numeric vector or "all"
MValues = 2;       % e.g. [1 2 3]
stepPixels = 3;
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
    "model_directory",string(modelDirectory),"verify_hashes",verifyHashes, ...
    "frequencies",frequencies,"M_values",MValues, ...
    "step_pixels",stepPixels,"use_parallel",useParallel, ...
    "resume",resume,"sws_limits",swsLimits,"formats",figureFormats, ...
    "show_bmode",showBmode,"overwrite_figures",overwriteFigures, ...
    "roi_names",roiNames,"roi_bounds_mm",roiBoundsMm);
