function visualizeResult=run_estimation_visualization(requested)
% Optional estimator name(s) or "all"; defaults to basic_estimation_config.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
visualizeResult=basic_estimation_multi(C,"visualize");
end
