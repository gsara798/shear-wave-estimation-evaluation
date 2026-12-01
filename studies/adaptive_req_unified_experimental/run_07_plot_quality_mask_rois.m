function A=run_07_plot_quality_mask_rois(o)
%RUN_07_PLOT_QUALITY_MASK_ROIS Plot saved descriptive ROI mask statistics.
% Each frequency uses the original physical ROI, before/after selection.
% Error bars are spatial sample SD, not uncertainty of mean or accuracy.
% No pixel-level truth, significance testing, fitting, or threshold tuning.
arguments
    o.StatisticsFile (1,1) string
    o.ReqMLCodeRoot (1,1) string = ""
    o.OutputDirectory (1,1) string = ""
    o.SelectedCaseIDs (1,:) string = strings(1,0)
    o.FrequenciesHz (1,:) double = [300 400 500 600]
    o.MValues (1,:) double = [1 2 3]
    o.StepPixels (1,1) double = 3
    o.SwsLimits (1,2) double = [1 4]
    o.IncludeFullFov (1,1) logical = true
    o.Formats (1,:) string = ["png","pdf"]
    o.ResolutionDPI (1,1) double {mustBePositive} = 300
    o.Visible (1,1) logical = false
end
assert(isfile(o.StatisticsFile)&&all(isfinite(o.SwsLimits))&&diff(o.SwsLimits)>0);
assert(~isempty(o.FrequenciesHz)&&all(ismember(o.FrequenciesHz,[300 400 500 600]))&& ...
    numel(unique(o.FrequenciesHz))==numel(o.FrequenciesHz));
L=load(o.StatisticsFile,"A");S=L.A;P=S.contract;
assert(S.role=="preinspected_experimental_development"&&~S.test_used&& ...
    P.id=="adaptive_req_unified_mask_target85_v1"&&P.cutoff_frozen&& ...
    ~P.test_used&&ismember(S.status,["completed","partial"]));
code=S.code_root;if o.ReqMLCodeRoot~="",code=o.ReqMLCodeRoot;end
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(code,"src"),"-begin");
assert(startsWith(string(which("reqml.viz.figureTheme")),code+string(filesep)));
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=o.ResolutionDPI);
T=S.Statistics;
assert(~isempty(T),"No saved ROI statistics.");
sel=ismember(T.frequency_hz,o.FrequenciesHz)&ismember(T.M,o.MValues)&T.step_pixels==o.StepPixels;
if ~isempty(o.SelectedCaseIDs),sel=sel&ismember(T.case_id,o.SelectedCaseIDs);end
T=T(sel,:);
if ~o.IncludeFullFov,T=T(T.roi~="full_fov",:);end
assert(~isempty(T),"No matching ROI statistics.");
assert(height(unique(T(:,["case_id","roi","frequency_hz","M","step_pixels"])))==height(T));
assert(all(T.n_rows>0&T.n_retained<=T.n_valid&T.n_valid<=T.n_rows)&& ...
    all(T.n_retained+T.n_rejected==T.n_rows)&& ...
    all(abs(T.retained_pct-100*T.n_retained./T.n_rows)<1e-9));
freq=sort(o.FrequenciesHz(:));
out=o.OutputDirectory;
if out=="",out=fullfile(fileparts(o.StatisticsFile),"roi_figures","rois_"+ ...
    string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));end
assert(~isfolder(out)&&~isfile(out),"Choose a fresh output directory.");
mkdir(out);
[g,G]=findgroups(T(:,["case_id","phantom_type","modality","M","step_pixels"]));
logs=cell(height(G),1);
for i=1:height(G)
    U=T(g==i,:);h=G(i,:);
    % Do not combine different physical phantoms or modalities.
    rr=unique(U.roi,"stable");rr=rr(rr~="full_fov");
    if o.IncludeFullFov&&any(U.roi=="full_fov"),rr=[rr;"full_fov"];end
    assert(~isempty(rr));
    stem=h.case_id+"_M"+string(h.M)+"_step"+string(h.step_pixels);
    header=replace(h.case_id,"_"," ")+" | M="+string(h.M);
    dst=fullfile(out,stem);mkdir(dst);
    % SWS curves use only material ROIs (no heterogeneous FOV mean).
    materialROIs=rr(rr~="full_fov");
    p=strings(1,0);
    if ~isempty(materialROIs)
        p=render_sws(U,materialROIs,freq,header,theme,o,fullfile(dst,"sws_vs_frequency"));
    end
    % Retention and variability also include the full FOV if requested.
    p=[p,render_quality(U,rr,freq,header,theme,o,fullfile(dst,"roi_quality_vs_frequency"))];
    logs{i}=table(h.case_id,h.phantom_type,h.modality,h.M,h.step_pixels,strjoin(p,";"), ...
        'VariableNames',["case_id","phantom_type","modality","M","step_pixels","files"]);
