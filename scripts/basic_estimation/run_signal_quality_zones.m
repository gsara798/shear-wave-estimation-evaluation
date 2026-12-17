function S=run_signal_quality_zones(reportDirectory,centerMm,innerRadiusMm,outerRadiusMm,o)
%RUN_SIGNAL_QUALITY_ZONES Standalone visually defined circular zone analysis.
% Example (illustrative numbers only):
% S=run_signal_quality_zones(signalResult.output_directory,[20 26],4,12);
% Reads an existing patch_signal_quality.csv. No models, inference,
% quality calculation or basic_estimation_config needed. Optional B-mode
% verification reads only the recorded native B-mode and metadata. The caller supplies
% geometry from B-mode/phantom design, not the risk or SWS maps.
% GenerateDiagnosticFigures=false skips all per-zone plots, but leaves the
% optional B-mode overlay and all CSV statistics unchanged.
arguments
    reportDirectory {mustBeTextScalar}
    centerMm (1,2) double {mustBeFinite}
    innerRadiusMm (1,1) double {mustBePositive,mustBeFinite}
    outerRadiusMm (1,1) double {mustBePositive,mustBeFinite}
    o.BoundsMm (1,4) double = [-Inf Inf -Inf Inf]
    o.Formats (1,:) string = ["png","pdf","fig"]
    o.ResolutionDPI (1,1) double {mustBeInteger,mustBePositive} = 600
    % Disable auxiliary plots when only the manuscript statistics are needed.
    o.GenerateDiagnosticFigures (1,1) logical = true
    o.ReqmlCodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.ShowBModeOverlay (1,1) logical = true
    o.ReferenceSampleFile (1,1) string = ""
    o.BModeDBRange (1,2) double {mustBeFinite} = [-60 0]
    o.ZoneAlpha (1,1) double {mustBeGreaterThanOrEqual(o.ZoneAlpha,0),mustBeLessThanOrEqual(o.ZoneAlpha,1)} = 0.18
    o.ShowPatchCenters (1,1) logical = false
    o.MinBinCount (1,1) double {mustBeInteger,mustBePositive} = 10
    o.SnrEdges (1,:) double = [-Inf -10 0 5 10 15 20 30 Inf]
    o.RepeatabilityEdges (1,:) double = [-Inf 10 15 20 25 30 35 40 Inf]
end
reportDirectory=string(reportDirectory);
assert(innerRadiusMm<outerRadiusMm,"Inner radius must be smaller than outer radius.");
assert(o.BModeDBRange(1)<o.BModeDBRange(2),"Invalid B-mode display range.");
assert(~isempty(o.Formats)&&all(ismember(lower(o.Formats),["png","pdf","fig","tif","tiff"])));
for e={o.SnrEdges,o.RepeatabilityEdges}
    v=e{1};assert(numel(v)>=3&&v(1)==-Inf&&v(end)==Inf&&all(diff(v)>0),"Edges must increase from -Inf to Inf.");
end
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(o.ReqmlCodeRoot,"src"),"-begin");
source=fullfile(reportDirectory,"patch_signal_quality.csv");
assert(isfile(source),"Missing patch_signal_quality.csv. Supply the existing signal quality report directory.");
T=readtable(source,"TextType","string");
required=["estimator","frequency_hz","M","step_pixels","x_mm","z_mm","sws_valid","retained", ...
    "risk","scoreable","harmonic_snr_db","complex_repeatability_db","amplitude_rms_um","residual_rms_um"];
assert(all(ismember(required,string(T.Properties.VariableNames))),"Incomplete patch quality CSV.");
T=T(string(T.estimator)=="adaptive_req",:);
assert(~isempty(T),"Report contains no Adaptive REQ patches.");
for key=["sws_valid","retained","scoreable"]
    v=T.(key);
    if isstring(v)||iscell(v)
        v=lower(string(v));a=str2double(v);a(v=="true")=1;a(v=="false")=0;v=a;
    end
    T.(key)=double(v);
