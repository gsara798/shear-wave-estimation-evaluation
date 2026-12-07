function C=basic_estimation_settings(requested)
%BASIC_ESTIMATION_SETTINGS Read the local editable config in isolated scope.
if nargin==0,requested=strings(0,1);end
estimators="adaptive_req";applyQualityMask=true;
% Optional quality-plot settings; old local configs remain valid.
signalQualityHarmonicSnrCLim=[-8 8];
signalQualityAmplitudeCLimUM=[];
signalQualityResidualRmsCLimUM=[];
signalQualityRepeatabilityCLimDB=[0 30];
signalQualityInterfaceType="none";
signalQualityInterfaceParametersMm=[];
basic_estimation_config;
[C,~]=basic_estimation_selection(C,estimators,applyQualityMask,requested);
C.signal_quality=struct("snr_clim",signalQualityHarmonicSnrCLim, ...
    "amplitude_clim_um",signalQualityAmplitudeCLimUM,"residual_clim_um",signalQualityResidualRmsCLimUM, ...
    "repeatability_clim",signalQualityRepeatabilityCLimDB, ...
    "interface_type",string(signalQualityInterfaceType),"interface_parameters_mm",signalQualityInterfaceParametersMm);
end
