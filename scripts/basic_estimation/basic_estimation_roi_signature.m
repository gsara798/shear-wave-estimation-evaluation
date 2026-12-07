function signature=basic_estimation_roi_signature(J,C)
%BASIC_ESTIMATION_ROI_SIGNATURE Refuse stale ROI plots after a config or file change.
ids=cell(height(J),1);
for k=1:height(J)
    j=J(k,:);
    ids{k}=struct("input",basic_estimation_input_id(j,C),"estimator",j.estimator, ...
        "estimate",basic_estimation_file_id(j.estimate_file));
    if C.apply_quality_mask&&j.estimator=="adaptive_req"
        ids{k}.mask=basic_estimation_file_id(j.mask_file);
    end
end
signature=struct("ids",{ids},"roi_names",string(C.roi_names(:)), ...
    "roi_bounds_mm",double(C.roi_bounds_mm),"mask",C.apply_quality_mask);
end