end
assert(all(ismember(T.sws_valid,[0 1]))&&all(ismember(T.retained,[0 1]))&& ...
    all(T.retained<=T.sws_valid),"Report must contain an applied Adaptive REQ quality mask.");
assert(height(unique(T(:,["frequency_hz","M","step_pixels","x_mm","z_mm"]),"rows"))==height(T), ...
    "Duplicate patch centers within frequency/M/step.");
radii=[innerRadiusMm outerRadiusMm];
[T.zone,T.radial_distance_mm]=basic_signal_quality_radial_zones(T.x_mm,T.z_mm,centerMm,radii,o.BoundsMm);
out=fullfile(reportDirectory,"zone_analysis",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
assert(~isfolder(out),"Output directory already exists.");mkdir(out);
settings=struct("center_mm",centerMm,"radii_mm",radii,"bounds_mm",o.BoundsMm, ...
    "min_bin_count",o.MinBinCount,"snr_edges",o.SnrEdges,"repeatability_edges",o.RepeatabilityEdges, ...
    "source_csv",source,"definition","visual_fixed_radial_center_zones_v1");
settings.show_bmode_overlay=o.ShowBModeOverlay;settings.reference_sample_requested=o.ReferenceSampleFile;
settings.bmode_db_range=o.BModeDBRange;settings.zone_alpha=o.ZoneAlpha;settings.show_patch_centers=o.ShowPatchCenters;
writetable(T,fullfile(out,"patch_zone_quality.csv"));
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=o.ResolutionDPI);
zones=["inclusion","interface","background"];
zc=[theme.paper.material_inclusion;theme.rgb.red.main;theme.rgb.green.main];
overlay=struct("status","disabled","reference_sample","","frequency_hz",NaN,"message","");
if o.ShowBModeOverlay
    try
        [sample,hz]=basic_signal_quality_zone_reference(reportDirectory,T,o.ReferenceSampleFile);
        overlay.reference_sample=sample;overlay.frequency_hz=hz;
        fprintf("Exporting B-mode zone overlay: %g Hz\n",hz);
        basic_signal_quality_zone_bmode(sample,T(T.frequency_hz==hz,:),centerMm,radii,o.BoundsMm, ...
            zones,zc,o,theme,fullfile(out,"bmode_zone_overlay"));
        overlay.status="completed";
        fprintf("B-mode zone overlay: %g Hz | %s\n",hz,sample);
    catch e
        overlay.status="skipped";overlay.message=string(e.message);
        warning("Zone analysis B-mode overlay skipped: %s",e.message);
    end
end
settings.bmode_overlay=overlay;
save(fullfile(out,"zone_settings.mat"),"settings");
metrics=["harmonic_snr_db","complex_repeatability_db","amplitude_rms_um","residual_rms_um","risk"];
labels=["Harmonic signal-to-residual ratio [dB]","Complex repeatability [dB]", ...
    "Patch harmonic RMS amplitude [um]","Residual RMS [um]","Predicted risk"];
