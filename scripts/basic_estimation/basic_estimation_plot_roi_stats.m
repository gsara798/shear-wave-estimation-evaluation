function S=basic_estimation_plot_roi_stats(C)
%BASIC_ESTIMATION_PLOT_ROI_STATS Plot saved ROI statistics and physical ROI maps.
% No inference, model loading, IQ processing or mask application.
arguments
    C (1,1) struct
end
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(C.code_root,"src"),"-begin");
for name=["reqml.viz.figureTheme","reqml.viz.applyFigureStyle","reqml.viz.exportFigure","reqml.viz.mapColormap"]
    assert(startsWith(string(which(name)),C.code_root+filesep),"Wrong REQ-ML visualization function: %s",name);
end
root=fullfile(C.experiment_root,"analysis",C.estimation_run);
reportRoot=fullfile(root,"roi_reports");
d=dir(fullfile(reportRoot,"*","roi_statistics.csv"));
assert(~isempty(d),"No ROI reports found. Run run_roi_analysis first.");
[~,ix]=sort(string({d.folder}),"descend");
source=fullfile(d(ix(1)).folder,d(ix(1)).name);
T=readtable(source,"TextType","string");
% Select only the settings in the current config. Do not silently plot a
% stale ROI report with different bounds or incomplete jobs.
T=T(ismember(T.M,C.M_values)&T.step_pixels==C.step_pixels,:);
if ischar(C.frequencies)||isstring(C.frequencies)
    assert(string(C.frequencies)=="all");
    dirs=dir(fullfile(C.experiment_root,"processed",C.processed_run,"*Hz"));
    dirs=dirs([dirs.isdir]);freq=[];
    for k=1:numel(dirs)
        tok=regexp(dirs(k).name,'^([0-9]+(?:\.[0-9]+)?)Hz$','tokens','once');
        if ~isempty(tok),freq(end+1)=str2double(tok{1});end %#ok<AGROW>
    end
else
    freq=C.frequencies;
end
freq=unique(freq(:));
T=T(ismember(T.frequency_hz,freq),:);
names=string(C.roi_names(:));
if isempty(names),names="full_fov";end
T=T(ismember(T.roi,names),:);
assert(~isempty(T)&&~isempty(freq)&&height(T)==numel(freq)*numel(unique(C.M_values))*numel(names)&& ...
    height(unique(T(:,["frequency_hz","M","step_pixels","roi"])))==height(T), ...
    "Latest ROI report does not cover current settings. Run run_roi_analysis again.");
for k=1:numel(C.roi_names)
    bounds=T(T.roi==names(k),["xmin_mm","xmax_mm","zmin_mm","zmax_mm"]);
    assert(all(abs(table2array(bounds)-C.roi_bounds_mm(k,:))<1e-9,"all"), ...
        "ROI bounds changed. Run run_roi_analysis again.");
end
T.cv_before_pct=cv(T.std_before_m_s,T.mean_before_m_s,T.n_valid);
T.cv_after_pct=cv(T.std_after_m_s,T.mean_after_m_s,T.n_retained);
% Sample SD with only one retained center is not a meaningful error bar.
T.std_before_m_s(T.n_valid<2)=NaN;
T.std_after_m_s(T.n_retained<2)=NaN;
out=fullfile(root,"roi_figures",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);
writetable(T,fullfile(out,"plotted_roi_statistics.csv"));
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
colors=roiColors(names,theme);
combos=unique(T(:,["M","step_pixels"]),"rows","stable");
for k=1:height(combos)
    M=combos.M(k);step=combos.step_pixels(k);
    Tk=T(T.M==M&T.step_pixels==step,:);
    suffix="_M"+replace(string(M),".","p")+"_step"+string(step);
    % Separate before and after plots with identical SWS and CV axes.
    sw=[Tk.mean_before_m_s-Tk.std_before_m_s;Tk.mean_before_m_s+Tk.std_before_m_s; ...
        Tk.mean_after_m_s-Tk.std_after_m_s;Tk.mean_after_m_s+Tk.std_after_m_s; ...
        Tk.mean_before_m_s;Tk.mean_after_m_s;C.sws_limits(:)];
    sw=sw(isfinite(sw));swsRange=[max(0,min(sw)),max(sw)];
    cvValues=[Tk.cv_before_pct;Tk.cv_after_pct];cvValues=cvValues(isfinite(cvValues));
    cvRange=[0,max([1;cvValues])*1.1];
    for stage=["before","after"]
        plotMetric(Tk,names,colors,"mean_"+stage+"_m_s","std_"+stage+"_m_s", ...
            "SWS [m/s]",swsRange,theme,fullfile(out,"sws_"+stage+suffix),C.formats);
        plotMetric(Tk,names,colors,"cv_"+stage+"_pct","", ...
            "Spatial CV [%]",cvRange,theme,fullfile(out,"cv_"+stage+suffix),C.formats);
    end
    plotMetric(Tk,names,colors,"retained_pct","","Retention [%]",[0 100], ...
        theme,fullfile(out,"retention"+suffix),C.formats);
