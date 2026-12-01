%% run roi analysis (edit basic_estimation_config.m first)
scriptRoot = string(fileparts(mfilename("fullpath")));
addpath(scriptRoot,"-begin");
basic_estimation_config;
roiResult = basic_estimation_execute(C,"roi");
