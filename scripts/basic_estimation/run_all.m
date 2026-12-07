function result=run_all(requested)
% Execute all configured stages, reusing compatible saved estimates.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
result=struct();
result.estimate=basic_estimation_multi(C,"estimate");
result.mask=basic_estimation_multi(C,"mask");
result.visualize=basic_estimation_multi(C,"visualize");
result.roi=basic_estimation_multi(C,"roi");
result.roi_plot=basic_estimation_multi(C,"roi_plot");
end
