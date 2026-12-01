%% run estimation (edit basic_estimation_config.m first)
scriptRoot = string(fileparts(mfilename("fullpath")));
addpath(scriptRoot,"-begin");
basic_estimation_config;
estimateResult = basic_estimation_execute(C,"estimate");
