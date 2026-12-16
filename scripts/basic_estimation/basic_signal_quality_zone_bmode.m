function basic_signal_quality_zone_bmode(sample,T,center,radii,bounds,zones,colors,o,theme,base)
%BASIC_SIGNAL_QUALITY_ZONE_BMODE Display disjoint geometric zones on native B-mode.
% Same zone-classification helper as the CSV. Never infer axes from SWS.
% The colored field describes center locations, not patch-support purity.
[b,x,z]=basic_estimation_load_bmode(sample);
% imagesc uses uniform axis spacing. Reject rather than stretch a
% nonuniform reference (the lab/legacy acquisitions normally use regular grids).
dx=diff(x);dz=diff(z);
assert(max(abs(dx-median(dx)))<=1e-6*max(abs(median(dx)),eps)&& ...
    max(abs(dz-median(dz)))<=1e-6*max(abs(median(dz)),eps), ...
    "Nonuniform native B-mode axes; overlay cannot be drawn with imagesc.");
assert(~isempty(T),"No patch centers at the reference frequency.");
tol=1e-6*max([1;abs(x(:));abs(z(:))]);
assert(all(T.x_mm>=x(1)-tol&T.x_mm<=x(end)+tol&T.z_mm>=z(1)-tol&T.z_mm<=z(end)+tol), ...
    "Reference patch centers lie outside native B-mode axes.");
[X,Z]=meshgrid(x,z);zone=basic_signal_quality_radial_zones(X,Z,center,radii,bounds);
db=20*log10(max(b/max(b(:)),realmin("double")));
rgb=zeros([size(b),3]);alpha=zeros(size(b));
for k=1:numel(zones)
    mask=zone==zones(k);alpha(mask)=o.ZoneAlpha;
    for c=1:3
        plane=rgb(:,:,c);plane(mask)=colors(k,c);rgb(:,:,c)=plane;
    end
end
fig=figure("Visible","off","Color","w","Position",[100 100 720 720]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);imagesc(ax,x,z,db);hold(ax,"on");
colormap(ax,gray(256));clim(ax,o.BModeDBRange);
h=image(ax,"XData",[x(1),x(end)],"YData",[z(1),z(end)],"CData",rgb,"AlphaData",alpha);
h.HandleVisibility="off";
% Outline the geometric analysis boundaries, independent of retention.
t=linspace(0,2*pi,721);
for k=1:2
    c=colors(k,:);
    plot(ax,center(1)+radii(k)*cos(t),center(2)+radii(k)*sin(t),"-", ...
        "Color",c,"LineWidth",1.6,"HandleVisibility","off");
end
plot(ax,center(1),center(2),"w+","MarkerSize",9,"LineWidth",1.5,"HandleVisibility","off");
% Finite analysis bounds only; unbounded sides are clipped to image extent.
clip=[max(bounds(1),x(1)),min(bounds(2),x(end)),max(bounds(3),z(1)),min(bounds(4),z(end))];
if all(isfinite(clip))&&clip(1)<clip(2)&&clip(3)<clip(4)&&any(isfinite(bounds))
    rectangle(ax,"Position",[clip(1),clip(3),clip(2)-clip(1),clip(4)-clip(3)], ...
        "EdgeColor","w","LineStyle","--","LineWidth",1,"HandleVisibility","off");
end
% Legend proxies keep the geometric colors consistent with the zone maps.
for k=1:numel(zones)
    plot(ax,NaN,NaN,"s","MarkerFaceColor",colors(k,:),"MarkerEdgeColor",colors(k,:), ...
        "MarkerSize",8,"LineStyle","none","DisplayName",zones(k));
end
if o.ShowPatchCenters
    % All unique centers in this frequency, across the selected M/step
    % combinations. Includes retained and rejected, not just retained.
    xy=unique(T(T.zone~="outside",["x_mm","z_mm"]),"rows");
    scatter(ax,xy.x_mm,xy.z_mm,5,"w","filled","MarkerFaceAlpha",.45, ...
        "MarkerEdgeColor","none","DisplayName","Patch centers");
end
axis(ax,"image");ax.YDir="reverse";xlim(ax,[x(1) x(end)]);ylim(ax,[z(1) z(end)]);
xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");box(ax,"on");
cb=colorbar(ax);cb.Label.String="B-mode magnitude [dB re. maximum]";
legend(ax,"Location","best","Interpreter","none");
reqml.viz.applyFigureStyle(fig,theme);
% Image PDF avoids MATLAB's vector transparency flattening.
basic_signal_quality_export(fig,base,o.Formats,"image",theme.figure.resolution_dpi);
end
