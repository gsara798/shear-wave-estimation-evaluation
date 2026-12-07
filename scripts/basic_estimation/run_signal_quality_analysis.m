function S=run_signal_quality_analysis(requested)
%RUN_SIGNAL_QUALITY_ANALYSIS Independent native/patch signal quality analysis.
% First create signal_quality.mat with EWP run_signal_quality.
% Reads the existing basic config; optional estimator selection as usual.
if nargin==0,requested=strings(0,1);end
C=basic_estimation_settings(requested);
S=basic_signal_quality_analysis(C);
end
