function A=run_06_plot_quality_mask_maps(o)
%RUN_06_PLOT_QUALITY_MASK_MAPS Render experimental maps from saved mask report.
% No model loading, scoring, spatial filtering or inference.
% The saved mask is used unchanged; NaN pixels are gray, not zero.
arguments
    o.StatisticsFile (1,1) string
    o.ReqMLCodeRoot (1,1) string = ""
    o.OutputDirectory (1,1) string = ""
    o.SelectedCaseIDs (1,:) string = strings(1,0)
    o.FrequenciesHz (1,:) double = [300 400 500 600]
    o.MValues (1,:) double = [1 2 3]
    o.StepPixels (1,1) double = 3
    o.SwsLimits (1,2) double = [1.5 3.5]
    o.ShowROIs (1,1) logical = true
    o.IncludeDiagnostics (1,1) logical = true
    o.Formats (1,:) string = ["png","pdf"]
    o.ResolutionDPI (1,1) double {mustBePositive} = 300
    o.Visible (1,1) logical = false
end
assert(isfile(o.StatisticsFile)&&all(isfinite(o.SwsLimits))&&diff(o.SwsLimits)>0);
L=load(o.StatisticsFile,"A");S=L.A;P=S.contract;
assert(S.role=="preinspected_experimental_development"&&~S.test_used&& ...
    P.id=="adaptive_req_unified_mask_target85_v1"&&P.cutoff_frozen&& ...
    ~P.test_used&&ismember(S.status,["completed","partial"]));
code=S.code_root;if o.ReqMLCodeRoot~="",code=o.ReqMLCodeRoot;end
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(code,"src"),"-begin");
assert(startsWith(string(which("reqml.viz.figureTheme")),code+string(filesep)));
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=o.ResolutionDPI);
J=S.Jobs;
sel=ismember(J.frequency_hz,o.FrequenciesHz)&ismember(J.M,o.MValues)&J.step_pixels==o.StepPixels;
if ~isempty(o.SelectedCaseIDs),sel=sel&ismember(J.case_id,o.SelectedCaseIDs);end
J=J(sel,:);
assert(~isempty(J),"No matching jobs in saved report.");
J.plot_status=repmat("not_completed",height(J),1);J.plot_message=strings(height(J),1);
ready=ismember(J.status,["completed","reused"])&isfile(J.mask_file);
assert(any(ready),"No completed saved mask in this selection.");
out=o.OutputDirectory;
if out=="",out=fullfile(fileparts(o.StatisticsFile),"map_figures","maps_"+ ...
    string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));end
