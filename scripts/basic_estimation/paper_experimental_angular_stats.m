function [T,P]=paper_experimental_angular_stats(A,Q,centers)
%PAPER_EXPERIMENTAL_ANGULAR_STATS Recover angular predictors on REQ support.
% Q and centers are the matched outputs of paper_experimental_quantile_stats.
% Never assume the patch table is in MATLAB map linear-index order.
[names,fields]=paper_experimental_angular_descriptors();
E=A.patch_examples;
assert(all(ismember(["map_iz","map_ix",fields],string(E.Properties.VariableNames))), ...
    "paper:AngularFields","Saved patch table lacks angular predictors or map indices.");
sz=size(A.q_map);
idx=sub2ind(sz,double(E.map_iz),double(E.map_ix));
assert(height(E)==numel(A.q_map)&&numel(unique(idx))==height(E), ...
    "paper:AngularGrid","Expected a unique saved patch for every map location.");
q=double(A.patch_predictions.q_pred(:));
assert(isequaln(q,reshape(double(A.q_map(idx)),[],1)), ...
    "paper:AngularAlignment","Saved patch predictions and quantile map differ.");
row=zeros(sz);row(idx)=(1:height(E))';
values=double(E{:,cellstr(fields)});
assert(isequal(size(values),[height(E),numel(names)]),"Invalid angular feature shape.");
T=Q(:,["roi","n_centers","n_common","q25","q_median","q75"]);
for name=names
    T.(name+"_p25")=nan(height(T),1);
    T.(name+"_median")=nan(height(T),1);
    T.(name+"_p75")=nan(height(T),1);
end
parts=cell(height(T),1);
for i=1:height(T)
    loc=centers{i}(:);
    k=reshape(row(loc),[],1);
    assert(numel(k)==T.n_common(i)&&all(A.valid_mask(loc)),"Unexpected common support.");
    Y=values(k,:);
    assert(all(isfinite(Y),"all"),"paper:AngularValues", ...
        "Nonfinite angular feature on common REQ support in ROI %s.",T.roi(i));
    ix=double(E.map_ix(k,:));iz=double(E.map_iz(k,:));
    x=reshape(double(A.x_mm(ix)),[],1);z=reshape(double(A.z_mm(iz)),[],1);
    pts=table(repmat(T.roi(i),numel(k),1),ix,iz,x,z,reshape(q(k),[],1), ...
        'VariableNames',["roi","map_ix","map_iz","x_mm","z_mm","q_hat"]);
    parts{i}=[pts,array2table(Y,'VariableNames',names)];
    if isempty(k),continue;end
    quartiles=prctile(Y,[25 50 75],1);
    for m=1:numel(names)
        name=names(m);
        T.(name+"_p25")(i)=quartiles(1,m);
        T.(name+"_median")(i)=quartiles(2,m);
        T.(name+"_p75")(i)=quartiles(3,m);
    end
end
P=vertcat(parts{:});
end
