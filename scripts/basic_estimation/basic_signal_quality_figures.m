function basic_signal_quality_figures(Q,P,V,C,out)
%BASIC_SIGNAL_QUALITY_FIGURES Native quality maps and matched patch maps.
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
if ~isfolder(out),mkdir(out);end
if isempty(P)
    x=Q.x_m*1e3;z=Q.z_m*1e3;
    maps={Q.harmonic_snr_db,1e6*Q.amplitude_m,1e6*Q.residual_rms_m,Q.complex_repeatability_db};
else
    x=V.x_mm;z=V.z_mm;
    maps={P.harmonic_snr_db,1e6*P.amplitude_rms_m,1e6*P.residual_rms_m,P.complex_repeatability_db};
end
names=["harmonic_snr","harmonic_amplitude","residual_rms","complex_repeatability"];
labels=["Harmonic signal-to-residual ratio [dB]","Harmonic amplitude [um]","Residual RMS [um]","Complex repeatability [dB]"];
% Shared native-derived amplitude/residual limits for all maps of a frequency.
% Explicit overrides allow the same physical scale across frequencies.
o=C.signal_quality;
limits={o.snr_clim,positiveLimits(1e6*Q.amplitude_m,o.amplitude_clim_um,97), ...
    positiveLimits(1e6*Q.residual_rms_m,o.residual_clim_um,98),o.repeatability_clim};
for k=1:numel(maps)
    draw(x,z,maps{k},labels(k),limits{k},C,theme,fullfile(out,names(k)));
end
if ~isempty(P)&&V.has_quality_mask
    draw(x,z,P.harmonic_snr_db,labels(1),limits{1},C,theme, ...
        fullfile(out,"harmonic_snr_retained"),V.retained_mask);
    draw(x,z,P.harmonic_snr_db,labels(1),limits{1},C,theme, ...
        fullfile(out,"harmonic_snr_rejected_valid"),V.original_valid_mask&~V.retained_mask);
    draw(x,z,V.risk_score_map,"Predicted risk",[0 1],C,theme,fullfile(out,"adaptive_risk"));
end
end
function limits=positiveLimits(v,override,p)
if ~isempty(override),limits=override;return;end
v=v(isfinite(v)&v>=0);hi=1;
if ~isempty(v)&&max(v)>0
    % Linear interpolation of empirical order statistics; no toolbox needed.
    v=sort(v(:));t=1+(numel(v)-1)*p/100;
    lo=floor(t);up=ceil(t);hi=v(lo)+(t-lo)*(v(up)-v(lo));
    if hi<=0,hi=max(v);end
end
limits=[0 hi];
end
function draw(x,z,v,label,limits,C,theme,base,mask)
if nargin<9,mask=true(size(v));end
validateattributes(limits,{'numeric'},{'numel',2,'finite','increasing'});
fig=figure("Visible","off","Color","w","Position",[100 100 600 650]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);valid=~isnan(v)&mask;
v(v==Inf)=limits(2);v(v==-Inf)=limits(1);v(~valid)=NaN;
h=imagesc(ax,x,z,v);h.AlphaData=double(valid);axis(ax,"image");ax.YDir="reverse";ax.Color=[.82 .82 .82];
colormap(ax,reqml.viz.mapColormap("sws",256));clim(ax,limits);xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");
cb=colorbar(ax);cb.Label.String=label;
reqml.viz.applyFigureStyle(fig,theme);
basic_signal_quality_export(fig,base,C.formats,"image");
end
