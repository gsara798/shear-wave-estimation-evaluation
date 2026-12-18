function tests=test_multi_estimation
tests=functiontests(localfunctions);
end
function testSelection(t)
[C,names]=basic_estimation_selection(struct(),"all",true,[]);
verifyEqual(t,names,["adaptive_req","req_directional","req_intermediate","req_diffuse","aia"]);
verifyTrue(t,C.apply_quality_mask);
[~,names]=basic_estimation_selection(struct(),"all",false,["aia","req_diffuse","aia"]);
verifyEqual(t,names,["req_diffuse","aia"]);
end
function testNativeAndCommonSupport(t)
C=struct("roi_names","inclusion","roi_bounds_mm",[0 1 0 1]);
A=view("adaptive_req",[1 2;3 4],logical([1 1;1 0]));
A.has_quality_mask=true;A.retained_mask=logical([1 0;1 0]);A.masked_sws_map=[1 NaN;3 NaN];
B=view("aia",[4 8;12 16],logical([0 1;1 1]));
T=basic_estimation_comparison_roi({A;B},C,true);T=T(T.roi=="inclusion",:);
a=T(T.estimator=="adaptive_req",:);b=T(T.estimator=="aia",:);m=T(T.estimator=="adaptive_req_masked",:);
verifyEqual(t,a.n_centers,4);verifyEqual(t,a.n_valid,3);verifyEqual(t,a.coverage_pct,75);
verifyEqual(t,a.mean_sws_m_s,2);verifyEqual(t,a.n_common,2);verifyEqual(t,a.common_mean_sws_m_s,2.5);
verifyEqual(t,b.common_mean_sws_m_s,10);verifyEqual(t,b.common_coverage_pct,50);
verifyEqual(t,m.coverage_pct,50);verifyEqual(t,m.mean_sws_m_s,2);verifyTrue(t,isnan(m.n_common));
end
function testIncompleteAndEmpty(t)
C=struct("roi_names","outside","roi_bounds_mm",[9 10 9 10]);
A=view("aia",[1 2;3 4],logical([1 0;0 0]));
T=basic_estimation_comparison_roi({A},C,false);
a=T(T.roi=="outside",:);f=T(T.roi=="full_fov",:);
verifyEqual(t,a.n_centers,0);verifyTrue(t,isnan(a.coverage_pct));
verifyTrue(t,isnan(f.sd_sws_m_s));verifyTrue(t,isnan(f.cv_pct));verifyTrue(t,isnan(f.n_common));
end
function testDifferentAxes(t)
C=struct("roi_names",strings(0,1),"roi_bounds_mm",zeros(0,4));
A=view("aia",ones(2),true(2));B=A;B.x_mm=[0 2];
try
    basic_estimation_comparison_roi({A,B},C,true);
    error("test:NoError","Expected mismatch");
catch e
    verifyTrue(t,contains(e.message,"Patch centers differ"));
end
end
function Q=view(method,map,valid)
Q=struct("estimator",method,"original_sws_map",map,"original_valid_mask",valid, ...
    "has_quality_mask",false,"x_mm",[0 1],"z_mm",[0;1],"frequency_hz",400,"M",2,"step_pixels",2);
end

function testJobInventory(t)
root=string(tempname);mkdir(fullfile(root,"processed","not_filtered","300Hz"));
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
C=struct("experiment_root",root,"processed_run","not_filtered","estimation_run","adaptive_req_v1", ...
    "frequencies","all","M_values",[1.5 2],"step_pixels",2);
J=basic_estimation_jobs(C);verifyEqual(t,height(J),10);
a=J(J.estimator=="adaptive_req"&J.M==2,:);
verifyEqual(t,a.estimate_file,fullfile(root,"estimates","adaptive_req_v1","REQ-ML", ...
    "adaptive_req_full21_unified_pilot_t160_leaf2_v1","300Hz","M2","step2","reqml_result.mat"));
verifyEqual(t,numel(unique(J.estimate_file)),height(J));
i=J(J.estimator=="req_intermediate"&J.M==2,:);
verifyEqual(t,i.estimate_file,fullfile(root,"estimates","adaptive_req_v1","REQ","intermediate",basic_estimation_fixed_theory_contract(),"300Hz","M2","step2","result.mat"));
end

function testAiaIsotropicNoChange(t)
P=complex(magic(5),flipud(magic(5)));[Q,d]=basic_estimation_aia_isotropic_patch(P,.0003,.0003);
verifyEqual(t,Q,P);verifyEqual(t,d,.0003);
end
function testAiaAnisotropicComplexInterpolation(t)
for spacing=[.0002 .0004;.0004 .0002]'
    dx=spacing(1);dz=spacing(2);[X,Z]=meshgrid((-2:2)*dx,(-2:2)*dz);
    P=2+3e3*X-2e3*Z+1i*(1-5e3*X+4e3*Z);
    [Q,d]=basic_estimation_aia_isotropic_patch(P,dx,dz);
    [Xi,Zi]=meshgrid((-2:2)*min(dx,dz));
    expected=2+3e3*Xi-2e3*Zi+1i*(1-5e3*Xi+4e3*Zi);
    verifyEqual(t,Q,expected,"AbsTol",1e-12);verifyEqual(t,d,min(dx,dz));
    verifyEqual(t,Q(3,3),P(3,3),"AbsTol",1e-12);
end
end

function testIntermediateRegistry(t)
R=basic_estimation_estimators();
I=R(R.name=="req_intermediate",:);
verifyEqual(t,I.field_type,"PartialDiffuse3D");
verifyEqual(t,I.theme_key,"intermediate");
[~,names]=basic_estimation_selection(struct(),"adaptive_req",true,"req_intermediate");
verifyEqual(t,names,"req_intermediate");
verifyFalse(t,R.inference(R.name=="adaptive_req_masked"));
end

function testIntermediateIncludedInCommonSupport(t)
C=struct("roi_names","inclusion","roi_bounds_mm",[0 1 0 1]);
D=view("req_directional",[1 2;3 4],true(2));
I=view("req_intermediate",[1 2;3 NaN],logical([1 1;1 0]));
F=view("req_diffuse",[1 2;3 4],true(2));
T=basic_estimation_comparison_roi({D;I;F},C,true);
T=T(T.roi=="inclusion",:);
verifyEqual(t,height(T),3);
verifyEqual(t,T.n_common,3*ones(3,1));
verifyEqual(t,T.common_mean_sws_m_s,2*ones(3,1));
end
