function tests=test_basic_estimation_roi_stats
tests=functiontests(localfunctions);
end

function testCoverageAndPhysicalCoordinates(testCase)
root=fileparts(fileparts(mfilename("fullpath")));
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(root,"scripts","basic_estimation"));
Q=struct("x_mm",[-1 0 1],"z_mm",[5 6], ...
    "frequency_hz",400,"M",2,"step_pixels",3, ...
    "original_sws_map",[2 3 4;2 NaN 4], ...
    "original_valid_mask",logical([1 1 1;1 0 1]), ...
    "retained_mask",logical([1 0 1;1 0 0]), ...
    "masked_sws_map",[2 NaN 4;2 NaN NaN]);
C=struct("roi_names",["left";"outside"],"roi_bounds_mm",[-1.5 -.5 4 7;10 11 10 11]);
T=basic_estimation_roi_stats(Q,C);
verifyEqual(testCase,T.n_centers,[2;0;6]);
verifyEqual(testCase,T.n_valid,[2;0;5]);
verifyEqual(testCase,T.n_retained,[2;0;3]);
verifyEqual(testCase,T.retained_pct([1 3]),[100;50]);
verifyTrue(testCase,isnan(T.retained_pct(2)));
verifyEqual(testCase,T.mean_before_m_s(3),3);
verifyEqual(testCase,T.mean_after_m_s(3),8/3,"AbsTol",1e-12);
end
