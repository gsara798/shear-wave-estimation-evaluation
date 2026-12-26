function [T,centers]=paper_experimental_quantile_stats(A,fixed,names,bounds)
%PAPER_EXPERIMENTAL_QUANTILE_STATS Compare saved q values before masking.
% Each ROI uses the same valid patch centers for all REQ methods.
% Empty support is explicit. No tolerance for "similarity" is assumed.
% Return map indices so angular analyses use this exact support.
names=string(names(:));
assert(isequal(size(bounds),[numel(names) 4])&&all(isfinite(bounds),"all")&& ...
    all(bounds(:,1)<bounds(:,2)&bounds(:,3)<bounds(:,4)),"Invalid ROI bounds.");
[X,Z]=meshgrid(A.x_mm,A.z_mm);
q=double(A.q_map);
assert(isequal(size(q),size(X),size(A.valid_mask)));
ok=logical(A.valid_mask)&isfinite(q);
assert(all(q(ok)>=0&q(ok)<=1),"Adaptive quantile outside [0,1].");
keys=["req_directional","req_intermediate","req_diffuse"];
v=nan(size(keys));
for k=1:numel(keys)
    F=fixed.(keys(k));
    assert(isequal(A.x_mm(:),F.x_mm(:))&&isequal(A.z_mm(:),F.z_mm(:))&& ...
        isequal(size(F.valid_mask),size(q)),"paper:Centers","Mismatched REQ centers.");
    ok=ok&logical(F.valid_mask);
    v(k)=F.metadata.fixed_quantile;
end
assert(all(isfinite(v)&v>=0&v<=1)&&abs(v(2)-mean(v([1 3])))<1e-12, ...
    "paper:Theory","Inconsistent fixed REQ quantiles.");
n=numel(names);
centers=cell(n,1);
T=table(names,zeros(n,1),zeros(n,1),'VariableNames',["roi","n_centers","n_common"]);
T.q_directional=repmat(v(1),n,1);
T.q_intermediate=repmat(v(2),n,1);
T.q_diffuse=repmat(v(3),n,1);
T.fixed_gap=abs(T.q_diffuse-T.q_directional);
cols=["q25","q_median","q75","mean_abs_diff_directional","mean_abs_diff_intermediate","mean_abs_diff_diffuse", ...
    "pct_closer_directional","pct_tied","pct_closer_diffuse"];
stats=nan(n,numel(cols));
for i=1:n
    b=bounds(i,:);
    in=X>=b(1)&X<=b(2)&Z>=b(3)&Z<=b(4);
    centers{i}=find(in&ok);
    y=q(centers{i});y=y(:);
    T.n_centers(i)=nnz(in);T.n_common(i)=numel(y);
    if isempty(y),continue;end
    d=abs(y-v);
    delta=d(:,1)-d(:,3);
    tol=eps(max(1,max(abs(v))));
    stats(i,:)=[reshape(prctile(y,[25 50 75]),1,[]),mean(d,1), ...
        100*mean([delta < -tol,abs(delta)<=tol,delta > tol],1)];
end
T=[T array2table(stats,'VariableNames',cols)];
end