assert(~isfolder(out)&&~isfile(out),"Choose a fresh output directory.");
mkdir(out);logs=cell(height(J),1);audits=logs;
for i=find(ready)'
    j=J(i,:);
    try
        L=load(j.mask_file,"quality_result","provenance");Q=L.quality_result;pr=L.provenance;
        assert(pr.version=="unified_experimental_mask_v1"&&isequaln(pr.policy,P)&& ...
            Q.policy_id==P.id&&Q.cutoff==P.risk_threshold&&~Q.has_ground_truth&& ...
            Q.case_id==j.case_id&&Q.frequency_hz==j.frequency_hz&&Q.M==j.M&& ...
            Q.step_pixels==j.step_pixels&&isequaln(Q.rois,pr.roi_spec.rois));
        x=double(Q.x_mm(:)');z=double(Q.z_mm(:));shape=[numel(z),numel(x)];
        before=double(Q.original_sws_map);after=double(Q.masked_sws_map);
        risk=double(Q.risk_score_map);valid=logical(Q.original_valid_mask);
        keep=logical(Q.retained_mask);scoreable=logical(Q.scoreable_mask);
        assert(isequal(size(before),size(after),size(risk),size(valid),size(keep),size(scoreable),shape)&& ...
            all(isfinite(x))&&all(isfinite(z))&&all(diff(x)>0)&&all(diff(z)>0));
        assert(isequal(keep,valid&scoreable&risk<=P.risk_threshold)&& ...
            isequal(Q.rejected_mask,~keep)&&all(isnan(after(~keep)))&& ...
            isequaln(after(keep),before(keep)));
        before(~valid)=NaN;
        dst=fullfile(out,j.case_id,string(j.frequency_hz)+"Hz","M"+string(j.M),"step"+string(j.step_pixels));
        mkdir(dst);
        header=replace(j.case_id,"_"," ")+" | "+string(j.frequency_hz)+" Hz | M="+string(j.M);
        retention=100*nnz(keep)/numel(keep);
        labels=["Without mask","After mask ("+compose("%.1f",retention)+"% retained)"];
        paths=render({before,after},labels,["sws","sws"], ...
            {o.SwsLimits,o.SwsLimits},x,z,Q,j,header,theme,o,fullfile(dst,"sws_before_after"));
        if o.IncludeDiagnostics
            p=render({risk,double(keep)},["Risk score","Quality mask"],["scalar","mask"], ...
                {[0 1],[-.5 1.5]},x,z,Q,j,header,theme,o,fullfile(dst,"mask_diagnostics"));
            paths=[paths,p];
        end
        logs{i}=table(j.case_id,j.frequency_hz,j.M,j.step_pixels,retention,j.mask_file,strjoin(paths,";"), ...
            'VariableNames',["case_id","frequency_hz","M","step_pixels","retained_pct","source_file","files"]);
        maps={before,after};rows=cell(2,1);
        for k=1:2
            v=maps{k};v=v(isfinite(v));n=numel(v);lo=nnz(v<o.SwsLimits(1));hi=nnz(v>o.SwsLimits(2));
            rows{k}=table(j.case_id,j.frequency_hz,j.M,j.step_pixels,labels(k),n,lo,hi, ...
                (lo+hi)/max(n,1),'VariableNames',["case_id","frequency_hz","M","step_pixels","panel", ...
                "n_finite","n_below","n_above","fraction_clipped"]);
        end
        audits{i}=vertcat(rows{:});J.plot_status(i)="completed";
        fprintf("[%d/%d] %s %g Hz M%g | %.2f%% retained\n",i,height(J),j.case_id,j.frequency_hz,j.M,retention);
    catch e
        J.plot_status(i)="failed";J.plot_message(i)=string(getReport(e,"extended","hyperlinks","off"));
        fprintf("FAILED %s %g Hz M%g: %s\n",j.case_id,j.frequency_hz,j.M,e.message);
    end
end
writetable(J,fullfile(out,"input_manifest.csv"));
logs=logs(~cellfun(@isempty,logs));audits=audits(~cellfun(@isempty,audits));
A=struct("output_directory",out,"Jobs",J,"Manifest",table(),"policy_id",P.id, ...
    "cutoff",P.risk_threshold,"source_report",o.StatisticsFile,"sws_limits",o.SwsLimits);
if ~isempty(logs)
    A.Manifest=vertcat(logs{:});writetable(A.Manifest,fullfile(out,"figure_manifest.csv"));
    writetable(vertcat(audits{:}),fullfile(out,"color_limit_audit.csv"));
end
save(fullfile(out,"plot_provenance.mat"),"A","-v7.3");
disp(groupsummary(J,"plot_status"));fprintf("Map figures: %s\n",out);
end

function paths=render(maps,labels,kinds,limits,x,z,Q,j,header,t,o,stem)
vis="off";if o.Visible,vis="on";end
f=figure("Visible",vis,"Color","w","Units","inches", ...
    "Position",[1 1 t.figure.double_column_width_in 3.7]);
guard=onCleanup(@()close_hidden(f,o.Visible)); %#ok<NASGU>
tl=tiledlayout(f,1,2,"TileSpacing","compact","Padding","compact");
for k=1:2
    ax=nexttile(tl);
    h=imagesc(ax,x,z,maps{k});h.AlphaData=double(isfinite(maps{k}));
    axis(ax,"image");ax.YDir="normal";ax.Color=[.82 .82 .82];
    if kinds(k)=="mask"
        colormap(ax,[t.rgb.gray.main;t.rgb.teal.main]);
    else
        colormap(ax,reqml.viz.mapColormap(kinds(k),256));
    end
    clim(ax,limits{k});
    if o.ShowROIs
        hold(ax,"on");
        for a=1:numel(Q.rois)
            R=Q.rois(a);c=double(R.center_mm(:)');sz=double(R.size_mm(:)');
            name=string(R.name);
            hard=name=="hard"||name=="inclusion_core"||contains(j.case_id,"10perc");
            col=t.rgb.red.main;if hard,col=t.rgb.blue.main;end
            rectangle(ax,"Position",[c-sz/2 sz],"EdgeColor",col,"LineWidth",t.style.line_width);
        end
        hold(ax,"off");
    end
    xlabel(ax,"x (mm)");if k==1,ylabel(ax,"z (mm)");end
    title(ax,labels(k),"FontWeight","normal");
    cb=colorbar(ax);
    switch kinds(k)
        case "sws"
            cb.Label.String="SWS (m/s)";
            reqml.viz.applyColorbarConfig(ax,cb,struct("limits",limits{k},"tick_count",3));
        case "scalar"
            cb.Label.String="Risk score";cb.Ticks=[0 .5 1];
        case "mask"
            cb.Ticks=[0 1];cb.TickLabels=["Rejected","Retained"];
    end
end
title(tl,header,"Interpreter","none","FontWeight","normal");
reqml.viz.applyFigureStyle(f,t);drawnow;
paths=reqml.viz.exportFigure(f,stem,Formats=o.Formats, ...
    ResolutionDPI=t.figure.resolution_dpi,PdfContentType="image");
end
function close_hidden(f,visible)
if ~visible&&isgraphics(f),close(f);end
end
