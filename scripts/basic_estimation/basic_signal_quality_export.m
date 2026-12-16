function basic_signal_quality_export(fig,base,formats,pdfType,resolutionDPI)
% Preserve the historical default for other callers.
if nargin<5,resolutionDPI=300;end
formats=unique(lower(string(formats)),"stable");
other=formats(formats~="fig");
if ~isempty(other)
    reqml.viz.exportFigure(fig,base,Formats=other,ResolutionDPI=resolutionDPI,PdfContentType=pdfType);
end
if any(formats=="fig"),savefig(fig,base+".fig");end
end
