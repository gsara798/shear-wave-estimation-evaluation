function label=paper_roi_label(roi)
%PAPER_ROI_LABEL Display only. Keep native keys for joins and saved files.
label=string(roi);
label(label=="hard")="stiff";
label=upper(extractBefore(label,2))+extractAfter(label,1);
end
