%% Plot saved ROI statistics and ROI locations (no model loading)
scriptRoot = string(fileparts(mfilename("fullpath")));
addpath(scriptRoot,"-begin");
basic_estimation_config;
roiPlotResult = basic_estimation_plot_roi_stats(C);
