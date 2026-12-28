function paper_experimental_angular_panel(T,configs,t,o,out)
%PAPER_EXPERIMENTAL_ANGULAR_PANEL Compare medians and spatial quartiles.
% Columns follow the SWS figure. Both excitations share each axis.
[names,~,labels]=paper_experimental_angular_descriptors();
names=[names,"q"];labels=[labels,"\hat{q}"];
panels=unique(T(:,["geometry","roi"]),"rows","stable");
freq=unique(T.frequency_hz);
assert(numel(configs)==2&&numel(freq)>1);
colors=[t.paper.directional;t.paper.diffuse];
styles=["-o","--s"];
gap=min(diff(freq));
offset=[-1 1]*gap*.055;
vis="off";if o.Visible,vis="on";end
width=t.figure.double_column_width_in;
f=figure("Color","w","Visible",vis,"Units","inches", ...
    "Position",[1 1 width numel(names)*t.figure.paper_row_height_in/2]);
tl=tiledlayout(f,numel(names),height(panels),"TileSpacing","compact","Padding","compact");
for m=1:numel(names)
    name=names(m);
    mid=name+"_median";lo=name+"_p25";hi=name+"_p75";
    limits=[0 1];
    if name=="q"
        lo="q25";hi="q75";
        y=[T.(lo);T.(hi)];y=y(isfinite(y));
        if ~isempty(y)
            pad=max(.01,.08*range(y));
            limits=[max(0,min(y)-pad),min(1,max(y)+pad)];
        end
    end
    for j=1:height(panels)
        a=nexttile(tl);hold(a,"on");
        use=T.geometry==panels.geometry(j)&T.roi==panels.roi(j);
        h=gobjects(1,numel(configs));
        for i=1:numel(configs)
            R=sortrows(T(use&T.configuration==configs(i),:),"frequency_hz");
            assert(isequal(R.frequency_hz,freq),"Expected one ROI row per frequency.");
            y=R.(mid);
            h(i)=errorbar(a,freq+offset(i),y,y-R.(lo),R.(hi)-y,styles(i), ...
                "Color",colors(i,:),"LineWidth",1,"CapSize",4,"MarkerSize",3);
        end
        set(a,"FontName",t.style.font_name,"FontSize",t.style.font_size_pt, ...
            "Box","on","XTick",freq,"YLim",limits,"XLim",[min(freq)-gap/3 max(freq)+gap/3]);
        ytickformat(a,"%.2f");
        if m==1
            heading=panels.geometry(j)+" / "+paper_roi_label(panels.roi(j));
            title(a,heading,"FontWeight","normal","FontSize",t.style.font_size_pt);
        end
        if j==1
            ylabel(a,"$"+labels(m)+"$","Interpreter","latex","FontSize",t.style.font_size_pt+2);
        else
            yticklabels(a,[]);
        end
        if m<numel(names),xticklabels(a,[]);end
        if m==1&&j==1
            lg=legend(a,h,configs,"Orientation","horizontal","Box","off", ...
                "FontSize",t.style.font_size_pt);
            lg.Layout.Tile="north";
        end
    end
end
xlabel(tl,"Excitation frequency (Hz)","FontSize",t.style.font_size_pt);
reqml.viz.exportFigure(f,fullfile(out,"experimental_angular_quantiles"), ...
    Formats=o.Formats,ResolutionDPI=t.figure.resolution_dpi,PdfContentType="vector");
if ~o.Visible,close(f);end
end
