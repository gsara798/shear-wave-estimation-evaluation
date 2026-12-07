function roiResult=run_roi_analysis(requested)
% Optional estimator name(s) or "all"; defaults to basic_estimation_config.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
roiResult=basic_estimation_multi(C,"roi");
end
