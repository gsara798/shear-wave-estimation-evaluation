function basic_estimation_render(Q,j,C)
%BASIC_ESTIMATION_RENDER Use saved maps only; physical depth increases down.
validateattributes(C.sws_limits,{'numeric'},{'numel',2,'finite'});
assert(diff(C.sws_limits)>0,"SWS limits must increase.");
out=fullfile(j.output_dir,"figures");if ~isfolder(out),mkdir(out);end
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
before=double(Q.original_sws_map);before(~Q.original_valid_mask)=NaN;
after=double(Q.masked_sws_map);
maps={before,after,double(Q.q_map),double(Q.risk_score_map),double(Q.retained_mask)};
names=["sws_original","sws_masked","predicted_quantile","risk_score","quality_mask"];
labels=["SWS (m/s)","SWS (m/s)","Predicted quantile","Risk score","Retained"];
kinds=["sws","sws","q","scalar","mask"];
limits={C.sws_limits,C.sws_limits,[0 1],[0 1],[-.5 1.5]};
for k=1:numel(maps)
    base=fullfile(out,names(k));
    if ~C.overwrite_figures&&all(isfile(base+"."+C.formats)),continue;end
    fig=figure("Visible","off","Color","w","Position",[100 100 600 650]);
    guard=onCleanup(@()close(fig));
    ax=axes(fig);drawMap(ax,Q,maps{k},kinds(k),limits{k},labels(k),theme);
    reqml.viz.applyFigureStyle(fig,theme);
    exportMaps(fig,base,C.formats);
    clear guard
end
fig=figure("Visible","off","Color","w","Position",[100 100 1050 650]);
guard=onCleanup(@()close(fig));
tl=tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
ax=nexttile(tl);drawMap(ax,Q,before,"sws",C.sws_limits,"SWS (m/s)",theme);
title(ax,"Original SWS","FontWeight","normal");
ax=nexttile(tl);drawMap(ax,Q,after,"sws",C.sws_limits,"SWS (m/s)",theme);
title(ax,sprintf("Masked SWS (%.1f%% retained)",100*nnz(Q.retained_mask)/numel(Q.retained_mask)),"FontWeight","normal");
base=fullfile(out,"sws_before_after");
if C.overwrite_figures||~all(isfile(base+"."+C.formats))
    reqml.viz.applyFigureStyle(fig,theme);
    exportMaps(fig,base,C.formats);
end
clear guard
if C.show_bmode
    % Only overlay a lab B-mode with explicitly saved physical axes.
    % Never infer alignment merely from matching image dimensions.
    try
        S=load(j.sample_file,"wavefield_sample");w=S.wavefield_sample;
        a=w.acquisition;
        if ~isfield(a,"bmode_available")||~a.bmode_available|| ...
                ~isfield(a,"acquisition_format")||string(a.acquisition_format)~="verasonics_lab"
            fprintf("  B-mode overlay skipped: absent or no verified physical axes.\n");return
        end
        source=string(w.provenance.source_file);name=string(a.bmode_variable);
        if ~isfile(source),fprintf("  B-mode raw file unavailable.\n");return;end
        V=load(source,char(name),"metadata");b=abs(double(V.(char(name))));
        x=double(V.metadata.map.bmodeXmm(:)');z=double(V.metadata.map.bmodeZmm(:));
        assert(isequal(size(b),[numel(z),numel(x)])&&all(isfinite(x))&&all(isfinite(z))&& ...
            all(diff(x)>0)&&all(diff(z)>0)&&all(isfinite(b(:)))&&max(b(:))>0);
        db=20*log10(max(b/max(b(:)),1e-3));grayImage=(db+60)/60;
        % Both maps share the same physical axes, display limits and opacity.
        overlayMaps={before,after};
        overlayNames=["sws_original_bmode","sws_masked_bmode"];
        for k=1:2
            base=fullfile(out,overlayNames(k));
            if ~C.overwrite_figures&&all(isfile(base+"."+C.formats)),continue;end
            fig=figure("Visible","off","Color","w","Position",[100 100 600 700]);
            guard=onCleanup(@()close(fig));
            ax=axes(fig);
            drawBmodeOverlay(ax,Q,x,z,grayImage,overlayMaps{k},C.sws_limits);
            reqml.viz.applyFigureStyle(fig,theme);
            exportMaps(fig,base,C.formats);
            clear guard
        end
        base=fullfile(out,"sws_before_after_bmode");
        if C.overwrite_figures||~all(isfile(base+"."+C.formats))
            fig=figure("Visible","off","Color","w","Position",[100 100 1050 700]);
            guard=onCleanup(@()close(fig));
            tl=tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
            ax=nexttile(tl);
            drawBmodeOverlay(ax,Q,x,z,grayImage,before,C.sws_limits);
            title(ax,"Original SWS","FontWeight","normal");
            ax=nexttile(tl);
            drawBmodeOverlay(ax,Q,x,z,grayImage,after,C.sws_limits);
            title(ax,sprintf("Masked SWS (%.1f%% retained)",100*nnz(Q.retained_mask)/numel(Q.retained_mask)),"FontWeight","normal");
            reqml.viz.applyFigureStyle(fig,theme);
            exportMaps(fig,base,C.formats);
            clear guard
        end
    catch e
        warning("swseval:OptionalBmode","B-mode overlay skipped: %s",e.message);
    end
end
end

function drawBmodeOverlay(ax,Q,x,z,grayImage,v,limits)
% Use native B-mode axes and the physical patch-center axes, not pixel indices.
image(ax,x,z,repmat(grayImage,1,1,3));hold(ax,"on");
h=imagesc(ax,Q.x_mm,Q.z_mm,v);h.AlphaData=.65*double(isfinite(v));
axis(ax,"image");ax.YDir="reverse";
xlim(ax,[x(1) x(end)]);ylim(ax,[z(1) z(end)]);
colormap(ax,reqml.viz.mapColormap("sws",256));clim(ax,limits);
xlabel(ax,"x (mm)");ylabel(ax,"z (mm)");cb=colorbar(ax);cb.Label.String="SWS (m/s)";
hold(ax,"off");
end

function drawMap(ax,Q,v,kind,limits,label,theme)
h=imagesc(ax,Q.x_mm,Q.z_mm,v);h.AlphaData=double(isfinite(v));
axis(ax,"image");ax.YDir="reverse";ax.Color=[.82 .82 .82];
if kind=="mask",colormap(ax,[theme.rgb.gray.main;theme.rgb.teal.main]);
else,colormap(ax,reqml.viz.mapColormap(kind,256));end
clim(ax,limits);xlabel(ax,"x (mm)");ylabel(ax,"z (mm)");
cb=colorbar(ax);cb.Label.String=label;
if kind=="mask",cb.Ticks=[0 1];cb.TickLabels=["Rejected","Retained"];end
end

function exportMaps(fig,base,formats)
% Reviewed REQ-ML exporter accepts PNG/PDF/TIFF only; FIG uses MATLAB directly.
formats=unique(lower(string(formats)),"stable");
assert(~isempty(formats)&&all(ismember(formats,["png","pdf","tif","tiff","fig"])));
other=formats(formats~="fig");
if ~isempty(other)
    reqml.viz.exportFigure(fig,base,Formats=other,ResolutionDPI=300,PdfContentType="image");
end
if any(formats=="fig"),savefig(fig,base+".fig");end
end
