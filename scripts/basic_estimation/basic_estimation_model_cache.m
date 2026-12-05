function [B,sourceTree]=basic_estimation_model_cache(C,o)
%BASIC_ESTIMATION_MODEL_CACHE Reuse the published models in this MATLAB session.
% Preload with LoadQualityMask=true to avoid loading again between stages.
% Cache is independent of experiment, frequency, M, stride and ROIs.
% Clear with: clear basic_estimation_model_cache
arguments
    C (1,1) struct
    o.LoadQualityMask (1,1) logical = true
end
persistent cachedBundle cachedIdentity
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
assert(isfolder(fullfile(C.code_root,"src")),"REQ-ML code root not found: %s",C.code_root);
addpath(fullfile(C.code_root,"src"),"-begin");
for name=["reqml.models.loadAdaptiveREQ","reqml.predictAdaptiveSWS","reqml.applyQualityMask"]
    assert(startsWith(string(which(name)),string(C.code_root)+filesep), ...
        "Wrong or missing published REQ-ML function: %s",name);
end
[status,tree]=system(sprintf('git -C "%s" rev-parse HEAD:src',C.code_root));
assert(status==0,"Cannot identify REQ-ML source tree.");
sourceTree=strtrim(string(tree));
[status,~]=system(sprintf('git -C "%s" diff --quiet HEAD -- src',C.code_root));
assert(status==0,"REQ-ML src has uncommitted changes; use a clean release worktree.");

% Compare the same artifact identity metadata used by the saved pipeline.
% An explicit hash audit is performed by the public loader when requested.
identity=struct("code_root",string(C.code_root),"source_tree",sourceTree, ...
    "model_directory",string(C.model_directory),"files",artifactIDs(C.model_directory));
same=~isempty(cachedIdentity)&&isequaln(cachedIdentity,identity);
if same&&~isempty(cachedBundle)
    maskReady=~o.LoadQualityMask||~isempty(cachedBundle.classifier);
    hashReady=~C.verify_hashes||cachedBundle.hashes_verified;
    if maskReady&&hashReady
        B=cachedBundle;
        fprintf("Reusing Adaptive REQ bundle in memory | quality mask loaded: %d\n", ...
            ~isempty(B.classifier));
        return
    end
end
% Release our previous cache reference before loading a different bundle.
% Keep a previously loaded classifier when only upgrading hash verification.
loadMask=o.LoadQualityMask||(same&&~isempty(cachedBundle)&&~isempty(cachedBundle.classifier));
cachedBundle=[];cachedIdentity=[];
B=reqml.models.loadAdaptiveREQ(ModelDirectory=string(C.model_directory), ...
    LoadQualityMask=loadMask,VerifyHashes=C.verify_hashes);
assert(isequaln(identity.files,artifactIDs(C.model_directory)), ...
    "Model artifacts changed during loading.");
cachedBundle=B;cachedIdentity=identity;
fprintf("Adaptive REQ bundle cached | quality mask loaded: %d\n",~isempty(B.classifier));
end

function ids=artifactIDs(folder)
names=["regressor.mat","quality_mask.mat","operating_spec.mat","manifest.json"];
ids=struct("path",{},"bytes",{},"datenum",{});
for k=1:numel(names)
    p=fullfile(folder,names(k));d=dir(p);
    assert(isscalar(d)&&~d.isdir,"Model artifact missing: %s",p);
    ids(k)=struct("path",string(p),"bytes",d.bytes,"datenum",d.datenum);
end
end
