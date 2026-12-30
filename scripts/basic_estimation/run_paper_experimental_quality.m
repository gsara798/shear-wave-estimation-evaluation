function F=run_paper_experimental_quality(zoneDirectory,o)
%RUN_PAPER_EXPERIMENTAL_QUALITY Replot the frozen inclusion diffuse-like zones.
% Only unfiltered, M=2, step=2, 300-600 Hz, Adaptive REQ originally valid
% centers. No temporal processing, inference, mask scoring or zone tuning.
% Uses raw patch values for boxcharts and existing binned retention statistics.
% The paper figure shows zones, retention and complex repeatability only.
% GenerateDiagnosticFigures=false skips auxiliary plots (including SNR).
% FinalFigureDirectory optionally copies the PDF to experimental_quality.pdf
% in an existing folder, replacing the previous final copy if present.
arguments
    % Explicit report prevents accidental reuse of superseded zone geometry.
    zoneDirectory (1,1) string
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.FinalFigureDirectory (1,1) string = ""
    o.Formats (1,:) string = ["png","pdf"]
    o.ResolutionDPI (1,1) double {mustBeInteger,mustBePositive} = 600
    % False exports only the compact manuscript figure (no auxiliary figures).
    o.GenerateDiagnosticFigures (1,1) logical = true
    % Reference B-mode uses the same saved signal-quality acquisition.
    o.ReferenceFrequency (1,1) double {mustBeMember(o.ReferenceFrequency,[300 400 500 600])} = 400
end
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
if o.FinalFigureDirectory~=""
    assert(isfolder(o.FinalFigureDirectory)&&any(o.Formats=="pdf"), ...
        "FinalFigureDirectory requires an existing folder and PDF export.");
end
assert(contains(zoneDirectory,filesep+"2026Feb19_inc_rswe"+filesep+"analysis"+filesep+"not_filtered"+filesep), ...
    "Expected the unfiltered inclusion diffuse-like zone report.");
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
addpath(fullfile(o.CodeRoot,"src"),"-begin");
L=load(fullfile(zoneDirectory,"zone_settings.mat"),"settings");s=L.settings;
% Geometry is frozen by the supplied report, not hard-coded in this exporter.
% The saved labels and counts are independently checked below.
assert(isfield(s,"definition")&&string(s.definition)=="visual_fixed_radial_center_zones_v1", ...
    "Unexpected zone definition.");
T=readtable(fullfile(zoneDirectory,"patch_zone_quality.csv"),TextType="string");
T=T(T.M==2&T.step_pixels==2&T.estimator=="adaptive_req"&ismember(T.frequency_hz,300:100:600),:);
for key=["sws_valid","retained"]
    v=T.(key);
    if isstring(v)||iscell(v),w=lower(string(v));v=str2double(w);v(w=="true")=1;v(w=="false")=0;end
    assert(all(ismember(v,[0 1])));T.(key)=logical(v);
end
assert(~isempty(T)&&all(~T.retained|T.sws_valid));
assert(height(unique(T(:,["frequency_hz","x_mm","z_mm"])))==height(T));
zone=basic_signal_quality_radial_zones(T.x_mm,T.z_mm,s.center_mm,s.radii_mm,s.bounds_mm);
assert(all(zone==T.zone),"Saved patch labels differ from frozen zone geometry.");
T=T(T.zone~="outside",:);
A=readtable(fullfile(zoneDirectory,"zone_summary.csv"),TextType="string");
A=A(A.M==2&A.step_pixels==2&ismember(A.frequency_hz,300:100:600),:);
B=readtable(fullfile(zoneDirectory,"zone_retention_bins.csv"),TextType="string");
B=B(B.M==2&B.step_pixels==2&ismember(B.frequency_hz,300:100:600),:);
D=readtable(fullfile(zoneDirectory,"zone_quality_distributions.csv"),TextType="string");
D=D(D.M==2&D.step_pixels==2&ismember(D.frequency_hz,300:100:600),:);
zones=["inclusion","interface","background"];freq=300:100:600;
metrics=["harmonic_snr_db","complex_repeatability_db"];
labels=["Harmonic signal-to-residual ratio (dB)","Complex repeatability (dB)"];
assert(height(A)==12&&height(unique(A(:,["zone","frequency_hz"])))==12);
for j=1:3
    for k=1:4
        Q=T(T.zone==zones(j)&T.frequency_hz==freq(k),:);
        R=A(A.zone==zones(j)&A.frequency_hz==freq(k),:);
        assert(height(R)==1&&nnz(Q.sws_valid)==R.n_original_valid&&nnz(Q.retained)==R.n_retained, ...
            "Saved zone counts do not match patch data.");
    end
