function tests=test_basic_estimation_quality_view
tests=functiontests(localfunctions);
end

function testPublicMaskMapsArePreserved(testCase)
root=fileparts(fileparts(mfilename("fullpath")));
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(root,"scripts","basic_estimation"));
m=struct("release_id","adaptive_req_v1", ...
    "model_provenance_id","adaptive_req_full21_unified_pilot_t160_leaf2_v1", ...
    "frequency_hz",300,"M",2,"step_pixels",2,"input_has_truth",false);
R=struct("metadata",m,"x_mm",[-1 1],"z_mm",[5 6], ...
    "cs_map",[2 3;NaN 4],"q_map",[.5 .6;NaN .8], ...
    "valid_mask",logical([1 1;0 1]));
S=struct("metadata",m,"x_mm",R.x_mm,"z_mm",R.z_mm, ...
    "cs_masked_map",[2 NaN;NaN 4],"risk_score_map",[.1 .7;NaN .2], ...
    "retained_mask",logical([1 0;0 1]),"rejected_mask",logical([0 1;1 0]), ...
    "hard_rejected_mask",logical([0 0;1 0]),"scoreable_mask",logical([1 1;0 1]));
S.metadata.policy_id="adaptive_req_unified_mask_target85_v1";
S.metadata.risk_threshold=0.35090525793650784;
Q=basic_estimation_quality_view(R,S);
verifyEqual(testCase,Q.original_sws_map,R.cs_map);
verifyEqual(testCase,Q.masked_sws_map,S.cs_masked_map);
verifyEqual(testCase,Q.q_map,R.q_map);
verifyEqual(testCase,Q.risk_score_map,S.risk_score_map);
verifyEqual(testCase,Q.retained_mask,S.retained_mask);
verifyEqual(testCase,Q.release_id,m.release_id);
verifyEqual(testCase,Q.cutoff,S.metadata.risk_threshold);
C=struct("roi_names",strings(0,1),"roi_bounds_mm",zeros(0,4));
T=basic_estimation_roi_stats(Q,C);
verifyEqual(testCase,T.n_centers,4);
verifyEqual(testCase,T.n_valid,3);
verifyEqual(testCase,T.n_retained,2);
verifyEqual(testCase,T.retained_pct,50);
verifyEqual(testCase,T.mean_after_m_s,3);
end
