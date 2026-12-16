function F=run_paper_experimental_quality(zoneDirectory,o)
%RUN_PAPER_EXPERIMENTAL_QUALITY Replot the frozen inclusion diffuse-like zones.
% Only unfiltered, M=2, step=2, 300-600 Hz, Adaptive REQ originally valid
% centers. No temporal processing, inference, mask scoring or zone tuning.
% Uses raw patch values for boxcharts and existing binned retention statistics.
arguments
    zoneDirectory (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions", ...
        "2026-02-19","2026Feb19_inc_rswe","analysis","not_filtered","signal_quality","20261207_152328_395", ...
        "zone_analysis","20261207_165837_444")
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.Formats (1,:) string = ["png","pdf"]
    % Reference B-mode uses the same saved signal-quality acquisition.
    o.ReferenceFrequency (1,1) double {mustBeMember(o.ReferenceFrequency,[300 400 500 600])} = 400
end
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
assert(contains(zoneDirectory,filesep+"2026Feb19_inc_rswe"+filesep+"analysis"+filesep+"not_filtered"+filesep), ...
    "Expected the unfiltered inclusion diffuse-like zone report.");
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
addpath(fullfile(o.CodeRoot,"src"),"-begin");
L=load(fullfile(zoneDirectory,"zone_settings.mat"),"settings");s=L.settings;
assert(isequal(s.center_mm,[19 25])&&isequal(s.radii_mm,[5 9])&&isequal(s.bounds_mm,[8 30 9 36]), ...
    "Zone geometry differs from the frozen definition.");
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
t=reqml.viz.figureTheme(FontSizePt=8,ResolutionDPI=300);
colors=[t.paper.adaptive;t.paper.diffuse];
out=fullfile(o.OutputRoot,"quality_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(A,fullfile(out,"zone_summary.csv"));
writetable(D,fullfile(out,"zone_quality_distributions.csv"));
writetable(B,fullfile(out,"zone_retention_bins.csv"));
save(fullfile(out,"zone_settings.mat"),"s","zoneDirectory");
lim=zeros(2,2);
for m=1:2
    v=T.(metrics(m));v=v(isfinite(v));assert(~isempty(v),"Missing finite quality data.");
    lim(m,:)=[5*floor(min(v)/5),5*ceil(max(v)/5)];
    if diff(lim(m,:))==0,lim(m,2)=lim(m,1)+5;end
end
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
        if j==1,ylabel(ax,labels(m));else,yticklabels(ax,[]);end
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
zc=[t.paper.material_inclusion;t.paper.diffuse;t.rgb.green.main];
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
[sample,hz,referenceMode]=basic_signal_quality_zone_reference(reportDirectory,Tzones,requested);
overlayOptions=struct("ZoneAlpha",s.zone_alpha,"BModeDBRange",s.bmode_db_range, ...
    "ShowPatchCenters",false,"Formats",o.Formats);
basic_signal_quality_zone_bmode(sample,Tzones(Tzones.frequency_hz==hz,:), ...
    s.center_mm,s.radii_mm,s.bounds_mm,zones,zc,overlayOptions,t,fullfile(out,"bmode_zone_overlay"));
% Compact combined quality figure: spatial definitions FIRST, retention
% second, then the two rows of zone-specific distributions. All use saved data.
compactQuality(sample,s,A,T,zones,zc,colors,metrics,lim,freq,t,o,out);
overlay=struct("reference_sample",sample,"frequency_hz",hz,"reference_mode",referenceMode);
save(fullfile(out,"zone_settings.mat"),"s","zoneDirectory","overlay");
F=struct("output_directory",out,"ZoneSummary",A,"Distributions",D,"RetentionBins",B,"BModeOverlay",overlay);
disp(A);fprintf("Experimental quality figures: %s\n",out);
end

function compactQuality(sample,s,A,T,zones,zc,colors,metrics,lim,freq,t,o,out)
[b,x,z]=basic_estimation_load_bmode(sample);
[X,Z]=meshgrid(x,z);
zone=basic_signal_quality_radial_zones(X,Z,s.center_mm,s.radii_mm,s.bounds_mm);
db=20*log10(max(b/max(b(:)),realmin("double")));
g=min(max((db-s.bmode_db_range(1))/diff(s.bmode_db_range),0),1);
rgb=repmat(g,1,1,3);
for j=1:3
    mask=zone==zones(j);
    for q=1:3
        V=rgb(:,:,q);V(mask)=(1-s.zone_alpha)*V(mask)+s.zone_alpha*zc(j,q);rgb(:,:,q)=V;
    end
end
% Two top panels occupy thirds of the width in a 3x6 layout.
% The B-mode and retention graph fill the entire first row.
f=newFig(t.figure.double_column_width_in,5.65);
tl=tiledlayout(f,3,6,"TileSpacing","compact","Padding","compact");
ax=nexttile(tl,1,[1 2]);image(ax,x,z,rgb);hold(ax,"on");
th=linspace(0,2*pi,361);
for j=1:2
    plot(ax,s.center_mm(1)+s.radii_mm(j)*cos(th),s.center_mm(2)+s.radii_mm(j)*sin(th), ...
        "Color",zc(j,:),"LineWidth",1);
end
bnd=s.bounds_mm;
rectangle(ax,"Position",[bnd(1),bnd(3),diff(bnd(1:2)),diff(bnd(3:4))], ...
    "EdgeColor","w","LineStyle","--");
axis(ax,"image");ax.YDir="reverse";xlim(ax,[x(1) x(end)]);ylim(ax,[z(1) z(end)]);
xticks(ax,0:10:40);yticks(ax,0:10:50);xlabel(ax,"x (mm)");ylabel(ax,"z (mm)");
title(ax,"(a) Spatial zones","FontWeight","normal");
ax=nexttile(tl,3,[1 4]);hold(ax,"on");
for j=1:3
    R=sortrows(A(A.zone==zones(j),:),"frequency_hz");
    plot(ax,R.frequency_hz,R.retention_pct,"-o","Color",zc(j,:), ...
        "MarkerFaceColor",zc(j,:),"MarkerSize",4,"LineWidth",1.3,"DisplayName",upperFirst(zones(j)));
end
xticks(ax,freq);xlim(ax,[280 620]);ylim(ax,[0 105]);yticks(ax,0:25:100);
xlabel(ax,"Frequency (Hz)");ylabel(ax,"Retention (%)");
title(ax,"(b) Zonal retention","FontWeight","normal");
legend(ax,"Location","best","Box","off","FontSize",7);
shortLabels=["Harmonic SNR (dB)","Complex repeatability (dB)"];
for m=1:2
    for j=1:3
        ax=nexttile(tl,6*m+2*j-1,[1 2]);
        drawBoxes(ax,T(T.zone==zones(j),:),metrics(m),freq,colors,lim(m,:),m==1&&j==1);
        xlabel(ax,"");
        if m==1,title(ax,upperFirst(zones(j)),"FontWeight","normal");xticklabels(ax,[]);end
        if j==1,ylabel(ax,shortLabels(m));else,yticklabels(ax,[]);end
        box(ax,"on");
    end
end
xlabel(tl,"Frequency (Hz)");
% Rasterized PDF is intentional for native B-mode and translucent boxes.
guard=onCleanup(@()close(f)); %#ok<NASGU>
reqml.viz.applyFigureStyle(f,t);
reqml.viz.exportFigure(f,fullfile(out,"experimental_quality_compact"), ...
    Formats=o.Formats,ResolutionDPI=300,PdfContentType="image");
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
if showLegend,legend(ax,h,["Retained","Rejected valid"],"Location","best","Box","off","FontSize",6.5);end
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
reqml.viz.exportFigure(f,stem,Formats=o.Formats,ResolutionDPI=300,PdfContentType="vector");
end
