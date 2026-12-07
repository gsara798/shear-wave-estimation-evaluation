function basic_signal_quality_export(fig,base,formats,pdfType)
formats=unique(lower(string(formats)),"stable");
other=formats(formats~="fig");
if ~isempty(other)
    reqml.viz.exportFigure(fig,base,Formats=other,ResolutionDPI=300,PdfContentType=pdfType);
end
if any(formats=="fig"),savefig(fig,base+".fig");end
end
