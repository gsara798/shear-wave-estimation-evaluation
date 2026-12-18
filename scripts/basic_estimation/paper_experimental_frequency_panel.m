function paths=paper_experimental_frequency_panel(T,B,cases,registry,lim,theme,o,out)
%PAPER_EXPERIMENTAL_FREQUENCY_PANEL Compact manuscript comparison (2 x 4).
% Rows: propagation configurations. Columns: two material ROIs per phantom.
% Both variants display the identical native-ROI means and share limits.
methods=registry.name';labels=registry.label';colors=basic_estimation_palette(methods,theme);
geometries=["bilayer","inclusion"];
configurations=["Directional-like","Diffuse-like"];
freq=sort(unique(T.frequency_hz));
assert(numel(freq)>=2&&all(diff(freq)>0));
xRange=[freq(1)-.15*min(diff(freq)),freq(end)+.15*min(diff(freq))];
tickStep=.5;if diff(lim)>3,tickStep=1;end
yt=ceil(lim(1)/tickStep)*tickStep:tickStep:lim(2);
if numel(yt)<2,yt=linspace(lim(1),lim(2),3);end
% Fixed physical figure size; one shared legend, individual frequency labels.
width=theme.figure.double_column_width_in;figureHeight=3.35;
left=.15;right=.018;smallGap=.018;groupGap=.035;
w=(1-left-right-2*smallGap-groupGap)/4;
xs=left+[0,w+smallGap,2*w+smallGap+groupGap,3*w+2*smallGap+groupGap];
ys=[.58 .235];h=.285;
paths=table();
for withSD=[true false]
    vis="off";if o.Visible,vis="on";end
    f=figure("Units","inches","Position",[1 1 width figureHeight],"Color","w","Visible",vis);
    for row=1:2
        for g=1:2
            caseRow=cases(cases.geometry==geometries(g)&cases.configuration==configurations(row),:);
            assert(height(caseRow)==1,"Unexpected paper case configuration.");
            rois=caseRow.roi_names{1};
            assert(numel(rois)==2,"Expected two material ROIs.");
            for j=1:2
                col=2*(g-1)+j;
                ax=axes(f,"Units","normalized","Position",[xs(col),ys(row),w,h]);
                hold(ax,"on");
                R=T(T.case_id==caseRow.case_id&T.roi==rois(j),:);
                K=sortrows(B(B.case_id==caseRow.case_id&B.roi==rois(j),:),"frequency_hz");
                assert(isequal(K.frequency_hz(:),freq(:)),"Missing reference frequencies.");
                bc=theme.paper.material_background;if j==2,bc=theme.paper.material_inclusion;end
                patch(ax,[K.frequency_hz;flipud(K.frequency_hz)], ...
                    [K.band_min_m_s;flipud(K.band_max_m_s)], ...
                    .16*bc+.84*[1 1 1],"EdgeColor","none","HandleVisibility","off");
                % Error bars are spatial SD, not a confidence interval.
                % Draw them first so the actual mean curves remain legible.
                if withSD
                    for m=1:numel(methods)
                        W=sortrows(R(R.estimator==methods(m),:),"frequency_hz");
                        assert(isequal(W.frequency_hz(:),freq(:)));
                        ok=isfinite(W.mean_sws_m_s)&isfinite(W.sd_sws_m_s);
                        errorbar(ax,W.frequency_hz(ok),W.mean_sws_m_s(ok),W.sd_sws_m_s(ok), ...
                            "LineStyle","none","Color",colors(m,:),"LineWidth",.55, ...
                            "CapSize",2.5,"HandleVisibility","off");
                    end
                end
                for m=1:numel(methods)
                    W=sortrows(R(R.estimator==methods(m),:),"frequency_hz");
                    assert(isequal(W.frequency_hz(:),freq(:)));
                    style="-";mark="o";
                    if methods(m)=="adaptive_req_masked",style="--";mark="s";end
                    % Keep missing or completely rejected ROIs as gaps.
                    plot(ax,W.frequency_hz,W.mean_sws_m_s, ...
                        "LineStyle",style,"Marker",mark,"Color",colors(m,:), ...
                        "MarkerFaceColor",colors(m,:),"LineWidth",1.1,"MarkerSize",3, ...
                        "DisplayName",labels(m));
                end
                xlim(ax,xRange);xticks(ax,freq);xtickformat(ax,"%.0f");
                ylim(ax,lim);yticks(ax,yt);ytickformat(ax,"%.1f");
                box(ax,"on");grid(ax,"off");
                if row==1,xticklabels(ax,[]);end
                if col==1
                    ylabel(ax,{char(configurations(row));'SWS (m/s)'}, ...
                        "FontWeight","normal","FontSize",8);
                else
                    yticklabels(ax,[]);
                end
                if row==1
                    titleLabel=upper(extractBefore(rois(j),2))+extractAfter(rois(j),1);
                    if rois(j)=="hard",titleLabel="Stiff";end
                    title(ax,titleLabel,"FontWeight","normal","FontSize",8.5);
                end
            end
        end
    end
    % Individual frequency labels on the lower row, with a clear gap below
    % the numeric tick labels. The material headings stay above the data.
    for col=1:4
        annotation(f,"textbox",[xs(col) .132 w .045],"String","Frequency (Hz)", ...
            "EdgeColor","none","HorizontalAlignment","center","VerticalAlignment","middle", ...
            "FontSize",8,"FontWeight","normal","Margin",0);
    end
    % Geometry labels identify the two manuscript panels below their axes.
    groupLabels=["(a) Bilayer","(b) Inclusion"];
    for g=1:2
        groupLeft=xs(2*g-1);groupWidth=2*w+smallGap;
        annotation(f,"textbox",[groupLeft .042 groupWidth .045],"String",groupLabels(g), ...
            "EdgeColor","none","HorizontalAlignment","center","VerticalAlignment","middle", ...
            "FontSize",9,"FontWeight","normal","Margin",0);
    end
    % Separate the geometry groups without intersecting the axes or legend.
    sepX=xs(2)+w+groupGap/2;
    annotation(f,"line",[sepX sepX],[.04 .925],"Color",[.65 .65 .65], ...
        "LineStyle","--","LineWidth",.7);
    reqml.viz.applyFigureStyle(f,theme);
    % Render a single vector-safe legend independently of the data axes.
    drawHeaderLegend(f,methods,labels,colors,theme,width);
    drawnow;
    stem="sws_frequency_comparison_2x4_means";if withSD,stem="sws_frequency_comparison_2x4_sd";end
    files=reqml.viz.exportFigure(f,fullfile(out,stem),Formats=o.Formats, ...
        ResolutionDPI=theme.figure.resolution_dpi,PdfContentType="vector");
    paths=[paths;table(repmat(withSD,numel(files),1),files(:), ...
        'VariableNames',["includes_spatial_sd","file"])]; %#ok<AGROW>
    if ~o.Visible,close(f);end
