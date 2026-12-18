function source=basic_estimation_find_roi_report(J,C,root)
%BASIC_ESTIMATION_FIND_ROI_REPORT Select only an exact current ROI signature.
signature=basic_estimation_roi_signature(J,C);
d=dir(fullfile(root,"multi_roi_reports","*","roi_signature.mat"));
[~,ix]=sort(string({d.folder}),"descend");source="";
for k=ix(:)'
    L=load(fullfile(d(k).folder,d(k).name),"signature");
    candidate=fullfile(d(k).folder,"roi_statistics.csv");
    if isequaln(L.signature,signature)&&isfile(candidate)
        source=string(candidate);return
    end
end
end
