function C=basic_estimation_settings(requested)
%BASIC_ESTIMATION_SETTINGS Read the local editable config in isolated scope.
if nargin==0,requested=strings(0,1);end
estimators="adaptive_req";applyQualityMask=true;
basic_estimation_config;
[C,~]=basic_estimation_selection(C,estimators,applyQualityMask,requested);
end
