function C=paper_experimental_config(o)
%PAPER_EXPERIMENTAL_CONFIG Shared frozen inference geometry for paper cases.
% Case-specific paths and ROIs come exclusively from paper_experimental_cases.
arguments
    o.Estimators (1,:) string = "all"
    o.IncludeIntermediate (1,1) logical = true
    o.FrequenciesHz (1,:) double = 300:100:600
    o.CodeRoot (1,1) string = ""
end
assert(~isempty(o.FrequenciesHz)&&all(ismember(o.FrequenciesHz,300:100:600))&& ...
    numel(unique(o.FrequenciesHz))==numel(o.FrequenciesHz),"Select unique paper frequencies (300:100:600).");
C=basic_estimation_settings(o.Estimators);
if ~o.IncludeIntermediate,C.estimators(C.estimators=="req_intermediate")=[];end
assert(~isempty(C.estimators),"No selected paper estimators.");
if o.CodeRoot~="",C.code_root=o.CodeRoot;end
C.processed_run="not_filtered";C.estimation_run="not_filtered";
C.frequencies=o.FrequenciesHz;C.M_values=2;C.step_pixels=2;
C.apply_quality_mask=true;
end
