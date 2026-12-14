function S=basic_estimation_comparison_plots(J,C,root,plotMaps)
if nargin<4,plotMaps=true;end
%BASIC_ESTIMATION_COMPARISON_PLOTS Plot a matching saved multi-estimator ROI report.
% No model loading, estimator inference or mask scoring.
signature=basic_estimation_roi_signature(J,C);
d=dir(fullfile(root,"multi_roi_reports","*","roi_signature.mat"));
assert(~isempty(d),"Run run_roi_analysis first.");
[~,ix]=sort(string({d.folder}),"descend");source="";
for k=ix(:)'
    L=load(fullfile(d(k).folder,d(k).name),"signature");
    if isequaln(L.signature,signature)
        source=fullfile(d(k).folder,"roi_statistics.csv");break
    end
end
assert(source~=""&&isfile(source),"No ROI report matches current inputs, estimators and ROI bounds. Run run_roi_analysis.");
T=readtable(source,"TextType","string");
names=string(C.roi_names(:));if isempty(names),names="full_fov";end
T=T(ismember(T.roi,names),:);
methods=["req_directional","req_diffuse","aia","adaptive_req","adaptive_req_masked"];
selected=C.estimators;
if C.apply_quality_mask&&any(selected=="adaptive_req"),selected(end+1)="adaptive_req_masked";end
methods=methods(ismember(methods,selected));
assert(height(T)==height(unique(T(:,["frequency_hz","M","step_pixels","estimator","roi"])))&& ...
    height(T)==numel(names)*(height(J)+nnz(J.estimator=="adaptive_req")*double(C.apply_quality_mask)), ...
    "ROI report is incomplete or duplicated.");
out=fullfile(root,"roi_figures",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));mkdir(out);
writetable(T,fullfile(out,"plotted_roi_statistics.csv"));
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
combos=unique(T(:,["M","step_pixels"]),"rows","stable");
for k=1:height(combos)
    M=combos.M(k);step=combos.step_pixels(k);R=T(T.M==M&T.step_pixels==step,:);
    suffix="_M"+replace(string(M),".","p")+"_step"+string(step);
    % Shared vertical limits across methods and ROIs, including common support.
    sw=[C.sws_limits(:);R.mean_sws_m_s;R.mean_sws_m_s-R.sd_sws_m_s;R.mean_sws_m_s+R.sd_sws_m_s; ...
        R.common_mean_sws_m_s;R.common_mean_sws_m_s-R.common_sd_sws_m_s;R.common_mean_sws_m_s+R.common_sd_sws_m_s];
    sw=sw(isfinite(sw));swRange=[max(0,min(sw)),max(sw)];
    cv=[R.cv_pct;R.common_cv_pct];cvRange=[0,1.1*max([1;cv(isfinite(cv))])];
    for name=names(:)'
        X=R(R.roi==name,:);base=fullfile(out,"comparison_"+string(matlab.lang.makeValidName(char(name))));
        metricPlot(X,"estimator",methods,methodColors(methods,theme),"mean_sws_m_s","sd_sws_m_s", ...
            "SWS [m/s]",swRange,theme,base+"_sws"+suffix,C.formats);
        metricPlot(X,"estimator",methods,methodColors(methods,theme),"cv_pct","", ...
            "Spatial CV [%]",cvRange,theme,base+"_cv"+suffix,C.formats);
        % Only the masked method has a retention figure. Numerical valid
        % coverage for all methods remains in the exported ROI table.
        masked=methods(methods=="adaptive_req_masked");
        if ~isempty(masked)
            Xm=X(X.estimator=="adaptive_req_masked",:);
            metricPlot(Xm,"estimator",masked,methodColors(masked,theme),"coverage_pct","", ...
                "Retention [%]",[0 100],theme,base+"_retention"+suffix,C.formats);
        end
        unmasked=methods(methods~="adaptive_req_masked");
        if numel(unmasked)>1
            metricPlot(X,"estimator",unmasked,methodColors(unmasked,theme),"common_mean_sws_m_s","common_sd_sws_m_s", ...
                "SWS [m/s]",swRange,theme,base+"_common_sws"+suffix,C.formats);
            metricPlot(X,"estimator",unmasked,methodColors(unmasked,theme),"common_cv_pct","", ...
                "Spatial CV [%]",cvRange,theme,base+"_common_cv"+suffix,C.formats);
        end
    end
    % Preserve per-method ROI curves with standard inclusion/background colors.
    for method=methods
        X=R(R.estimator==method,:);base=fullfile(out,method);
        metricPlot(X,"roi",names,roiColors(names,theme),"mean_sws_m_s","sd_sws_m_s","SWS [m/s]", ...
            swRange,theme,base+"_sws"+suffix,C.formats);
        metricPlot(X,"roi",names,roiColors(names,theme),"cv_pct","","Spatial CV [%]", ...
            cvRange,theme,base+"_cv"+suffix,C.formats);
        if method=="adaptive_req_masked"
            metricPlot(X,"roi",names,roiColors(names,theme),"coverage_pct","","Retention [%]",[0 100], ...
                theme,base+"_retention"+suffix,C.formats);
        end
    end
