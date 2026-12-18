function W=paper_experimental_performance_table(S,cases,methods)
%PAPER_EXPERIMENTAL_PERFORMANCE_TABLE Compact d_band / spatial CV summary.
% Native means are averaged over finite frequencies; the full precision
% values and counts remain in roi_mechanical_summary.csv.
W=table();
for geometry=["bilayer","inclusion"]
    for configuration=["Directional-like","Diffuse-like"]
        C=cases(cases.geometry==geometry&cases.configuration==configuration,:);
        assert(height(C)==1);
        for roi=C.roi_names{1}(:)'
            A=S(S.case_id==C.case_id&S.roi==roi,:);
            R=table(C.case_id,geometry,configuration,roi, ...
                'VariableNames',["case_id","geometry","configuration","roi"]);
            for method=methods(:)'
                v=A(A.estimator==method,:);assert(height(v)==1);
                R.(method)=fmt(v.mean_distance_to_band_m_s,"%.3f")+" / "+fmt(v.mean_cv_pct,"%.2f");
            end
            v=A(A.estimator=="adaptive_req_masked",:);assert(height(v)==1);
            R.retention_pct=v.mean_coverage_pct;
            W=[W;R]; %#ok<AGROW>
        end
    end
end
end
function y=fmt(x,pattern)
y="--";if isfinite(x),y=string(sprintf(pattern,x));end
end
