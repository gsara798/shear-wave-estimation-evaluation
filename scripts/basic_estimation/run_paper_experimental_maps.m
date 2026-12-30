function F=run_paper_experimental_maps(o)
%RUN_PAPER_EXPERIMENTAL_MAPS Four unfiltered phantom acquisitions, saved maps only.
% B-mode and harmonic displacement use their native physical axes. No inference,
% interpolation, filtering or change to the frozen mask. ROI outlines on B-mode only.
% Default exports full, directional-like-only and diffuse-like-only layouts.
% The directional PDF keeps axes, text and ROI outlines as vectors. Set
% HybridPDF=false to reproduce the previous raster PDF for comparison.
% All layouts use the same physical lateral limits, independent geometry depths
% and identical color scales. The shared x axis is labeled only on the last row.
arguments
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions")
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.Frequency (1,1) double {mustBeMember(o.Frequency,[300 400 500 600])} = 400
    o.SwsColorLimits (1,2) double = [1 4]
    o.Formats (1,:) string = ["png","pdf"]
    o.ResolutionDPI double = [] % shared print default
    o.HybridPDF (1,1) logical = true
    o.IncludeIndividual (1,1) logical = true
    o.IncludeIntermediate (1,1) logical = true
    o.PanelMode (1,1) string {mustBeMember(o.PanelMode,["all","full","directional","diffuse"])} = "all"
    % Physical gaps in inches; no changes to native image coordinates.
    o.HorizontalGapIn (1,1) double {mustBeNonnegative,mustBeFinite} = .045
    o.VerticalGapIn (1,1) double {mustBeNonnegative,mustBeFinite} = .065
    o.ShowBmodeOverlay (1,1) logical = true
    o.BmodeRangeDB (1,2) double = [-60 0]
    o.SwsOverlayAlpha (1,1) double {mustBeGreaterThanOrEqual(o.SwsOverlayAlpha,0),mustBeLessThanOrEqual(o.SwsOverlayAlpha,1)} = .82
    o.WavefieldOverlayAlpha (1,1) double {mustBeGreaterThanOrEqual(o.WavefieldOverlayAlpha,0),mustBeLessThanOrEqual(o.WavefieldOverlayAlpha,1)} = .55
    % True: union of native B-mode, wavefield and map extents per geometry.
    % False: union of the two B-mode extents per geometry.
    % Neither option forces bilayer and inclusion to share a depth.
    o.UseMapExtentForOverlay (1,1) logical = true
end
assert(all(isfinite(o.SwsColorLimits))&&diff(o.SwsColorLimits)>0);
assert(all(isfinite(o.BmodeRangeDB))&&diff(o.BmodeRangeDB)>0);
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
addpath(fullfile(o.CodeRoot,"src"),"-begin");
C=paper_experimental_config(FrequenciesHz=o.Frequency,CodeRoot=o.CodeRoot, ...
    IncludeIntermediate=o.IncludeIntermediate);
methods=basic_estimation_estimators();
methods=methods(ismember(methods.name,[C.estimators "adaptive_req_masked"]),:);
% Use paper order for display, independent of the inference execution order.
C.estimators=methods.name(methods.inference)';

