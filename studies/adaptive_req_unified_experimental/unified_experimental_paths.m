function guard=unified_experimental_paths(C)
% Prioritize V3 REQ-ML and reuse frozen ROI/B-mode helpers only.
p=path;guard=onCleanup(@()path(p));
addpath(fullfile(C.eval_root,"src"),C.old_study,"-begin");
addpath(fullfile(C.code_root,"training","adaptive_req_unified"),fullfile(C.code_root,"src"),"-begin");
for fn=["reqml.predictSWS","reqml.features.extractPatchFeatures","reqml.viz.figureTheme","load_unified_regressor_pilot"]
 assert(startsWith(string(which(fn)),C.code_root+string(filesep)),"Wrong active code: %s",fn);
end
end