end
% Independent physical ROI maps (and B-mode overlays when aligned).
if plotMaps
C.draw_rois=true;
for k=1:height(J)
    j=J(k,:);Q=basic_estimation_view(j,C);
    j.output_dir=fullfile(out,"maps",j.estimator,sprintf("%gHz",j.frequency_hz), ...
        "M"+string(j.M),"step"+string(j.step_pixels));
    basic_estimation_render(Q,j,C);
end
end
S=struct("source_csv",source,"output_directory",out,"n_rows",height(T));
fprintf("ROI plots: %s\n",out);
end
function c=methodColors(names,theme)
% Use the shared paper palette rather than hard-coded approximations.
known=["adaptive_req","adaptive_req_masked","req_directional","req_diffuse","aia"];
palette=[theme.paper.adaptive;theme.paper.adaptive_masked;theme.paper.directional; ...
    theme.paper.diffuse;theme.paper.aia];
[tf,ix]=ismember(names,known);assert(all(tf));c=palette(ix,:);
end
function c=roiColors(names,theme)
c=lines(numel(names));
for k=1:numel(names)
    name=lower(names(k));
    if contains(name,"inclusion")||contains(name,"hard"),c(k,:)=theme.paper.material_inclusion;end
    if contains(name,"background")||contains(name,"soft"),c(k,:)=theme.paper.material_background;end
end
end
function metricPlot(T,key,names,colors,yName,sdName,yLabel,yRange,theme,base,formats)
fig=figure("Visible","off","Color","w","Position",[100 100 680 470]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");
for k=1:numel(names)
    R=sortrows(T(T.(key)==names(k),:),"frequency_hz");
    y=R.(yName);c=colors(k,:);
    style="-";marker="o";label=replace(names(k),"_"," ");
    if key=="estimator"
        keys=["req_directional","req_diffuse","aia","adaptive_req","adaptive_req_masked"];
        labels=["REQ directional","REQ diffuse","AIA","Adaptive REQ","Adaptive + QM"];
        label=labels(keys==names(k));
        if names(k)=="adaptive_req_masked",style="--";marker="s";end
    end
    plot(ax,R.frequency_hz,y,"LineStyle",style,"Marker",marker, ...
        "Color",c,"MarkerFaceColor",c,"LineWidth",1.5, ...
        "MarkerSize",5,"DisplayName",label);
    if sdName~=""
        sd=R.(sdName);ok=isfinite(y)&isfinite(sd);
        errorbar(ax,R.frequency_hz(ok),y(ok),sd(ok),"LineStyle","none","Color",c, ...
            "LineWidth",1.2,"CapSize",6,"HandleVisibility","off");
    end
end
xlabel(ax,"Frequency [Hz]");ylabel(ax,yLabel);xticks(ax,unique(T.frequency_hz));ylim(ax,yRange);
legend(ax,"Location","best","Interpreter","none","Box","off");box(ax,"on");
reqml.viz.applyFigureStyle(fig,theme);
formats=unique(lower(string(formats)),"stable");other=formats(formats~="fig");
if ~isempty(other),reqml.viz.exportFigure(fig,base,Formats=other,ResolutionDPI=300,PdfContentType="vector");end
if any(formats=="fig"),savefig(fig,base+".fig");end
end
