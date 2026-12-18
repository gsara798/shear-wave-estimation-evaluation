function S=run_paper_experimental_analysis(o)
%RUN_PAPER_EXPERIMENTAL_ANALYSIS Read-only inference workflow for the four paper cases.
% Existing local basic_estimation_config supplies the published code path and
% visualization settings only. The paper cases, run, frequencies, M, step,
% estimator selection and physical ROI coordinates are frozen here.
% Mode="plan" inventories inputs; Mode="run" analyzes saved checkpoints.
% No estimation, mask scoring, signal-quality reconstruction or training.
arguments
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions")
    o.Mode (1,1) string {mustBeMember(o.Mode,["plan","run"])} = "plan"
    o.SelectedCases (1,:) string = "all"
    o.PlotMaps (1,1) logical = false
    % For paper-only use: generate/reuse ROI CSVs without individual plots.
    o.PlotROICurves (1,1) logical = true
    o.IncludeIntermediate (1,1) logical = true
    % Reuse a signature-matched ROI report and regenerate only curves.
    o.ReplotOnly (1,1) logical = false
    o.QualityCases (1,:) string = ["inc_dact","bil_rswe"]
    o.Formats (1,:) string = ["png","pdf"]
end
cases=paper_experimental_cases();
ids=cases.case_id';dates=cases.date_folder';folders=cases.experiment_folder';
roiNames=cases.roi_names;roiBounds=cases.roi_bounds_mm;
selected=o.SelectedCases;if isequal(selected,"all"),selected=ids;end
quality=o.QualityCases;if isequal(quality,"all"),quality=ids;end
assert(~isempty(selected)&&all(ismember(selected,ids))&&all(ismember(quality,ids)), ...
    "Select inc_dact, inc_rswe, bil_sact, bil_rswe or all.");
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf","fig"])));
base=paper_experimental_config(IncludeIntermediate=o.IncludeIntermediate);
base.formats=o.Formats;base.show_bmode=true;
% Do not inherit an interface definition from a different acquisition.
base.signal_quality.interface_type="none";
base.signal_quality.interface_parameters_mm=[];
configs=cell(1,numel(ids));inventory=table();
for k=find(ismember(ids,selected))
    C=base;C.experiment_root=fullfile(o.DataRoot,dates(k),folders(k));
    C.roi_names=roiNames{k};C.roi_bounds_mm=roiBounds{k};configs{k}=C;
    J=basic_estimation_jobs(C);J=J(ismember(J.estimator,C.estimators),:);
    Q=table(repmat(ids(k),height(J),1),J.estimator,J.frequency_hz, ...
        isfile(J.sample_file)&isfile(J.manifest_file)&isfile(J.config_file), ...
        isfile(J.estimate_file),J.estimator~="adaptive_req"|isfile(J.mask_file), ...
        isfile(replace(J.sample_file,"wavefield_sample.mat","signal_quality.mat")), ...
        'VariableNames',["case_id","estimator","frequency_hz","input_ready", ...
        "estimate_ready","mask_requirement_met","quality_sidecar_ready"]);
    inventory=[inventory;Q]; %#ok<AGROW>
end
disp(inventory);
ready=all(inventory.input_ready&inventory.estimate_ready&inventory.mask_requirement_met);
qReady=o.ReplotOnly||all(inventory.quality_sidecar_ready(ismember(inventory.case_id,quality)));
S=struct("status","planned","Inventory",inventory,"Reports",table(), ...
    "all_estimates_ready",ready,"requested_quality_ready",qReady);
if o.Mode=="plan",return;end
assert(ready&&qReady,"Missing saved inputs. Inspect inventory; this script never computes estimates or sidecars.");
reports=table();
for k=find(ismember(ids,selected))
    C=configs{k};
    fprintf("\n=== %s ===\n",ids(k));
    if ~o.PlotROICurves
        J=basic_estimation_jobs(C);J=J(ismember(J.estimator,C.estimators),:);
        root=fullfile(C.experiment_root,"analysis",C.estimation_run);
        source=basic_estimation_find_roi_report(J,C,root);
        if source==""
            assert(~o.ReplotOnly,"No current ROI CSV. Run with ReplotOnly=false.");
            basic_estimation_multi(C,"roi");
            source=basic_estimation_find_roi_report(J,C,root);
        end
        assert(source~="","No matching fresh ROI report.");
        P=struct("source_csv",source,"output_directory","");
        if o.PlotMaps&&~o.ReplotOnly,basic_estimation_multi(C,"visualize");end
    elseif o.ReplotOnly
        J=basic_estimation_jobs(C);J=J(ismember(J.estimator,C.estimators),:);
        oldPath=path;guard=onCleanup(@()path(oldPath));
        addpath(fullfile(C.code_root,"src"),"-begin");
        P=basic_estimation_comparison_plots(J,C,fullfile(C.experiment_root,"analysis",C.estimation_run),false);
        clear guard
    else
        basic_estimation_multi(C,"roi");
        P=basic_estimation_multi(C,"roi_plot");
        if o.PlotMaps,basic_estimation_multi(C,"visualize");end
    end
    qualityDir="";
    if ismember(ids(k),quality)&&~o.ReplotOnly
        Cq=C;Cq.estimators="adaptive_req";
        Q=basic_signal_quality_analysis(Cq);qualityDir=string(Q.output_directory);
    end
    reports=[reports;table(ids(k),C.experiment_root,string(P.source_csv), ...
        string(P.output_directory),qualityDir, ...
        'VariableNames',["case_id","experiment_root","roi_csv","roi_figure_directory","quality_directory"])]; %#ok<AGROW>
end
S.status="completed";S.Reports=reports;
disp(reports);
end