end
Tzones=T; % all centers for independent geometric B-mode verification
T=T(T.sws_valid,:);
D=D(ismember(D.metric,metrics),:);B=B(ismember(B.metric,metrics),:);
t=reqml.viz.figureTheme(FontSizePt=8,ResolutionDPI=o.ResolutionDPI);
colors=[t.paper.adaptive;t.paper.diffuse];
out=fullfile(o.OutputRoot,"quality_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(A,fullfile(out,"zone_summary.csv"));
writetable(D,fullfile(out,"zone_quality_distributions.csv"));
writetable(B,fullfile(out,"zone_retention_bins.csv"));
save(fullfile(out,"zone_settings.mat"),"s","zoneDirectory");
% Only the optional diagnostics need the SNR distribution.
repeatIndex=find(metrics=="complex_repeatability_db");
lim=nan(numel(metrics),2);
plotMetrics=repeatIndex;
if o.GenerateDiagnosticFigures,plotMetrics=1:numel(metrics);end
for m=plotMetrics
    v=T.(metrics(m));v=v(isfinite(v));assert(~isempty(v),"Missing finite quality data.");
    lim(m,:)=[5*floor(min(v)/5),5*ceil(max(v)/5)];
    if diff(lim(m,:))==0,lim(m,2)=lim(m,1)+5;end
end
zc=[t.paper.material_inclusion;t.rgb.red.main;t.rgb.green.main];
% Regenerate the native B-mode overlay instead of silently skipping a missing
% old export. Use the same acquisition and original zone definition.
reportDirectory=string(fileparts(s.source_csv));
expectedReport=string(fileparts(fileparts(zoneDirectory)));
assert(reportDirectory==expectedReport,"Zone source report differs from its parent directory.");
marker=filesep+"analysis"+filesep+"not_filtered"+filesep;
assert(contains(reportDirectory,marker),"Missing unfiltered acquisition path.");
experimentRoot=extractBefore(reportDirectory,marker);
requested=fullfile(experimentRoot,"processed","not_filtered", ...
    string(o.ReferenceFrequency)+"Hz","wavefield_sample.mat");
fprintf("Resolving B-mode reference: %g Hz\n",o.ReferenceFrequency);
[sample,hz,referenceMode]=basic_signal_quality_zone_reference(reportDirectory,Tzones,requested);
% One-row paper figure. Original validity filtering and zone counts are unchanged.
fprintf("Generating compact manuscript figure...\n");
compactQuality(sample,s,A,T,zones,zc,colors,metrics(repeatIndex),lim(repeatIndex,:),freq,t,o,out);
overlay=struct("reference_sample",sample,"frequency_hz",hz,"reference_mode",referenceMode, ...
    "export_resolution_dpi",o.ResolutionDPI);
save(fullfile(out,"zone_settings.mat"),"s","zoneDirectory","overlay");
fprintf("Compact manuscript figure saved: %s\n",out);
if o.GenerateDiagnosticFigures
    overlayOptions=struct("ZoneAlpha",s.zone_alpha,"BModeDBRange",s.bmode_db_range, ...
        "ShowPatchCenters",false,"Formats",o.Formats);
    basic_signal_quality_zone_bmode(sample,Tzones(Tzones.frequency_hz==hz,:), ...
        s.center_mm,s.radii_mm,s.bounds_mm,zones,zc,overlayOptions,t,fullfile(out,"bmode_zone_overlay"));
    % Compact six-panel figure, plus independently exportable panels.
    % Shared frequency label and row-specific quality labels reduce repetition.
    f=newFig(t.figure.double_column_width_in,1.75*t.figure.paper_row_height_in);
    tl=tiledlayout(f,2,3,"TileSpacing","compact","Padding","compact");
    for m=1:2
        for j=1:3
            ax=nexttile(tl);drawBoxes(ax,T(T.zone==zones(j),:),metrics(m),freq,colors,lim(m,:),m==1&&j==1);
            if m==1,title(ax,upperFirst(zones(j)),"FontWeight","normal");end
            xlabel(ax,"");
            if m==1,xticklabels(ax,[]);end
            if j==1,ylabel(ax,labels(m));else,yticks(ax,[]);end
        end
    end
    xlabel(tl,"Frequency (Hz)");
    finish(f,t,o,fullfile(out,"quality_by_zone"));
    for m=1:2
        for j=1:3
            f=newFig(t.figure.paper_three_panel_width_in,t.figure.paper_panel_height_in);
            ax=axes(f,"Position",[.23 .18 .73 .77]);
            drawBoxes(ax,T(T.zone==zones(j),:),metrics(m),freq,colors,lim(m,:),m==1&&j==1);
            ylabel(ax,labels(m));finish(f,t,o,fullfile(out,metrics(m)+"_"+zones(j)));
        end
    end
    % Retention by frequency: conditional on original valid SWS estimates.
    f=newFig(t.figure.paper_two_panel_width_in,t.figure.paper_panel_height_in);
    ax=axes(f);hold(ax,"on");
    for j=1:3
        R=sortrows(A(A.zone==zones(j),:),"frequency_hz");
        plot(ax,R.frequency_hz,R.retention_pct,"-o","Color",zc(j,:), ...
            "MarkerFaceColor",zc(j,:),"MarkerSize",4,"LineWidth",1.3,"DisplayName",upperFirst(zones(j)));
    end
    xticks(ax,freq);xlim(ax,[280 620]);ylim(ax,[0 105]);yticks(ax,0:25:100);
    xlabel(ax,"Frequency (Hz)");ylabel(ax,"Retention (%)");legend(ax,"Location","best","Box","off","FontSize",7);
    finish(f,t,o,fullfile(out,"retention_by_zone_frequency"));
    % Alternative quality-retention curves: frequency-specific lines in each zone.
    fc=[t.paper.directional;t.paper.diffuse;t.paper.aia;t.paper.adaptive];
    for m=1:2
        f=newFig(t.figure.double_column_width_in,t.figure.paper_row_height_in);
        tl=tiledlayout(f,1,3,"TileSpacing","compact","Padding","compact");
        E=sortrows(unique(B(B.metric==metrics(m),["bin","lower","upper"])),"bin");
        ticks=strings(height(E),1);
        for b=1:height(E)
            if isinf(E.lower(b)),ticks(b)="<"+string(E.upper(b));
            elseif isinf(E.upper(b)),ticks(b)=">="+string(E.lower(b));
            else,ticks(b)=string(E.lower(b))+"–"+string(E.upper(b));end
        end
        for j=1:3
            ax=nexttile(tl);hold(ax,"on");
            for k=1:4
                R=sortrows(B(B.metric==metrics(m)&B.zone==zones(j)&B.frequency_hz==freq(k),:),"bin");
                y=R.retention_pct;y(R.n_original_valid<s.min_bin_count)=NaN;
                plot(ax,R.bin,y,"-o","Color",fc(k,:),"MarkerFaceColor",fc(k,:),"MarkerSize",3, ...
                    "DisplayName",string(freq(k))+" Hz");
            end
            xticks(ax,E.bin);xticklabels(ax,ticks);xtickangle(ax,35);xlim(ax,[.5 height(E)+.5]);ylim(ax,[0 105]);yticks(ax,0:25:100);
            xlabel(ax,labels(m));ylabel(ax,"Retention (%)");title(ax,upperFirst(zones(j)),"FontWeight","normal");
            if j==1,legend(ax,"Location","best","Box","off","FontSize",6);end
        end
        finish(f,t,o,fullfile(out,"retention_vs_"+metrics(m)));
    end
else
    fprintf("Auxiliary manuscript figures skipped.\n");
end
F=struct("output_directory",out,"ZoneSummary",A,"Distributions",D,"RetentionBins",B,"BModeOverlay",overlay);
if o.FinalFigureDirectory~=""
    src=fullfile(out,"experimental_quality_compact.pdf");
    info=dir(src);
    assert(isscalar(info)&&info.bytes>0,"Missing or empty compact PDF: %s",src);
    dst=fullfile(o.FinalFigureDirectory,"experimental_quality.pdf");
    [ok,msg]=copyfile(src,dst,"f");
    assert(ok,"Could not copy the final PDF: %s",msg);
    F.final_pdf=dst;
    fprintf("Final figure: %s\n",dst);
end
disp(A);fprintf("Experimental quality figures: %s\n",out);
end

function compactQuality(sample,s,A,T,zones,zc,colors,metric,lim,freq,t,o,out)
% One row with independent spatial and retention axes, and three zone
% panels sharing frequency positions and a single repeatability scale.
[b,x,z]=basic_estimation_load_bmode(sample);
db=20*log10(max(b/max(b(:)),realmin("double")));
w=t.figure.double_column_width_in;
left=.43;right=.075;zoneW=1.02;retW=1.14;gx=.105;
retX=left+zoneW+.49;boxX=retX+retW+.48;
pw=(w-boxX-2*gx-right)/3;
ph=1.24;bottom=.44;top=.56;h=bottom+ph+top;
f=newFig(w,h);
guard=onCleanup(@()close(f)); %#ok<NASGU>
xx=[left retX boxX+(0:2)*(pw+gx)];
ww=[zoneW retW pw pw pw];
ax=gobjects(1,5);pos=cell(1,5);
for j=1:5
    pos{j}=[xx(j) bottom ww(j) ph];
    ax(j)=axes(f,"Units","inches","Position",pos{j},"PositionConstraint","innerposition");
end
drawZoneAnatomy(ax(1),db,x,z,s,zc,true);
xlabel(ax(1),"x (mm)");ylabel(ax(1),"z (mm)");
hold(ax(2),"on");
lh=gobjects(1,5);
for j=1:3
    R=sortrows(A(A.zone==zones(j),:),"frequency_hz");
    lh(j)=plot(ax(2),R.frequency_hz,R.retention_pct,"-o","Color",zc(j,:), ...
        "MarkerFaceColor",zc(j,:),"MarkerSize",3.4,"LineWidth",1.1);
end
xticks(ax(2),freq);xlim(ax(2),[280 620]);ylim(ax(2),[0 105]);yticks(ax(2),0:25:100);
ylabel(ax(2),"Retention (%)");
for k=1:2
    lh(3+k)=plot(ax(2),NaN,NaN,"s","Color",colors(k,:), ...
        "MarkerFaceColor",.25*colors(k,:)+.75*[1 1 1],"MarkerSize",5,"LineStyle","none");
end
for j=1:3
    a=ax(j+2);
    drawBoxes(a,T(T.zone==zones(j),:),metric,freq,colors,lim,false);
    xlabel(a,"");
    if j==1,ylabel(a,"Repeatability (dB)");else,yticks(a,[]);end
end
% The shared label belongs to the retention and repeatability panels only.
paper=reqml.viz.paperMapTheme();
annotation(f,"textbox",[retX/w .015 (w-right-retX)/w .17/h], ...
    "String","Frequency (Hz)","EdgeColor","none","HorizontalAlignment","center", ...
    "VerticalAlignment","middle","FontSize",paper.style.label_size_pt,"Margin",0);
lg=legend(ax(2),lh,["Inclusion","Interface","Background","Retained","Rejected"], ...
    "Orientation","horizontal","NumColumns",numel(lh),"Box","off","FontSize",paper.style.legend_size_pt);
lg.Units="inches";
if isprop(lg,"ItemTokenSize"),lg.ItemTokenSize=[12 8];end
headers=["(a) Spatial zones","(b) Retention","(c) Inclusion","(d) Interface","(e) Background"];
for j=1:5
    a=ax(j);a.LineWidth=.55;grid(a,"off");box(a,"on");
    title(a,headers(j),"FontWeight","normal");
    if j<=3,ytickformat(a,"%.0f");end
    if j<=2,xtickformat(a,"%.0f");end
    xtickangle(a,0);
end
reqml.viz.applyFigureStyle(f,t,Typography=paper.style);
drawnow;
lp=lg.Position;lg.Position=[(w-lp(3))/2,h-.06-lp(4),lp(3),lp(4)];
for j=1:5,ax(j).Position=pos{j};end
drawnow;
% The anatomical panel is already opaque RGB. Preserve the contours,
% retention curves, box charts and text as PDF graphics.
reqml.viz.exportFigure(f,fullfile(out,"experimental_quality_compact"), ...
    Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="vector");
if ~o.GenerateDiagnosticFigures,return;end
% A separate diagnostic, not a manuscript panel. Same full native axes
% side by side, with and without the frozen geometry.
fd=newFig(t.figure.double_column_width_in,3.6);
gd=onCleanup(@()close(fd)); %#ok<NASGU>
tl=tiledlayout(fd,1,2,"TileSpacing","compact","Padding","compact");
for k=1:2
    a=nexttile(tl);
    drawZoneAnatomy(a,db,x,z,s,zc,k==2);
    xlabel(a,"x (mm)");ylabel(a,"z (mm)");
    if k==1,title(a,"Native B-mode","FontWeight","normal");
    else,title(a,"Saved shaded zones","FontWeight","normal");end
end
reqml.viz.applyFigureStyle(fd,t);
reqml.viz.exportFigure(fd,fullfile(out,"zone_alignment_check"), ...
    Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="image");
end

function drawZoneAnatomy(ax,db,x,z,s,zc,showContours)
% Preblend the native B-mode and mutually exclusive zones in RGB.
% This avoids stacking translucent regions or painting outside the bounds.
g=min(max((db-s.bmode_db_range(1))/diff(s.bmode_db_range),0),1);
rgb=repmat(g,1,1,3);
if showContours
    [X,Z]=meshgrid(x,z);
    zone=basic_signal_quality_radial_zones(X,Z,s.center_mm,s.radii_mm,s.bounds_mm);
    names=["inclusion","interface","background"];
    for k=1:numel(names)
        mask=zone==names(k);
        for channel=1:3
            plane=rgb(:,:,channel);
            plane(mask)=(1-s.zone_alpha)*plane(mask)+s.zone_alpha*zc(k,channel);
            rgb(:,:,channel)=plane;
        end
    end
end
image(ax,"XData",[x(1) x(end)],"YData",[z(1) z(end)],"CData",rgb);
hold(ax,"on");
if showContours
    th=linspace(0,2*pi,361);
    for j=1:2
        plot(ax,s.center_mm(1)+s.radii_mm(j)*cos(th),s.center_mm(2)+s.radii_mm(j)*sin(th), ...
            "Color",zc(j,:),"LineWidth",1.0);
    end
    b=s.bounds_mm;
    rectangle(ax,"Position",[b(1),b(3),diff(b(1:2)),diff(b(3:4))], ...
        "EdgeColor",zc(3,:),"LineStyle","--","LineWidth",.9);
    plot(ax,s.center_mm(1),s.center_mm(2),"+","Color",zc(1,:),"MarkerSize",5,"LineWidth",.9);
end
axis(ax,"image");ax.YDir="reverse";xlim(ax,[x(1) x(end)]);ylim(ax,[z(1) z(end)]);
xticks(ax,ceil(x(1)/10)*10:10:floor(x(end)/10)*10);
yticks(ax,ceil(z(1)/10)*10:10:floor(z(end)/10)*10);
box(ax,"on");grid(ax,"off");
end

function drawBoxes(ax,T,metric,freq,colors,lim,showLegend)
hold(ax,"on");
% Fixed proxy handles guarantee a two-entry legend even if a group is absent.
h=gobjects(1,2);
for k=1:2
    h(k)=plot(ax,NaN,NaN,"s","Color",colors(k,:),"MarkerFaceColor",.25*colors(k,:)+.75*[1 1 1],"MarkerSize",5,"LineStyle","none");
end
for j=1:4
    for k=1:2
        v=T.(metric);v=v(T.frequency_hz==freq(j)&T.retained==(k==1));v=v(isfinite(v));
        if isempty(v),continue;end
        p=j+(2*k-3)*.19;
        boxchart(ax,repmat(p,numel(v),1),v,"BoxWidth",.30,"BoxFaceColor",colors(k,:), ...
            "MarkerColor",colors(k,:),"MarkerStyle",".","HandleVisibility","off");
    end
end
xticks(ax,1:4);xticklabels(ax,string(freq));xlim(ax,[.5 4.5]);ylim(ax,lim);
xlabel(ax,"Frequency (Hz)");grid(ax,"off");
if showLegend,legend(ax,h,["Retained","Rejected"],"Location","best","Box","off","FontSize",6.5);end
end
function s=upperFirst(s)
s=upper(extractBefore(s,2))+extractAfter(s,1);
end
function f=newFig(w,h)
f=figure("Visible","off","Color","w","Units","inches","Position",[1 1 w h]);
end
function finish(f,t,o,stem)
guard=onCleanup(@()close(f)); %#ok<NASGU>
reqml.viz.applyFigureStyle(f,t);
fprintf("Exporting diagnostic: %s\n",stem);
reqml.viz.exportFigure(f,stem,Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="vector");
end