end

%% Summaries preserve case and ROI identity, with no pooled spatial samples.
% Frequency slopes are descriptive, not a viscoelastic fit.
[g,F]=findgroups(T(:,["case_id","phantom_type","modality","roi","material","M","step_pixels"]));
F.n_frequencies_before=splitapply(@(x)nnz(isfinite(x)),T.mean_sws_before_m_s,g);
F.n_frequencies_after=splitapply(@(x)nnz(isfinite(x)),T.mean_sws_after_m_s,g);
F.slope_before_m_s_per_100Hz=splitapply(@slope,T.frequency_hz,T.mean_sws_before_m_s,g);
F.slope_after_m_s_per_100Hz=splitapply(@slope,T.frequency_hz,T.mean_sws_after_m_s,g);
T.delta_cv_pp=T.cv_after_pct-T.cv_before_pct;
T.delta_std_sws_m_s=T.std_sws_after_m_s-T.std_sws_before_m_s;
writetable(T,fullfile(out,"roi_statistics_used.csv"));
writetable(F,fullfile(out,"frequency_slopes.csv"));
A=struct("output_directory",out,"Manifest",vertcat(logs{:}),"Statistics",T, ...
    "FrequencySlopes",F,"source_report",o.StatisticsFile,"policy_id",P.id, ...
    "cutoff",P.risk_threshold,"sws_limits",o.SwsLimits,"test_used",false);
writetable(A.Manifest,fullfile(out,"figure_manifest.csv"));
save(fullfile(out,"plot_provenance.mat"),"A","-v7.3");
fprintf("Saved ROI figures for %d acquisition/M groups: %s\n",height(G),out);
end

function paths=render_sws(U,rr,freq,header,t,o,stem)
[f,tl]=newfig(t,o.Visible,1,2,3.5);
guard=onCleanup(@()close_hidden(f,o.Visible)); %#ok<NASGU>
titles=["Without mask","After mask"];
cols=["mean_sws_before_m_s","mean_sws_after_m_s"];
sdcols=["std_sws_before_m_s","std_sws_after_m_s"];
% Expand the requested baseline limits only if a data/error bar would clip.
lim=o.SwsLimits;
v=[U.mean_sws_before_m_s;U.mean_sws_after_m_s; ...
    U.mean_sws_before_m_s-U.std_sws_before_m_s;U.mean_sws_after_m_s-U.std_sws_after_m_s; ...
    U.mean_sws_before_m_s+U.std_sws_before_m_s;U.mean_sws_after_m_s+U.std_sws_after_m_s];
v=v(isfinite(v));if ~isempty(v),lim=[min(lim(1),min(v)-.05),max(lim(2),max(v)+.05)];end
for c=1:2
    ax=nexttile(tl);hold(ax,"on");
    hs=gobjects(numel(rr),1);
    for k=1:numel(rr)
        V=U(U.roi==rr(k),:);color=roi_color(V,t);
        y=series(V,freq,cols(c));e=series(V,freq,sdcols(c));
        hs(k)=plot(ax,freq,y,"-o","Color",color,"MarkerFaceColor",color, ...
            "LineWidth",t.style.line_width,"MarkerSize",t.style.marker_size);
        % Keep a finite mean visible even if its SD is undefined (n=1).
        ok=isfinite(y)&isfinite(e);
        if any(ok)
            errorbar(ax,freq(ok),y(ok),e(ok),"LineStyle","none","Color",color, ...
                "LineWidth",t.style.line_width,"CapSize",6,"HandleVisibility","off");
        end
    end
    axes_freq(ax,freq);ylim(ax,lim);ylabel(ax,"SWS (m/s)");
    title(ax,titles(c),"FontWeight","normal");
    if c==1,legend(ax,hs,pretty(rr),"Box","off","Location","best");end
