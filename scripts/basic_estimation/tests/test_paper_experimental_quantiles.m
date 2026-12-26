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

function [A,Q,c]=angularFixture()
[A,F]=fixture();
[Q,c]=paper_experimental_quantile_stats(A,F,["all";"corner";"empty"], ...
    [0 2 0 1;1.9 2.1 -.1 .1;3 4 3 4]);
% Deliberately permute rows. Malformed features outside common support
% must not alter the angular summaries or shift the selected centers.
idx=[6;3;5;2;1;4];
[iz,ix]=ind2sub(size(A.q_map),idx);
H=idx/10;H(idx==2|idx==6)=NaN;
A.patch_examples=table(ix,iz,1-H,H,H/2,H/4, ...
    'VariableNames',["map_ix","map_iz","ang_moment_1","ang_entropy","ang_moment_2","ang_moment_4"]);
A.patch_predictions=table(A.q_map(idx),'VariableNames',{'q_pred'});
end

function testAngularSpatialCorrespondence(t)
[A,Q,c]=angularFixture();
[T,P]=paper_experimental_angular_stats(A,Q,c);
verifyEqual(t,T.n_common,[4;1;0]);
verifyEqual(t,T.q_median,Q.q_median);
verifyEqual(t,P.H_theta,[.1;.3;.4;.5;.5],"AbsTol",1e-12);
verifyEqual(t,P.q_hat,[.25;.5;.5;.75;.75]);
verifyEqual(t,P.x_mm,[0;1;1;2;2]);
verifyEqual(t,P.z_mm,[0;0;1;0;0]);
verifyEqual(t,T.H_theta_median(1),.35,"AbsTol",1e-12);
verifyEqual(t,T.A1_median(1),.65,"AbsTol",1e-12);
verifyEqual(t,T.A2_p25(2),.25);
verifyEqual(t,T.A4_p75(2),.125);
verifyTrue(t,isnan(T.H_theta_median(3)));
end

function testAngularValidation(t)
[A,Q,c]=angularFixture();
B=A;B.patch_predictions.q_pred(1)=.1;
verifyError(t,@()paper_experimental_angular_stats(B,Q,c),"paper:AngularAlignment");
B=A;B.patch_examples.ang_moment_4=[];
verifyError(t,@()paper_experimental_angular_stats(B,Q,c),"paper:AngularFields");
B=A;B.patch_examples.ang_entropy(2)=NaN;
verifyError(t,@()paper_experimental_angular_stats(B,Q,c),"paper:AngularValues");
B=A;B.patch_examples.map_ix(1)=B.patch_examples.map_ix(end);
verifyError(t,@()paper_experimental_angular_stats(B,Q,c),"paper:AngularGrid");
end
