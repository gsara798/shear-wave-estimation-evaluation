function estimateResult=run_estimation(requested)
% Optional estimator name(s) or "all"; defaults to basic_estimation_config.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
estimateResult=basic_estimation_multi(C,"estimate");
end
