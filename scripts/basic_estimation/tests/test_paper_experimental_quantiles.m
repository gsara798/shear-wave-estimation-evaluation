function tests=test_paper_experimental_quantiles
tests=functiontests(localfunctions);
end

function [A,F]=fixture()
A=struct("x_mm",[0 1 2],"z_mm",[0;1],"valid_mask",true(2,3), ...
    "q_map",[.25 .5 .75; .5 .5 NaN]);
keys=["req_directional","req_intermediate","req_diffuse"];
v=[.25 .5 .75];
for i=1:numel(keys)
    R=rmfield(A,"q_map");R.metadata.fixed_quantile=v(i);
    F.(keys(i))=R;
end
F.req_diffuse.valid_mask(2,1)=false;
end

function testCommonCentersAndTies(t)
[A,F]=fixture();
T=paper_experimental_quantile_stats(A,F,["all";"edge";"outside"], ...
    [0 2 0 1;1 2 0 1;4 5 4 5]);
verifyEqual(t,T.n_centers,[6;4;0]);verifyEqual(t,T.n_common,[4;3;0]);
verifyEqual(t,T.q_median(1),.5);verifyEqual(t,T.fixed_gap(1),.5);
verifyEqual(t,T.mean_abs_diff_intermediate(1),.125);
verifyEqual(t,T.mean_abs_diff_directional(1),.25);
verifyEqual(t,T.mean_abs_diff_diffuse(1),.25);
verifyEqual(t,T.pct_closer_directional(1),25);
verifyEqual(t,T.pct_tied(1),50);
verifyEqual(t,T.pct_closer_diffuse(1),25);
verifyTrue(t,isnan(T.q_median(3)));
end

function testIdenticalFixedEndpoints(t)
[A,F]=fixture();
F.req_directional.metadata.fixed_quantile=.5;
F.req_diffuse.metadata.fixed_quantile=.5;
T=paper_experimental_quantile_stats(A,F,"all",[0 2 0 1]);
verifyEqual(t,T.pct_tied,100);
verifyEqual(t,T.fixed_gap,0);
end

function testRejectInconsistentInputs(t)
[A,F]=fixture();
F.req_directional.x_mm=A.x_mm+1;
verifyError(t,@()paper_experimental_quantile_stats(A,F,"all",[0 2 0 1]),"paper:Centers");
F.req_directional.x_mm=A.x_mm;F.req_intermediate.metadata.fixed_quantile=.6;
verifyError(t,@()paper_experimental_quantile_stats(A,F,"all",[0 2 0 1]),"paper:Theory");
end
