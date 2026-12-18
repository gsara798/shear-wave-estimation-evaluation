function tests=test_paper_experimental_quantitative
tests=functiontests(localfunctions);
end

function testCompactTablePreservesMethodsAndCoverage(t)
cases=paper_experimental_cases();registry=basic_estimation_estimators();
methods=registry.name';S=table();
for i=1:height(cases)
    for roi=cases.roi_names{i}(:)'
        for m=1:numel(methods)
            S=[S;table(cases.case_id(i),roi,methods(m),.01*m,m,100-m, ...
                'VariableNames',["case_id","roi","estimator","mean_distance_to_band_m_s", ...
                "mean_cv_pct","mean_coverage_pct"])]; %#ok<AGROW>
        end
    end
end
W=paper_experimental_performance_table(S,cases,methods);
verifyEqual(t,height(W),8);
verifyEqual(t,W.case_id(1),"bil_sact");
verifyEqual(t,W.roi(1),"soft");
verifyEqual(t,W.req_intermediate,repmat("0.020 / 2.00",8,1));
verifyEqual(t,W.retention_pct,repmat(94,8,1));
S.mean_cv_pct(S.estimator=="req_diffuse")=NaN;
W=paper_experimental_performance_table(S,cases,methods);
verifyTrue(t,all(W.req_diffuse=="0.030 / --"));
end

function testOldCalibrationSignatureRejected(t)
root=string(tempname);mkdir(root);
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
registry=basic_estimation_estimators();
csv=fullfile(root,"roi_statistics.csv");
signature=struct("ids",{cell(4*nnz(registry.inference),1)});
signature.ids{1}=struct("estimator","req_directional", ...
    "estimate",struct("path",fullfile(root,"REQ","directional","300Hz","result.mat")));
save(fullfile(root,"roi_signature.mat"),"signature");
try
    paper_experimental_validate_roi_signature(csv,registry,(300:100:600)');
    error("test:ExpectedFailure","Old calibration was accepted.");
catch e
    verifyTrue(t,contains(e.message,"predates the active estimator calibration"));
end
end
