function roiPlotResult=run_roi_visualization(requested)
% Optional estimator name(s) or "all"; defaults to basic_estimation_config.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
roiPlotResult=basic_estimation_multi(C,"roi_plot");
end
