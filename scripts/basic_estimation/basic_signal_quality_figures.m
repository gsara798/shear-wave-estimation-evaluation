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
for k=1:numel(maps)
    map=maps{k};
    if ismember(k,[1 4]),limits=[-10 30];else
        v=map(isfinite(map));limits=[0 1];if ~isempty(v)&&max(v)>0,limits=[0 max(v)];end
    end
    draw(x,z,map,labels(k),limits,C,theme,fullfile(out,names(k)));
end
if ~isempty(P)&&V.has_quality_mask
    draw(x,z,P.harmonic_snr_db,"Harmonic signal-to-residual ratio [dB]",[-10 30],C,theme, ...
        fullfile(out,"harmonic_snr_retained"),V.retained_mask);
    draw(x,z,P.harmonic_snr_db,"Harmonic signal-to-residual ratio [dB]",[-10 30],C,theme, ...
        fullfile(out,"harmonic_snr_rejected_valid"),V.original_valid_mask&~V.retained_mask);
    draw(x,z,V.risk_score_map,"Predicted risk",[0 1],C,theme,fullfile(out,"adaptive_risk"));
end
end
function draw(x,z,v,label,limits,C,theme,base,mask)
if nargin<9,mask=true(size(v));end
fig=figure("Visible","off","Color","w","Position",[100 100 600 650]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);valid=~isnan(v)&mask;
v(v==Inf)=limits(2);v(v==-Inf)=limits(1);v(~valid)=NaN;
h=imagesc(ax,x,z,v);h.AlphaData=double(valid);axis(ax,"image");ax.YDir="reverse";ax.Color=[.82 .82 .82];
colormap(ax,parula(256));clim(ax,limits);xlabel(ax,"x [mm]");ylabel(ax,"z [mm]");
cb=colorbar(ax);cb.Label.String=label;
reqml.viz.applyFigureStyle(fig,theme);
basic_signal_quality_export(fig,base,C.formats,"image");
end