combos=unique(T(:,["M","step_pixels"]),"rows","stable");
A=table();D=table();B=table();
fprintf("Computing zone statistics from saved patches...\n");
for k=1:height(combos)
    M=combos.M(k);step=combos.step_pixels(k);U=T(T.M==M&T.step_pixels==step,:);
    freq=unique(U.frequency_hz);
    for hz=freq(:)'
        W=U(U.frequency_hz==hz,:);
        for zone=zones
            Z=W(W.zone==zone,:);V=Z(Z.sws_valid==1,:);
            n=height(V);nr=nnz(V.retained==1);pct=NaN;if n>0,pct=100*nr/n;end
            A=[A;table(hz,M,step,zone,height(Z),n,nr,n-nr,pct, ...
                'VariableNames',["frequency_hz","M","step_pixels","zone","n_centers","n_original_valid","n_retained","n_rejected","retention_pct"])]; %#ok<AGROW>
            for m=1:numel(metrics)
                for g=[1 0]
                    Y=V(V.retained==g,:);a=metricValues(Y,metrics(m));
                    nFinite=nnz(isfinite(a));v=sort(a(isfinite(a)));q=quant(v,[.25 .5 .75]);
                    D=[D;table(hz,M,step,zone,metrics(m),groupName(g),height(Y),nFinite,nnz(isinf(a)), ...
                        q(1),q(2),q(3),'VariableNames',["frequency_hz","M","step_pixels","zone","metric","group", ...
                        "n_centers","n_finite","n_infinite","q25","median","q75"])]; %#ok<AGROW>
                end
            end
            for m=1:2
                edges=o.SnrEdges;if m==2,edges=o.RepeatabilityEdges;end
                v=V.(metrics(m));
                for b=1:numel(edges)-1
                    ix=isfinite(v)&v>=edges(b)&v<edges(b+1);nb=nnz(ix);rb=nnz(ix&V.retained==1);
                    pct=NaN;if nb>0,pct=100*rb/nb;end
                    B=[B;table(hz,M,step,zone,metrics(m),b,edges(b),edges(b+1),nb,rb,pct,nb>=o.MinBinCount, ...
                        'VariableNames',["frequency_hz","M","step_pixels","zone","metric","bin","lower","upper", ...
                        "n_original_valid","n_retained","retention_pct","shown_in_plot"])]; %#ok<AGROW>
                end
            end
        end
    end
end
writetable(A,fullfile(out,"zone_summary.csv"));
writetable(D,fullfile(out,"zone_quality_distributions.csv"));
writetable(B,fullfile(out,"zone_retention_bins.csv"));
fprintf("Zone statistics saved: %s\n",out);
% Export diagnostics only after saving the complete numerical report.
if o.GenerateDiagnosticFigures
    for k=1:height(combos)
        M=combos.M(k);step=combos.step_pixels(k);U=T(T.M==M&T.step_pixels==step,:);
        freq=unique(U.frequency_hz);
        dest=fullfile(out,"M"+replace(string(M),".","p")+"_step"+string(step));mkdir(dest);
        for hz=freq(:)'
            W=U(U.frequency_hz==hz,:);
            zoneMap(W,centerMm,radii,zones,zc,o,theme,fullfile(dest,"zones_"+string(hz)+"Hz"));
        end
        for zone=zones
            Z=U(U.zone==zone&U.sws_valid==1,:);folder=fullfile(dest,zone);mkdir(folder);
            for m=1:4
                boxPlot(Z,freq,metrics(m),labels(m),o,theme,fullfile(folder,"box_"+metrics(m)));
            end
            for m=1:2
                W=B(B.M==M&B.step_pixels==step&B.zone==zone&B.metric==metrics(m),:);
                retentionPlot(W,"frequency_hz",freq,lines(numel(freq)),labels(m),o,theme,fullfile(folder,"retention_vs_"+metrics(m)));
            end
        end
        for hz=freq(:)'
            for m=1:2
                W=B(B.M==M&B.step_pixels==step&B.frequency_hz==hz&B.metric==metrics(m),:);
                retentionPlot(W,"zone",zones,zc,labels(m),o,theme,fullfile(dest,"zone_comparison_"+metrics(m)+"_"+string(hz)+"Hz"));
            end
        end
    end
else
    fprintf("Auxiliary zone figures skipped.\n");
end
S=struct("output_directory",out,"ZoneSummary",A,"Distributions",D,"RetentionBins",B,"BModeOverlay",overlay);
fprintf("Zone analysis: %s\n",out);disp(A);
end

function zoneMap(T,center,radii,zones,colors,o,theme,base)
fig=figure("Visible","off","Color","w","Position",[100 100 640 650]);guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");
for k=1:numel(zones)
    q=T.zone==zones(k);
    scatter(ax,T.x_mm(q),T.z_mm(q),12,colors(k,:),"filled","DisplayName",zones(k));
end
q=T.zone=="outside";if any(q),scatter(ax,T.x_mm(q),T.z_mm(q),8,[.7 .7 .7],"filled","DisplayName","outside");end
t=linspace(0,2*pi,361);
for r=radii
    plot(ax,center(1)+r*cos(t),center(2)+r*sin(t),"k-","LineWidth",1,"HandleVisibility","off");
