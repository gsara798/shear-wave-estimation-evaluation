function [C,names]=basic_estimation_selection(C,configured,maskEnabled,requested)
%BASIC_ESTIMATION_SELECTION Resolve explicit overrides and old configs.
if nargin<4,requested=strings(0,1);end
allowed=["adaptive_req","req_directional","req_diffuse","aia"];
names=lower(string(configured(:)'));
if ~isempty(requested),names=lower(string(requested(:)'));end
if isequal(names,"all"),names=allowed;end
assert(~isempty(names)&&all(ismember(names,allowed)), ...
    "Select adaptive_req, req_directional, req_diffuse, aia or all.");
% Stable canonical order: adaptive first, then fixed REQ, then AIA.
names=allowed(ismember(allowed,names));
validateattributes(maskEnabled,{'logical'},{'scalar'});
C.estimators=names;C.apply_quality_mask=maskEnabled;
end
