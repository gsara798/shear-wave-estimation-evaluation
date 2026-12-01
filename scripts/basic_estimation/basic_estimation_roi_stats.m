function T=basic_estimation_roi_stats(Q,C)
%BASIC_ESTIMATION_ROI_STATS Fixed physical rectangles; no ground-truth errors.
names=string(C.roi_names(:));b=double(C.roi_bounds_mm);
assert(size(b,2)==4&&size(b,1)==numel(names)&&all(isfinite(b(:)))&& ...
    all(b(:,2)>b(:,1)&b(:,4)>b(:,3))&&numel(unique(names))==numel(names)&& ...
    ~any(names=="full_fov"),"Invalid ROI definitions.");
[X,Z]=meshgrid(Q.x_mm,Q.z_mm);
parts=cell(numel(names)+1,1);
for k=1:numel(parts)
    if k<=numel(names)
        label=names(k);bounds=b(k,:);use=X>=bounds(1)&X<=bounds(2)&Z>=bounds(3)&Z<=bounds(4);
    else
        label="full_fov";bounds=[min(X(:)),max(X(:)),min(Z(:)),max(Z(:))];use=true(size(X));
    end
    valid=use&logical(Q.original_valid_mask)&isfinite(Q.original_sws_map)&Q.original_sws_map>0;
    keep=use&logical(Q.retained_mask);
    a=double(Q.original_sws_map(valid));v=double(Q.masked_sws_map(keep));
    n=nnz(use);n0=nnz(valid);n1=nnz(keep);
    retained_pct=NaN;if n>0,retained_pct=100*n1/n;end
    parts{k}=table(Q.frequency_hz,Q.M,Q.step_pixels,label,bounds(1),bounds(2),bounds(3),bounds(4), ...
        n,n0,n1,retained_pct,avg(a),avg(v),med(a),med(v),sd(a),sd(v), ...
        'VariableNames',["frequency_hz","M","step_pixels","roi","xmin_mm","xmax_mm","zmin_mm","zmax_mm", ...
        "n_centers","n_valid","n_retained","retained_pct","mean_before_m_s","mean_after_m_s", ...
        "median_before_m_s","median_after_m_s","std_before_m_s","std_after_m_s"]);
end
T=vertcat(parts{:});
end
function y=avg(x)
y=NaN;if ~isempty(x),y=mean(x);end
end
function y=med(x)
y=NaN;if ~isempty(x),y=median(x);end
end
function y=sd(x)
y=NaN;if ~isempty(x),y=std(x,0);end
end