end
axis(ax,"equal");ax.YDir="reverse";xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");box(ax,"on");
legend(ax,"Location","best");finish(fig,theme,base,o);
end
function boxPlot(T,freq,field,label,o,theme,base)
if isempty(T)||~any(isfinite(metricValues(T,field))),return;end
fig=figure("Visible","off","Color","w","Position",[100 100 760 490]);guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");colors=[theme.rgb.teal.main;theme.rgb.orange.main];seen=false(1,2);ticks=strings(numel(freq),1);
for j=1:numel(freq)
    n=zeros(1,2);
    for k=1:2
        g=2-k;V=T(T.frequency_hz==freq(j)&T.retained==g,:);
        v=metricValues(V,field);v=v(isfinite(v));n(k)=numel(v);
        if isempty(v),continue;end
        pos=j+(2*k-3)*.19;
        b=boxchart(ax,repmat(pos,numel(v),1),v,"BoxWidth",.32,"BoxFaceColor",colors(k,:), ...
            "MarkerColor",colors(k,:),"MarkerStyle",".","DisplayName",groupName(g));
        if seen(k),b.HandleVisibility="off";else,seen(k)=true;end
    end
    ticks(j)=string(freq(j))+" Hz ("+string(n(1))+"/"+string(n(2))+")";
end
xticks(ax,1:numel(freq));xticklabels(ax,ticks);xtickangle(ax,25);xlim(ax,[.5 numel(freq)+.5]);
xlabel(ax,"Frequency [Hz]; n = retained / rejected valid");ylabel(ax,label);box(ax,"on");legend(ax,"Location","best");
finish(fig,theme,base,o);
end
function retentionPlot(T,key,groups,colors,label,o,theme,base)
if isempty(T)||~any(T.shown_in_plot),return;end
fig=figure("Visible","off","Color","w","Position",[100 100 760 490]);guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");E=sortrows(unique(T(:,["bin","lower","upper"]),"rows"),"bin");ticks=strings(height(E),1);
for b=1:height(E)
    if isinf(E.lower(b)),ticks(b)="<"+string(E.upper(b));
    elseif isinf(E.upper(b)),ticks(b)=">="+string(E.lower(b));
    else,ticks(b)=string(E.lower(b))+" to "+string(E.upper(b));end
end
for j=1:numel(groups)
    V=sortrows(T(T.(key)==groups(j),:),"bin");if isempty(V),continue;end
    y=V.retention_pct;y(~V.shown_in_plot)=NaN;
    if ~any(isfinite(y)),continue;end
    name=string(groups(j));if key=="frequency_hz",name=name+" Hz";end
    plot(ax,V.bin,y,"-o","Color",colors(j,:),"MarkerFaceColor",colors(j,:),"DisplayName",name);
end
xticks(ax,E.bin);xticklabels(ax,ticks);xtickangle(ax,25);xlim(ax,[.5 height(E)+.5]);ylim(ax,[0 100]);
xlabel(ax,label);ylabel(ax,"Retention of original valid centers [%]");box(ax,"on");legend(ax,"Location","best");
finish(fig,theme,base,o);
end
function a=metricValues(T,key)
a=T.(key);if key=="risk",a(T.scoreable~=1)=NaN;end
end
function q=quant(v,p)
q=nan(size(p));if isempty(v),return;end
i=1+(numel(v)-1)*p;l=floor(i);u=ceil(i);q=reshape(v(l),size(p))+(i-l).*(reshape(v(u),size(p))-reshape(v(l),size(p)));
end
function s=groupName(g)
if g==1,s="retained";else,s="rejected valid";end
end
function finish(fig,theme,base,o)
reqml.viz.applyFigureStyle(fig,theme);
fprintf("Exporting diagnostic: %s\n",base);
basic_signal_quality_export(fig,base,o.Formats,"vector",o.ResolutionDPI);
end