end
% Draw fixed ROI rectangles over the saved maps (all selected jobs).
% B-mode uses the same verified native physical axes as the basic renderer.
for hz=freq(:)'
    for M=unique(C.M_values(:)')
        model="adaptive_req_full21_unified_pilot_t160_leaf2_v1";
        job=fullfile(C.experiment_root,"estimates",C.estimation_run,"REQ-ML",model, ...
            string(hz)+"Hz","M"+string(M),"step"+string(C.step_pixels));
        sample=fullfile(C.experiment_root,"processed",C.processed_run,string(hz)+"Hz","wavefield_sample.mat");
        V=load(fullfile(job,"quality_mask_target85_v1.mat"),"quality_result","provenance");
        Q=V.quality_result;
        assert(Q.frequency_hz==hz&&Q.M==M&&Q.step_pixels==C.step_pixels&& ...
            V.provenance.identity.processed_run==C.processed_run,"Saved map identity mismatch.");
        suffix="_"+string(hz)+"Hz_M"+replace(string(M),".","p")+"_step"+string(C.step_pixels);
        before=Q.original_sws_map;before(~Q.original_valid_mask)=NaN;
        drawMap(Q,before,C,names,colors,theme,fullfile(out,"roi_sws_before"+suffix));
        drawMap(Q,Q.masked_sws_map,C,names,colors,theme,fullfile(out,"roi_sws_after"+suffix));
        if C.show_bmode&&~isempty(C.roi_names)
            drawBmode(sample,C,names,colors,theme,fullfile(out,"roi_bmode"+suffix));
        end
    end
end
S=struct("source_csv",string(source),"output_directory",out,"n_rows",height(T));
fprintf("ROI plots source: %s\nROI plots output: %s\n",source,out);
end

function v=cv(sd,mu,n)
v=100*sd./mu;
v(~isfinite(v)|mu<=0|n<2)=NaN;
end

function c=roiColors(names,theme)
% Fixed scientific colors: inclusion blue, background red.
c=lines(numel(names));
for k=1:numel(names)
    name=lower(names(k));
    if contains(name,"inclusion")||contains(name,"hard")
        c(k,:)=[0.20 0.40 0.82];
    elseif contains(name,"background")||contains(name,"soft")
        c(k,:)=[0.86 0.25 0.25];
    elseif name=="full_fov"
        c(k,:)=theme.rgb.gray.main;
    end
end
end

function plotMetric(T,names,colors,yName,sdName,yLabel,yRange,theme,base,formats)
fig=figure("Visible","off","Color","w","Position",[100 100 650 460]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");
freq=unique(T.frequency_hz);
for k=1:numel(names)
    R=sortrows(T(T.roi==names(k),:),"frequency_hz");
    y=R.(yName);c=colors(k,:);
    plot(ax,R.frequency_hz,y,"-o","Color",c,"MarkerFaceColor",c, ...
        "LineWidth",1.5,"MarkerSize",5,"DisplayName",replace(names(k),"_"," "));
    if sdName~=""
        sd=R.(sdName);ok=isfinite(y)&isfinite(sd);
        errorbar(ax,R.frequency_hz(ok),y(ok),sd(ok),"LineStyle","none", ...
            "Color",c,"LineWidth",1.2,"CapSize",6,"HandleVisibility","off");
    end
end
xlabel(ax,"Frequency [Hz]");ylabel(ax,yLabel);
xticks(ax,freq);ylim(ax,yRange);
legend(ax,"Location","best","Interpreter","none");box(ax,"on");
reqml.viz.applyFigureStyle(fig,theme);
exportSet(fig,base,formats,"vector");
end

function drawMap(Q,v,C,names,colors,theme,base)
fig=figure("Visible","off","Color","w","Position",[100 100 600 650]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);h=imagesc(ax,Q.x_mm,Q.z_mm,v);h.AlphaData=double(isfinite(v));
axis(ax,"image");ax.YDir="reverse";ax.Color=[.82 .82 .82];
colormap(ax,reqml.viz.mapColormap("sws",256));clim(ax,C.sws_limits);
cb=colorbar(ax);cb.Label.String="SWS [m/s]";
rectangles(ax,C,names,colors);xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");
reqml.viz.applyFigureStyle(fig,theme);exportSet(fig,base,C.formats,"image");
end

function drawBmode(sample,C,names,colors,theme,base)
try
    S=load(sample,"wavefield_sample");w=S.wavefield_sample;a=w.acquisition;
    if ~isfield(a,"bmode_available")||~a.bmode_available|| ...
            ~isfield(a,"acquisition_format")||string(a.acquisition_format)~="verasonics_lab"
        fprintf("B-mode ROI plot skipped: absent or no verified axes.\n");return
    end
    source=string(w.provenance.source_file);name=string(a.bmode_variable);
    V=load(source,char(name),"metadata");b=abs(double(V.(char(name))));
    x=double(V.metadata.map.bmodeXmm(:)');z=double(V.metadata.map.bmodeZmm(:));
    assert(isequal(size(b),[numel(z),numel(x)])&&all(isfinite(x))&&all(isfinite(z))&& ...
        all(diff(x)>0)&&all(diff(z)>0)&&all(isfinite(b(:)))&&max(b(:))>0);
catch e
    warning("swseval:OptionalBmode","B-mode ROI plot skipped: %s",e.message);return
end
fig=figure("Visible","off","Color","w","Position",[100 100 600 650]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);imagesc(ax,x,z,20*log10(max(b/max(b(:)),1e-3)));
axis(ax,"image");ax.YDir="reverse";colormap(ax,gray(256));clim(ax,[-60 0]);
cb=colorbar(ax);cb.Label.String="B-mode magnitude [dB re. maximum]";
rectangles(ax,C,names,colors);xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");
reqml.viz.applyFigureStyle(fig,theme);exportSet(fig,base,C.formats,"image");
end

function rectangles(ax,C,names,colors)
hold(ax,"on");
for k=1:numel(C.roi_names)
    b=C.roi_bounds_mm(k,:);
    rectangle(ax,"Position",[b(1) b(3) b(2)-b(1) b(4)-b(3)], ...
        "EdgeColor",colors(k,:),"LineWidth",1.8);
    text(ax,b(1),b(3),replace(names(k),"_"," "),"Color",colors(k,:), ...
        "BackgroundColor","w","FontSize",9,"VerticalAlignment","bottom", ...
        "Interpreter","none","Clipping","on");
end
hold(ax,"off");
end

function exportSet(fig,base,formats,pdfType)
formats=unique(lower(string(formats)),"stable");
assert(~isempty(formats)&&all(ismember(formats,["png","pdf","tif","tiff","fig"])));
other=formats(formats~="fig");
if ~isempty(other)
    reqml.viz.exportFigure(fig,base,Formats=other,ResolutionDPI=300,PdfContentType=pdfType);
end
if any(formats=="fig"),savefig(fig,base+".fig");end
end
