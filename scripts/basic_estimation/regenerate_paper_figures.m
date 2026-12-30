function result=regenerate_paper_figures(o)
%REGENERATE_PAPER_FIGURES Replot selected paper panels from existing reports.
% Run from outside the two k-Wave study directories. No estimation or fitting.
% Example: R=regenerate_paper_figures(Figures=[5 7 8 9]);
% No figures in the manuscript or FiguresV2 are replaced.
arguments
    o.Figures (1,:) double {mustBeMember(o.Figures,3:9)} = 3:9
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data")
    o.QualitySHA256 (1,1) string = ""
    o.BilayerRealizations (1,:) double {mustBePositive,mustBeInteger} = 1
end
oldPath=path;oldData=getenv("REQML_PAPER_DATA_ROOT");
guard=onCleanup(@()restoreEnvironment(oldPath,oldData)); %#ok<NASGU>
code=o.CodeRoot;data=o.DataRoot;
assert(isfolder(code)&&isfolder(data),"Check CodeRoot and DataRoot.");
ev=fullfile(code,"evaluation");
addpath(code,fullfile(code,"src"),ev,fullfile(ev,"kwave"), ...
    fullfile(ev,"synthetic"),fullfile(ev,"synthetic","test"),"-begin");
assert(isfile(fullfile(code,"src","+reqml","+viz","exportHybridFigure.m")), ...
    "Pull the paper branch in CodeRoot before regenerating figures.");
expRoot=fullfile(data,"experimental","paper_figures");
synth=fullfile(data,"synthetic");
dest=fullfile(data,"paper_figures_preview",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
assert(~isfolder(dest),"Preview folder already exists.");mkdir(dest);
fprintf("Preview folder: %s\n",dest);
result=struct("output_directory",dest);
for num=unique(o.Figures,"stable")
    fprintf("\n--- Figure %d ---\n",num);
    switch num
        case 3
            src=chooseReport(synth,"reference_quantile.mat","TEST reference quantiles");
            R=plot_test_reference_quantile(DiagnosticsDirectory=src,IncludeQualityMask=true, ...
                IncludeFourPanel=true,IncludeCombined=false,IncludePaperGroupPanels=false);
            stem="test_req_comparison_qstar_mae_four_panel_clean_homogeneous_M3";
        case 4
            src=chooseReport(synth,"quantile_perturbation.mat","TEST quantile perturbations");
            R=plot_test_quantile_perturbation(PerturbationDirectory=src,WindowSizes=3,PlotTypes="signed_lines");
            stem="test_controlled_quantile_perturbation_signed_lines_M3";
        case {5,6}
            study="inclusion";if num==6,study="bilayer";end
            setup_kwave_evaluation(Study=study,DataRoot=data);
            P=kwavecommon.study_paths(study);
            src=chooseReport(P.metrics_directory,"comparison_summary.mat",study+" comparison with intermediate REQ and AIA");
            if num==5
                R=feval("plot_estimator_comparison","SummaryDirectory",src,"M",2,"StepPixels",2, ...
                    "SelectedRealizations",1,"MapRealizations",1,"PaperMapsOnly",true,"IncludeMasked",true);
                assert(all(ismember(kwavecommon.comparison_styles(reqml.viz.figureTheme()),R.map_estimators)), ...
                    "Select the complete inclusion comparison including Intermediate REQ, AIA and QM.");
                stems=string(fieldnames(R.paths));
                stem=stems(startsWith(stems,"paper_maps_"));
                assert(isscalar(stem),"Expected one inclusion map for realization 1.");
            else
                R=feval("plot_estimator_comparison","SummaryDirectory",src,"PaperOnly",true, ...
                    "IncludeIndividual",false,"IncludePaperMaps",false,"SelectedM",[1 1.5 2 2.5 3], ...
                    "SelectedRealizations",o.BilayerRealizations);
                assert(all(ismember([1 1.5 2 2.5 3],R.Jobs.M)),"The bilayer comparison lacks a window size.");
                stem="bilayer_spatial_resolution";
            end
        case 7
            R=run_paper_experimental_maps(CodeRoot=code,DataRoot=fullfile(data,"experimental","acquisitions"), ...
                OutputRoot=expRoot,Frequency=400,PanelMode="directional",IncludeIndividual=false,HybridPDF=true);
            stem="experimental_maps_400Hz_directional";
        case 8
            src=chooseReport(expRoot,"source_reports.csv","Experimental ROI reports");
            reports=readtable(fullfile(src,"source_reports.csv"),TextType="string");
            R=run_paper_experimental_final_figures(reports,CodeRoot=code,OutputRoot=expRoot,PaperOnly=true);
            stem="sws_frequency_comparison_2x4_sd";
        case 9
            if o.QualitySHA256~=""
                R=replot_paper_quality_from_pdf(o.QualitySHA256,CodeRoot=code,OutputRoot=expRoot);
            else
                src=chooseReport(expRoot,"experimental_quality_compact.pdf","Original quality figure with correct B-mode alignment");
                L=load(fullfile(src,"zone_settings.mat"),"zoneDirectory","s","overlay");
                Z=load(fullfile(L.zoneDirectory,"zone_settings.mat"),"settings");
                assert(isequaln(Z.settings,L.s),"Original zone settings changed.");
                R=run_paper_experimental_quality(string(L.zoneDirectory),CodeRoot=code,OutputRoot=expRoot, ...
                    ReferenceFrequency=L.overlay.frequency_hz,GenerateDiagnosticFigures=false);
                assert(string(R.BModeOverlay.reference_sample)==string(L.overlay.reference_sample),"B-mode sample changed.");
            end
            stem="experimental_quality_compact";
    end
    result.("fig"+string(num))=R.output_directory;
    for ext=[".pdf",".png"]
        file=fullfile(R.output_directory,stem+ext);
        assert(isfile(file),"Expected output missing: %s",file);
        copyfile(file,fullfile(dest,"Fig"+string(num)+"_"+stem+ext));
    end
end
fprintf("Preview folder: %s\n",dest);
end

function folder=chooseReport(root,name,prompt)
files=dir(fullfile(root,"**",name));folders=string({files.folder});
if isempty(folders)
    [~,folder]=uigetfile(char(name),char(prompt),char(root+filesep));
    assert(~isequal(folder,0),"No report selected.");folder=string(folder);
elseif isscalar(folders)
    folder=folders(1);
else
    [idx,ok]=listdlg("ListString",cellstr(folders),"SelectionMode","single", ...
        "ListSize",[900 240],"PromptString",char(prompt));
    assert(ok,"No report selected.");folder=folders(idx);
end
fprintf("Using %s\n",fullfile(folder,name));
end

function restoreEnvironment(oldPath,oldData)
path(oldPath);setenv("REQML_PAPER_DATA_ROOT",oldData);
end
