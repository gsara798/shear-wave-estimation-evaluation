function T=basic_estimation_comparison_roi(views,C,complete)
%BASIC_ESTIMATION_COMPARISON_ROI Native and common-unmasked physical support.
% complete=false suppresses common statistics for incomplete method groups.
names=string(C.roi_names(:));b=double(C.roi_bounds_mm);
assert(size(b,2)==4&&size(b,1)==numel(names)&&all(isfinite(b(:)))&& ...
    all(b(:,2)>b(:,1)&b(:,4)>b(:,3))&&numel(unique(names))==numel(names)&& ...
    ~any(names=="full_fov"),"Invalid ROI definitions.");
Q0=views{1};[X,Z]=meshgrid(Q0.x_mm,Q0.z_mm);common=true(size(X));
for i=1:numel(views)
    Q=views{i};
    assert(numel(Q.x_mm)==numel(Q0.x_mm)&&numel(Q.z_mm)==numel(Q0.z_mm)&& ...
        all(abs(Q.x_mm(:)-Q0.x_mm(:))<1e-9)&&all(abs(Q.z_mm(:)-Q0.z_mm(:))<1e-9), ...
        "Patch centers differ. Do not compare or interpolate silently.");
    common=common&logical(Q.original_valid_mask)&isfinite(Q.original_sws_map)&Q.original_sws_map>0;
end
T=table();
for i=1:numel(views)
    Q=views{i};nStages=1+double(Q.has_quality_mask);
    for stage=1:nStages
        estimator=Q.estimator;map=Q.original_sws_map;
        valid=Q.original_valid_mask&isfinite(map)&map>0;
        if stage==2
            estimator="adaptive_req_masked";map=Q.masked_sws_map;valid=Q.retained_mask;
        end
        for k=1:numel(names)+1
            if k<=numel(names)
                roi=names(k);bounds=b(k,:);use=X>=bounds(1)&X<=bounds(2)&Z>=bounds(3)&Z<=bounds(4);
            else
                roi="full_fov";bounds=[min(X(:)) max(X(:)) min(Z(:)) max(Z(:))];use=true(size(X));
            end
            v=map(use&valid);n=nnz(use);nv=numel(v);
            cov=NaN;if n>0,cov=100*nv/n;end
            [mu,med,sd,cv]=stats(v);
            commonN=NaN;commonMu=NaN;commonMed=NaN;commonSD=NaN;commonCV=NaN;commonCoverage=NaN;
            if complete&&stage==1
                w=map(use&common);commonN=numel(w);[commonMu,commonMed,commonSD,commonCV]=stats(w);
                if n>0,commonCoverage=100*commonN/n;end
            end
            T=[T;table(Q.frequency_hz,Q.M,Q.step_pixels,estimator,roi,bounds(1),bounds(2),bounds(3),bounds(4), ...
                n,nv,cov,mu,med,sd,cv,commonN,commonCoverage,commonMu,commonMed,commonSD,commonCV, ...
                'VariableNames',["frequency_hz","M","step_pixels","estimator","roi","xmin_mm","xmax_mm","zmin_mm","zmax_mm", ...
                "n_centers","n_valid","coverage_pct","mean_sws_m_s","median_sws_m_s","sd_sws_m_s","cv_pct", ...
                "n_common","common_coverage_pct","common_mean_sws_m_s","common_median_sws_m_s","common_sd_sws_m_s","common_cv_pct"])]; %#ok<AGROW>
        end
    end
end
end
function [mu,med,sd,cv]=stats(v)
mu=NaN;med=NaN;sd=NaN;cv=NaN;
if ~isempty(v),mu=mean(v);med=median(v);end
if numel(v)>1,sd=std(v,0);if mu>0,cv=100*sd/mu;end,end
end
