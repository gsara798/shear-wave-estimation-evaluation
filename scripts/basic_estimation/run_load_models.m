%% Preload both released models once for this MATLAB session.
% Run before processing multiple experiments. No experiment files are read.
scriptRoot = string(fileparts(mfilename("fullpath")));
addpath(scriptRoot,"-begin");
basic_estimation_config;
basic_estimation_model_cache(C,LoadQualityMask=true);
