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
% Fixed physical figure size; no separate legends or repeated axes labels.
width=theme.figure.double_column_width_in;figureHeight=3.35;
left=.15;right=.018;smallGap=.018;groupGap=.035;
w=(1-left-right-2*smallGap-groupGap)/4;
xs=left+[0,w+smallGap,2*w+smallGap+groupGap,3*w+2*smallGap+groupGap];
ys=[.58 .235];h=.285;
paths=table();
for withSD=[true false]
    vis="off";if o.Visible,vis="on";end
    f=figure("Units","inches","Position",[1 1 width figureHeight],"Color","w","Visible",vis);
    firstAx=gobjects(1);legendHandles=gobjects(1,numel(methods));
    axList=gobjects(2,4);
    for row=1:2
        for g=1:2
            caseRow=cases(cases.geometry==geometries(g)&cases.configuration==configurations(row),:);
            assert(height(caseRow)==1,"Unexpected paper case configuration.");
            rois=caseRow.roi_names{1};
            assert(numel(rois)==2,"Expected two material ROIs.");
            for j=1:2
                col=2*(g-1)+j;
                ax=axes(f,"Units","normalized","Position",[xs(col),ys(row),w,h]);
                axList(row,col)=ax;hold(ax,"on");
                R=T(T.case_id==caseRow.case_id&T.roi==rois(j),:);
                K=sortrows(B(B.case_id==caseRow.case_id&B.roi==rois(j),:),"frequency_hz");
                assert(isequal(K.frequency_hz(:),freq(:)),"Missing reference frequencies.");
                bc=theme.paper.material_background;if j==2,bc=theme.paper.material_inclusion;end
                patch(ax,[K.frequency_hz;flipud(K.frequency_hz)], ...
                    [K.band_min_m_s;flipud(K.band_max_m_s)], ...
                    .16*bc+.84*[1 1 1],"EdgeColor","none","HandleVisibility","off");
                hh=gobjects(1,numel(methods));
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
                    hh(m)=plot(ax,W.frequency_hz,W.mean_sws_m_s, ...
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
                if row==1&&col==1,firstAx=ax;legendHandles=hh;end
            end
        end
    end
    for g=1:2
        groupLeft=xs(2*g-1);groupWidth=2*w+smallGap;
        heading=upper(extractBefore(geometries(g),2))+extractAfter(geometries(g),1);
        annotation(f,"textbox",[groupLeft .94 groupWidth .045],"String",heading, ...
            "EdgeColor","none","HorizontalAlignment","center","VerticalAlignment","middle", ...
            "FontSize",9,"FontWeight","bold","Margin",0);
    end
    annotation(f,"textbox",[left .155 1-left-right .035],"String","Frequency (Hz)", ...
        "EdgeColor","none","HorizontalAlignment","center","VerticalAlignment","middle", ...
        "FontSize",8,"Margin",0);
    lg=legend(firstAx,legendHandles,labels,"NumColumns",3,"Orientation","horizontal", ...
        "Location","none","Box","off","FontSize",7.5,"Interpreter","none");
    lg.ItemTokenSize=[12 8];
    reqml.viz.applyFigureStyle(f,theme);
    drawnow;
    lg.Units="normalized";pos=lg.Position;
    pos(1)=(1-pos(3))/2;pos(2)=.018;lg.Position=pos;
    % The manually positioned legend must not resize any panels.
    for row=1:2
        for col=1:4
            axList(row,col).Position=[xs(col),ys(row),w,h];
        end
    end
    stem="sws_frequency_comparison_2x4_means";if withSD,stem="sws_frequency_comparison_2x4_sd";end
    files=reqml.viz.exportFigure(f,fullfile(out,stem),Formats=o.Formats, ...
        ResolutionDPI=theme.figure.resolution_dpi,PdfContentType="vector");
    paths=[paths;table(repmat(withSD,numel(files),1),files(:), ...
        'VariableNames',["includes_spatial_sd","file"])]; %#ok<AGROW>
    if ~o.Visible,close(f);end
end
end