end
title(tl,header,"Interpreter","none","FontWeight","normal");
paths=finish(f,t,o,stem);
end

function paths=render_quality(U,rr,freq,header,t,o,stem)
% Separate rows per ROI; no mixture of spatial SD with uncertainty.
[f,tl]=newfig(t,o.Visible,numel(rr),2,2.25*numel(rr)+.6);
guard=onCleanup(@()close_hidden(f,o.Visible)); %#ok<NASGU>
cmax=[U.cv_before_pct;U.cv_after_pct];cmax=cmax(isfinite(cmax));
if isempty(cmax),cmax=0;end
cvLim=[0 max(5,1.12*max(cmax))];
for k=1:numel(rr)
    V=U(U.roi==rr(k),:);col=roi_color(V,t);
    ax=nexttile(tl);hold(ax,"on");
    a=plot(ax,freq,series(V,freq,"cv_before_pct"),"--o","Color",col, ...
        "MarkerFaceColor","w","LineWidth",t.style.line_width);
    b=plot(ax,freq,series(V,freq,"cv_after_pct"),"-s","Color",col, ...
        "MarkerFaceColor",col,"LineWidth",t.style.line_width);
    axes_freq(ax,freq);ylim(ax,cvLim);ylabel(ax,"Spatial CV (%)");
    title(ax,pretty(rr(k))+" | variability","FontWeight","normal");
    if k==1,legend(ax,[a b],["Without mask","After mask"],"Box","off","Location","best");end
    ax=nexttile(tl);hold(ax,"on");
    a=plot(ax,freq,series(V,freq,"valid_coverage_pct"),"--o","Color",col, ...
        "MarkerFaceColor","w","LineWidth",t.style.line_width);
    b=plot(ax,freq,series(V,freq,"retained_pct"),"-s","Color",col, ...
        "MarkerFaceColor",col,"LineWidth",t.style.line_width);
    yline(ax,85,":","Color",t.rgb.gray.light,"HandleVisibility","off");
    axes_freq(ax,freq);ylim(ax,[0 105]);yticks(ax,0:20:100);
    ylabel(ax,"Coverage (%)");title(ax,pretty(rr(k))+" | coverage","FontWeight","normal");
    if k==1,legend(ax,[a b],["Valid before","Retained"],"Box","off","Location","best");end
end
title(tl,header,"Interpreter","none","FontWeight","normal");
paths=finish(f,t,o,stem);
end

function y=series(V,freq,name)
y=nan(size(freq));
[ok,loc]=ismember(V.frequency_hz,freq);
assert(all(ok)&&numel(unique(loc))==numel(loc));
y(loc)=double(V.(name));
end
function c=roi_color(V,t)
m=unique(string(V.material));assert(isscalar(m));
switch m
    case "hard",c=t.rgb.blue.main;
    case "soft",c=t.rgb.red.main;
    otherwise,c=t.rgb.gray.main;
end
end
function axes_freq(ax,freq)
reqml.viz.applyAxisConfig(ax,struct("x_limits",[min(freq)-15 max(freq)+15], ...
    "x_ticks",freq',"x_decimals",0));
xlabel(ax,"Frequency (Hz)");grid(ax,"off");box(ax,"on");
end
function [f,tl]=newfig(t,visible,nr,nc,h)
vis="off";if visible,vis="on";end
f=figure("Visible",vis,"Color","w","Units","inches", ...
    "Position",[1 1 t.figure.double_column_width_in h]);
tl=tiledlayout(f,nr,nc,"TileSpacing","compact","Padding","compact");
end
function paths=finish(f,t,o,stem)
reqml.viz.applyFigureStyle(f,t);drawnow;
paths=reqml.viz.exportFigure(f,stem,Formats=o.Formats,ResolutionDPI=t.figure.resolution_dpi);
end
function s=pretty(x)
s=replace(string(x),"_"," ");s(s=="full fov")="Full FOV";
for k=1:numel(s),c=char(s(k));c(1)=upper(c(1));s(k)=string(c);end
end
function y=slope(x,v)
ok=isfinite(x)&isfinite(v);y=NaN;
if nnz(ok)>=2,b=polyfit(x(ok)/100,v(ok),1);y=b(1);end
end
function close_hidden(f,visible)
if ~visible&&isgraphics(f),close(f);end
end