cases=paper_experimental_cases();
cases=cases([3 4 1 2],:); % bilayer rows first
ids=cases.case_id';dates=cases.date_folder';folders=cases.experiment_folder';
bounds=cases.roi_bounds_mm;
names=["bmode","wavefield",methods.name'];
headers=[{"B-mode","Wavefield"},cellstr(methods.map_label')];
headers{names=="adaptive_req_masked"}=["Adaptive REQ";"+ QM"];
nCols=numel(names);nRows=height(cases);nMethods=numel(C.estimators);
rowNames={["Bilayer";"Directional-like"],["Bilayer";"Diffuse-like"], ...
    ["Inclusion";"Directional-like"],["Inclusion";"Diffuse-like"]};
t=reqml.viz.paperMapTheme(ResolutionDPI=o.ResolutionDPI);
o.ResolutionDPI=t.figure.resolution_dpi;
D=cell(nRows,nCols);A=table();xl=[Inf -Inf];zl=xl;
for r=1:nRows
    C.experiment_root=fullfile(o.DataRoot,dates(r),folders(r));
    J=basic_estimation_jobs(C);J=J(ismember(J.estimator,C.estimators),:);
    assert(height(J)==nMethods&&all(isfile(J.estimate_file)), ...
        "Missing saved map(s) for %s at %g Hz. Run the paper estimation first.",ids(r),o.Frequency);
    sample=J.sample_file(1);S=reqml.io.load_wavefield_sample(sample);
    assert(S.frequency_hz==o.Frequency);
    u=real(double(S.wavefield_zx));scale=max(abs(u),[],"all");
    assert(isfinite(scale)&&scale>0,"Cannot normalize zero wavefield.");
    wx=S.axes.x_m(:)'*1000;wz=S.axes.z_m(:)*1000;
    D{r,2}=struct("x",wx,"z",wz,"v",u/scale);
    [b,x,z]=basic_estimation_load_bmode(sample);
    D{r,1}=struct("x",x,"z",z,"v",20*log10(max(b/max(b(:)),realmin("double"))));
    xl=[min(xl(1),min(wx)),max(xl(2),max(wx))];
    zl=[min(zl(1),min(wz)),max(zl(2),max(wz))];
    ref=[];retention=NaN;
    for k=1:nMethods
        j=J(J.estimator==C.estimators(k),:);assert(height(j)==1);
        Q=basic_estimation_view(j,C);
        % Match the physical-coordinate contract used by the ROI analysis.
        % Row/column orientation and roundoff below 1e-9 mm are immaterial.
        % Do not interpolate, reorder centers, or accept different grid sizes.
        qx=double(Q.x_mm(:));qz=double(Q.z_mm(:));
        if isempty(ref)
            ref=Q;
        else
            rx=double(ref.x_mm(:));rz=double(ref.z_mm(:));
            assert(numel(qx)==numel(rx)&&numel(qz)==numel(rz), ...
                "Patch grid size differs: %s, %g Hz, %s vs %s (x: %d/%d; z: %d/%d).", ...
                ids(r),o.Frequency,j.estimator,ref.estimator,numel(qx),numel(rx),numel(qz),numel(rz));
            dx=max(abs(qx-rx));dz=max(abs(qz-rz));
            assert(dx<1e-9&&dz<1e-9, ...
                "Physical patch centers differ: %s, %g Hz, %s vs %s (max dx=%.12g mm, dz=%.12g mm). No interpolation.", ...
                ids(r),o.Frequency,j.estimator,ref.estimator,dx,dz);
        end
        assert(isequal(size(Q.original_sws_map),[numel(qz),numel(qx)]), ...
            "Map dimensions do not match physical axes: %s, %s.",ids(r),j.estimator);
        v=double(Q.original_sws_map);v(~Q.original_valid_mask)=NaN;
        D{r,k+2}=struct("x",Q.x_mm,"z",Q.z_mm,"v",v);
        xl=[min(xl(1),min(Q.x_mm)),max(xl(2),max(Q.x_mm))];
        zl=[min(zl(1),min(Q.z_mm)),max(zl(2),max(Q.z_mm))];
        if j.estimator=="adaptive_req"
            assert(Q.has_quality_mask);
            D{r,names=="adaptive_req_masked"}=struct("x",Q.x_mm,"z",Q.z_mm,"v",double(Q.masked_sws_map));
            retention=100*nnz(Q.retained_mask)/numel(Q.retained_mask);
        end
    end
    assert(isfinite(retention));
    A=[A;table(ids(r),sample,o.Frequency,scale,retention, ...
        'VariableNames',["case_id","sample_file","frequency_hz","real_wavefield_normalizer","coverage_pct"])]; %#ok<AGROW>
end
out=fullfile(o.OutputRoot,"maps_"+string(o.Frequency)+"Hz_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(A,fullfile(out,"map_sources.csv"));
% Common physical display limits within each geometry, including both
% excitation configurations. The underlying images retain their native grids.
% Preserve separate bilayer and inclusion depths and physical aspect ratios.
px=cell(nRows,nCols);pz=cell(nRows,nCols);E=table();
% Match the k-Wave map margins. Keep room for the x label above the scales.
left=.58;right=.10;bottom=.90;top=.38;gy=o.VerticalGapIn;w=t.figure.double_column_width_in;
gx=o.HorizontalGapIn*ones(1,nCols-1);aw=(w-left-right-sum(gx))/nCols;
assert(aw>0,"Horizontal gap leaves no space for panels.");
xpos=left+[0 cumsum(aw+gx)];
ah=zeros(nRows,nCols);geometryLimits=zeros(2,4);
for g=1:2
    rows=2*g-1:2*g;
    columns=1:nCols;if ~o.UseMapExtentForOverlay,columns=1;end
    limits=[Inf -Inf Inf -Inf];
    for r=rows
        for k=columns
            V=D{r,k};
            limits=[min(limits(1),min(V.x)),max(limits(2),max(V.x)), ...
                min(limits(3),min(V.z)),max(limits(4),max(V.z))];
        end
    end
    geometryLimits(g,:)=limits;
end
% Common lateral limits and physical scale across both geometries;
% retain independent depth limits. No resampling or stretching.
commonX=[min(geometryLimits(:,1)) max(geometryLimits(:,2))];
geometryLimits(:,1:2)=repmat(commonX,2,1);
for r=1:nRows
    g=ceil(r/2);
    for k=1:nCols
        px{r,k}=geometryLimits(g,1:2);pz{r,k}=geometryLimits(g,3:4);
        assert(diff(px{r,k})>0&&diff(pz{r,k})>0);
        ah(r,k)=aw*diff(pz{r,k})/diff(px{r,k});
        E=[E;table(ids(r),names(k),px{r,k}(1),px{r,k}(2),pz{r,k}(1),pz{r,k}(2), ...
            'VariableNames',["case_id","panel","xmin_mm","xmax_mm","zmin_mm","zmax_mm"])]; %#ok<AGROW>
    end
end
writetable(E,fullfile(out,"panel_extents_mm.csv"));
% Reuse the same physical extents for every export, including the compact
% variants. Only row selection and resulting canvas height change.
modes=["full","directional","diffuse"];
if o.PanelMode~="all",modes=o.PanelMode;end
base="experimental_maps_"+string(o.Frequency)+"Hz";
figures=table();
for mode=modes
    switch mode
        case "full",rows=1:nRows;stem=base;
        case "directional",rows=[1 3];stem=base+"_directional";
        case "diffuse",rows=[2 4];stem=base+"_diffuse_like";
    end
    fprintf("Exporting %s (%d columns)...\n",stem,nCols);drawnow;
    exportLayout(D,bounds,px,pz,ah,rows,rowNames,headers,t,o, ...
        xpos,aw,bottom,top,gy,w,fullfile(out,stem),o.HybridPDF && mode=="directional");
    figures=[figures;table(mode,stem,strjoin(ids(rows),","), ...
        'VariableNames',["panel_mode","file_stem","case_ids"])]; %#ok<AGROW>
end
writetable(figures,fullfile(out,"figure_variants.csv"));
if o.IncludeIndividual
    individualRows=1:nRows;
    if o.PanelMode=="directional",individualRows=[1 3];end
    if o.PanelMode=="diffuse",individualRows=[2 4];end
    for r=individualRows
        for k=1:nCols
            fig=figure("Visible","off","Color","w","Units","inches","Position",[1 1 2.1 2.1*diff(pz{r,k})/diff(px{r,k})+.4]);
            cl=onCleanup(@()close(fig));
            a=axes(fig,"Position",[.19 .17 .77 .79]);
            drawPanel(a,D{r,k},D{r,1},k,bounds{r},px{r,k},pz{r,k},t,o);
            xlabel(a,"x (mm)");ylabel(a,"z (mm)");
            reqml.viz.applyPaperMapStyle(fig,a,t);
            reqml.viz.exportFigure(fig,fullfile(out,ids(r)+"_"+names(k)), ...
                Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="image");
            clear cl
        end
    end
end
F=struct("output_directory",out,"Sources",A,"x_limits_mm",xl,"z_limits_mm",zl,"PanelExtents",E,"GeometryLimitsMm",geometryLimits,"Figures",figures,"options",o);
disp(A);disp(figures);fprintf("Experimental maps: %s\n",out);
end
function exportLayout(D,bounds,px,pz,ah,rows,rowNames,headers,t,o,xpos,aw,bottom,top,gy,w,stem,hybridPDF)
% Each selected row retains exactly the physical scale used in the full figure.
% Left/right margins are encoded in xpos and aw.
n=numel(rows);nCols=size(D,2);rowH=max(ah(rows,:),[],2);
h=bottom+sum(rowH)+(n-1)*gy+top;
f=figure("Visible","off","Color","w","Units","inches","Position",[1 1 w h]);
clean=onCleanup(@()close(f)); %#ok<NASGU>
ax=gobjects(n,nCols);
for i=1:n
    r=rows(i);
    for k=1:nCols
        rowBottom=bottom+sum(rowH(i+1:end))+(n-i)*gy;
        panelPos=[xpos(k),rowBottom+(rowH(i)-ah(r,k))/2,aw,ah(r,k)];
        ax(i,k)=axes(f,"Units","inches","Position",panelPos,"PositionConstraint","innerposition");
        drawPanel(ax(i,k),D{r,k},D{r,1},k,bounds{r},px{r,k},pz{r,k},t,o);
        if i==1
            % Align column headings independently of the individual map heights.
            annotation(f,"textbox",[(xpos(k)-.025)/w,(h-top+.015)/h,(aw+.05)/w,(top-.02)/h], ...
                "String",headers{k},"EdgeColor","none","HorizontalAlignment","center", ...
                "VerticalAlignment","bottom","FontSize",t.style.label_size_pt,"FontWeight","normal","Margin",0,"Interpreter","none");
        end
        if k>1,yticks(ax(i,k),[]);end
        if i<n,xticklabels(ax(i,k),[]);end
        if k==1
            % Single-configuration figures identify the regime in the caption.
            label=rowNames{r};
            if n==2,label=label(1);end
            ylabel(ax(i,k),[label;"z (mm)"]);
        end
        if i==n&&k==1,xlabel(ax(i,k),"x (mm)");end
    end
end
% Short scales need clearance between the B-mode and wavefield endpoints.
% Use the same vertical placement as the k-Wave maps (dimensions in inches).
barY=.48;barH=.065;inset=t.style.font_size_pt/72/2;
barWidth=aw-2*inset;
assert(barWidth>0,"Horizontal gap leaves no space for the color scales.");
bars=gobjects(3,1);
bars(1)=mapScale(f,ax(n,1),[xpos(1)+inset barY barWidth barH], ...
    o.BmodeRangeDB,"%.0f","B-mode (dB)");
bars(2)=mapScale(f,ax(n,2),[xpos(2)+inset barY barWidth barH], ...
    [-1 0 1],"%.1f","Norm. Re(U)");
% Use exact decimal tick locations rather than rounded labels for 1.75, 3.25, etc.
ticks=ceil(2*o.SwsColorLimits(1))/2:.5:floor(2*o.SwsColorLimits(2))/2;
if numel(ticks)<2
    ticks=ceil(10*o.SwsColorLimits(1))/10:.1:floor(10*o.SwsColorLimits(2))/10;
end
if numel(ticks)>9,ticks=ticks(1:2:end);end
span=xpos(nCols-1)+aw-xpos(4);
bars(3)=mapScale(f,ax(n,nCols),[xpos(4) barY span barH], ...
    ticks,"%.1f","SWS (m/s)");
reqml.viz.applyPaperMapStyle(f,[ax(:);bars],t);
drawnow;
if ~hybridPDF || ~any(o.Formats=="pdf")
    reqml.viz.exportFigure(f,stem, ...
        Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="image");
    return
end

% Keep the native PNG as a visual reference before preparing the PDF.
if any(o.Formats=="png")
    reqml.viz.exportFigure(f,stem,Formats="png",ResolutionDPI=o.ResolutionDPI);
end
% B-mode in column 1 is already opaque. Its ROI rectangles stay vector.
% Composite only image layers with AlphaData, never the axes or labels.
for i=1:n
    for k=2:nCols
        flattenMapLayers(ax(i,k),o.ResolutionDPI);
    end
end
drawnow;
reqml.viz.exportFigure(f,stem,Formats="pdf",PdfContentType="vector");
end

function flattenMapLayers(ax,dpi)
% Render at the panel's physical size. MATLAB handles each layer's native
% XData, YData and alpha mask, including gaps where only B-mode is visible.
layers=ax.Children;
layers=layers(isgraphics(layers,"image"));
assert(~isempty(layers),"Missing experimental map layer.");
sz=ax.Position(3:4); % exportLayout uses inches
canvas=figure("Visible","off","Color",ax.Color,"PaperUnits","inches", ...
    "PaperPosition",[0 0 sz],"PaperPositionMode","manual");
cleanup=onCleanup(@()close(canvas)); %#ok<NASGU>
viewAx=axes(canvas,"Units","normalized","Position",[0 0 1 1], ...
    "PositionConstraint","innerposition","Visible","off","Color",ax.Color, ...
    "XLim",ax.XLim,"YLim",ax.YLim,"YDir",ax.YDir,"CLim",ax.CLim);
colormap(viewAx,colormap(ax));
% Children are listed front to back. Draw the background first.
for j=numel(layers):-1:1
    copyobj(layers(j),viewAx);
end
drawnow;
rgb=print(canvas,"-RGBImage",sprintf("-r%d",dpi));
assert(size(rgb,3)==3 && size(rgb,1)>1 && size(rgb,2)>1, ...
    "Could not render the experimental map as RGB.");

% Image coordinates refer to pixel centers. Align the outer pixel edges
% with the original physical limits and leave the axis decorations intact.
x=ax.XLim;z=ax.YLim;
xc=x+[1 -1]*diff(x)/(2*size(rgb,2));
zc=z+[1 -1]*diff(z)/(2*size(rgb,1));
if ax.YDir=="normal",zc=fliplr(zc);end
delete(layers);
image("Parent",ax,"XData",xc,"YData",zc,"CData",rgb);
end

function a=mapScale(f,source,pos,values,fmt,caption)
% An axes-based color scale keeps ticks horizontal during raster export.
% Sample the source colormap at bin centers so both ends match its CLim.
limits=clim(source);
cm=colormap(source);
count=size(cm,1);
halfBin=diff(limits)/(2*count);
centers=limits+[halfBin -halfBin];
a=axes(f,"Units","inches","Position",pos,"PositionConstraint","innerposition");
image(a,centers,[0 1],repmat(1:count,2,1),"CDataMapping","direct");
colormap(a,cm);
set(a,"XLim",limits,"YLim",[0 1],"YTick",[],"Box","on", ...
    "XTick",values,"XTickLabel",compose(fmt,values),"XTickLabelRotation",0, ...
    "TickLength",[0 0],"Layer","top");
xlabel(a,caption,"Interpreter","none");
end

function drawPanel(ax,D,B,k,bounds,xl,zl,t,o)
% Native B-mode is a truecolor background; foreground remains scalar so
% its colorbar reports the original values. Alpha only affects rendering.
% Both images retain their own regular physical coordinates, no resampling.
assertRegular(D.x);assertRegular(D.z);
ax.Color=[.82 .82 .82];
if k==1
    imagesc(ax,D.x,D.z,D.v);colormap(ax,gray(256));clim(ax,o.BmodeRangeDB);hold(ax,"on");
    c=[t.paper.material_background;t.paper.material_inclusion];
    for j=1:2
        b=bounds(j,:);rectangle(ax,"Position",[b(1) b(3) b(2)-b(1) b(4)-b(3)],"EdgeColor",c(j,:),"LineWidth",.9);
    end
else
    alpha=1;
    if o.ShowBmodeOverlay
        assertRegular(B.x);assertRegular(B.z);
        g=min(max((B.v-o.BmodeRangeDB(1))/diff(o.BmodeRangeDB),0),1);
        image(ax,B.x,B.z,repmat(g,1,1,3));hold(ax,"on");
        alpha=o.SwsOverlayAlpha;if k==2,alpha=o.WavefieldOverlayAlpha;end
    end
    v=D.v;valid=isfinite(v);v(~valid)=0;
    im=imagesc(ax,D.x,D.z,v);im.AlphaData=alpha*double(valid);im.AlphaDataMapping="none";
    if k==2
        colormap(ax,reqml.viz.mapColormap("wavefield",256));clim(ax,[-1 1]);
    else
        colormap(ax,reqml.viz.mapColormap("sws",256));clim(ax,o.SwsColorLimits);
    end
end
axis(ax,"image");ax.YDir="reverse";xlim(ax,xl);ylim(ax,zl);
pbaspect(ax,[diff(xl) diff(zl) 1]);box(ax,"on");grid(ax,"off");
xticks(ax,ceil(xl(1)/10)*10:10:floor(xl(2)/10)*10);
yticks(ax,ceil(zl(1)/10)*10:10:floor(zl(2)/10)*10);
xtickformat(ax,"%.0f");ytickformat(ax,"%.0f");
ax.XTickLabelRotation=0;ax.YTickLabelRotation=0;
hold(ax,"off");
end

function assertRegular(x)
d=diff(double(x(:)));assert(~isempty(d)&&all(d>0)&& ...
    max(abs(d-median(d)))<=1e-6*max(abs(median(d)),eps), ...
    "Nonuniform physical image axes; cannot render without resampling.");
end
