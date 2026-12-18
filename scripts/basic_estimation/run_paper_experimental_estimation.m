function S=run_paper_experimental_estimation(o)
%RUN_PAPER_EXPERIMENTAL_ESTIMATION Add requested baselines for the four paper cases.
% Defaults to all corrected fixed REQ baselines; preserves Adaptive/AIA/masks.
% Uses the same shared dispatcher as run_estimation and frozen paper settings.
arguments
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions")
    o.CodeRoot (1,1) string = ""
    o.OutputRoot (1,1) string = ""
    o.Mode (1,1) string {mustBeMember(o.Mode,["plan","run"])} = "plan"
    o.SelectedCases (1,:) string = "all"
    o.FrequenciesHz (1,:) double = 300:100:600
    o.Estimators (1,:) string = ["req_directional","req_intermediate","req_diffuse"]
    o.UseParallel (1,1) logical = true
end
base=paper_experimental_config(Estimators=o.Estimators,FrequenciesHz=o.FrequenciesHz,CodeRoot=o.CodeRoot);
base.use_parallel=o.UseParallel;base.resume=true;base.apply_quality_mask=false;
cases=paper_experimental_cases();selected=o.SelectedCases;
if isequal(selected,"all"),selected=cases.case_id';end
assert(~isempty(selected)&&all(ismember(selected,cases.case_id))&& ...
    numel(unique(selected))==numel(selected),"Select unique paper case IDs or all.");
cases=cases(ismember(cases.case_id,selected),:);
inventory=table();configs=cell(height(cases),1);
for k=1:height(cases)
    C=base;C.experiment_root=fullfile(o.DataRoot,cases.date_folder(k),cases.experiment_folder(k));
    C.roi_names=cases.roi_names{k};C.roi_bounds_mm=cases.roi_bounds_mm{k};configs{k}=C;
    J=basic_estimation_jobs(C);allJobs=J;J=J(ismember(J.estimator,C.estimators),:);
    J.case_id=repmat(cases.case_id(k),height(J),1);
    J.input_ready=isfile(J.sample_file)&isfile(J.manifest_file)&isfile(J.config_file);
    J.estimate_ready=isfile(J.estimate_file);
    % The paper upgrade audits q_int against both already existing baselines.
    % If requested as part of this batch, those endpoints may be computed first.
    J.endpoint_requirement_met=true(height(J),1);
    for i=find(J.estimator=="req_intermediate")'
        endpoints=allJobs(allJobs.frequency_hz==J.frequency_hz(i)&allJobs.M==J.M(i)& ...
            ismember(allJobs.estimator,["req_directional","req_diffuse"]),:);
        assert(height(endpoints)==2);
        J.endpoint_requirement_met(i)=all(isfile(endpoints.estimate_file)|ismember(endpoints.estimator,C.estimators));
    end
    inventory=[inventory;J]; %#ok<AGROW>
end
disp(inventory(:,["case_id","estimator","frequency_hz","M","step_pixels", ...
    "input_ready","estimate_ready","endpoint_requirement_met"]));
ready=all(inventory.input_ready&inventory.endpoint_requirement_met);
S=struct("status","planned","Inventory",inventory,"Jobs",table(),"Quantiles",table(), ...
    "ready",ready,"output_directory","");
if o.Mode=="plan",return;end
assert(ready,"Missing paper inputs or endpoint REQ maps; inspect the plan.");
jobs=table();quantiles=table();
for k=1:height(cases)
    C=configs{k};fprintf("\n=== %s ===\n",cases.case_id(k));drawnow;
    J=basic_estimation_multi(C,"estimate");J.case_id=repmat(cases.case_id(k),height(J),1);
    jobs=[jobs;J]; %#ok<AGROW>
    if any(C.estimators=="req_intermediate")
        T=basic_estimation_jobs(C);
        for hz=C.frequencies
            Tz=T(T.frequency_hz==hz&T.M==C.M_values,:);
            [D,~]=basic_estimation_read_result(Tz(Tz.estimator=="req_directional",:),C);
            [I,~]=basic_estimation_read_result(Tz(Tz.estimator=="req_intermediate",:),C);
            [F,~]=basic_estimation_read_result(Tz(Tz.estimator=="req_diffuse",:),C);
            qd=D.metadata.fixed_quantile;qi=I.metadata.fixed_quantile;qf=F.metadata.fixed_quantile;
            assert(abs(qi-(qd+qf)/2)<1e-12,"Intermediate quantile differs from saved endpoint theory: %s, %g Hz.",cases.case_id(k),hz);
            for R={D,F}
                A=R{1};
                assert(numel(I.x_mm)==numel(A.x_mm)&&numel(I.z_mm)==numel(A.z_mm)&& ...
                    all(abs(double(I.x_mm(:))-double(A.x_mm(:)))<1e-9)&& ...
                    all(abs(double(I.z_mm(:))-double(A.z_mm(:)))<1e-9), ...
                    "Patch centers differ from saved fixed REQ map.");
            end
            quantiles=[quantiles;table(cases.case_id(k),hz,C.M_values,C.step_pixels,qd,qi,qf, ...
                qi-(qd+qf)/2,I.metadata.reused_mappings, ...
                'VariableNames',["case_id","frequency_hz","M","step_pixels","q_directional", ...
                "q_intermediate","q_diffuse","midpoint_difference","reused_mappings"])]; %#ok<AGROW>
        end
    end
end
root=o.OutputRoot;if root=="",root=fullfile(fileparts(o.DataRoot),"paper_reports");end
out=fullfile(root,"estimation_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
assert(~isfolder(out)&&~isfile(out),"Use a fresh paper report directory.");
mkdir(out);writetable(jobs,fullfile(out,"estimation_jobs.csv"));
if ~isempty(quantiles),writetable(quantiles,fullfile(out,"fixed_quantile_audit.csv"));disp(quantiles);end
S.status="completed";S.Jobs=jobs;S.Quantiles=quantiles;S.output_directory=out;
save(fullfile(out,"estimation_summary.mat"),"S","-v7.3");
fprintf("Paper estimation report: %s\n",out);
end