end
end

function drawHeaderLegend(f,methods,labels,colors,theme,figureWidth)
%DRAWHEADERLEGEND One centered row, with separate vector line/marker objects.
% A native legend may truncate a line sample when exported as a vector PDF.
% The dedicated invisible axes preserve both sides of each solid line.
legendPos=[.02 .935 .96 .06];
available=legendPos(3)*figureWidth*72; % horizontal coordinates in points
ax=axes(f,"Units","normalized","Position",legendPos,"XLim",[0 available], ...
    "YLim",[0 1],"Visible","off","Color","none");
hold(ax,"on");
n=numel(methods);txt=gobjects(1,n);labelWidths=zeros(1,n);
fontSize=7.25;keyWidth=18;keyGap=4;entryGap=9;
for m=1:n
    txt(m)=text(ax,0,.5,labels(m),"FontName",theme.style.font_name, ...
        "FontSize",fontSize,"FontWeight","normal","Interpreter","none", ...
        "HorizontalAlignment","left","VerticalAlignment","middle", ...
        "Clipping","off");
end
drawnow;
for m=1:n
    ext=txt(m).Extent;labelWidths(m)=ext(3);
end
% Measure real text widths to center the legend and avoid inter-entry overlap.
total=sum(labelWidths)+n*(keyWidth+keyGap)+(n-1)*entryGap;
if total>available
    entryGap=max(2,(available-sum(labelWidths)-n*(keyWidth+keyGap))/max(1,n-1));
    total=sum(labelWidths)+n*(keyWidth+keyGap)+(n-1)*entryGap;
end
% Only unusual font metrics need a fallback; preserve a single row.
if total>available
    fontSize=fontSize*(available-n*(keyWidth+keyGap)-(n-1)*entryGap)/sum(labelWidths);
    for m=1:n,txt(m).FontSize=fontSize;end
    drawnow;
    for m=1:n,ext=txt(m).Extent;labelWidths(m)=ext(3);end
    total=sum(labelWidths)+n*(keyWidth+keyGap)+(n-1)*entryGap;
end
x=(available-total)/2;
for m=1:n
    style="-";mark="o";
    if methods(m)=="adaptive_req_masked",style="--";mark="s";end
    % Draw the full key line and then overlay the marker at its midpoint.
    plot(ax,[x x+keyWidth],[.5 .5],"Color",colors(m,:), ...
        "LineStyle",style,"LineWidth",1.1,"Clipping","off");
    plot(ax,x+keyWidth/2,.5,"LineStyle","none","Marker",mark, ...
        "Color",colors(m,:),"MarkerFaceColor",colors(m,:),"MarkerSize",3, ...
        "Clipping","off");
    txt(m).Position=[x+keyWidth+keyGap .5 0];
    x=x+keyWidth+keyGap+labelWidths(m)+entryGap;
end
end
