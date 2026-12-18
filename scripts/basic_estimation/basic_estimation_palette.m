function c=basic_estimation_palette(names,theme)
%BASIC_ESTIMATION_PALETTE Colors from the published REQ-ML paper theme.
R=basic_estimation_estimators();names=string(names(:));
[ok,ix]=ismember(names,R.name);assert(all(ok),"Unknown estimator in palette.");
c=zeros(numel(names),3);
for k=1:numel(names)
    c(k,:)=theme.paper.(R.theme_key(ix(k)));
end
end
