function F=replot_paper_quality_from_pdf(referenceSHA256,o)
%REPLOT_PAPER_QUALITY_FROM_PDF Recover the zones used in a specific paper PDF.
% Supply the SHA-256 of the original experimental_quality_compact.pdf.
% The archived figure and its sidecar must be in the same quality_* folder.
% By default this only creates a preview in a new export directory.
arguments
    referenceSHA256 (1,1) string
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.FinalFigureDirectory (1,1) string = ""
end
assert(~isempty(regexp(char(referenceSHA256),'^[0-9A-Fa-f]{64}$','once')), ...
    "Supply the 64 hexadecimal digits of the reference PDF SHA-256.");
assert(isfolder(o.OutputRoot),"Paper export folder not found: %s",o.OutputRoot);
files=dir(fullfile(o.OutputRoot,"quality_*","experimental_quality_compact.pdf"));
source="";
for j=1:numel(files)
    folder=string(files(j).folder);
    if isfile(fullfile(folder,"zone_settings.mat")) && ...
            strcmpi(pdfDigest(fullfile(folder,files(j).name)),referenceSHA256)
        source=folder;
        break
    end
end
if source==""
    fprintf("No exact PDF with a saved zone_settings.mat. Archived export folders:\n");
    disp(string({files.folder})');
    error("No matching export in %s. Final figure unchanged.",o.OutputRoot);
end
p=load(fullfile(source,"zone_settings.mat"),"zoneDirectory","s","overlay");
assert(all(isfield(p,["zoneDirectory","s","overlay"])), ...
    "Incomplete original export metadata in %s",source);
zoneDir=string(p.zoneDirectory);
fprintf("Matched export: %s\nZone report: %s\n",source,zoneDir);
fprintf("Center (mm): %s | Radii (mm): %s | Bounds (mm): %s\n", ...
    mat2str(p.s.center_mm),mat2str(p.s.radii_mm),mat2str(p.s.bounds_mm));
L=load(fullfile(zoneDir,"zone_settings.mat"),"settings");
assert(isequaln(p.s,L.settings),"Zone settings changed since the original export.");
% Reuse the original B-mode frequency. Never infer the source from recency.
F=run_paper_experimental_quality(zoneDir,CodeRoot=o.CodeRoot,OutputRoot=o.OutputRoot, ...
    ReferenceFrequency=p.overlay.frequency_hz,ResolutionDPI=p.overlay.export_resolution_dpi, ...
    Formats=["png","pdf"],GenerateDiagnosticFigures=false);
assert(string(F.BModeOverlay.reference_sample)==string(p.overlay.reference_sample), ...
    "The B-mode sample path changed. Final figure unchanged.");
% Compare saved summaries after the same round trip through the CSV writer.
for name=["zone_summary.csv","zone_quality_distributions.csv"]
    previous=readtable(fullfile(source,name),TextType="string");
    current=readtable(fullfile(F.output_directory,name),TextType="string");
    assert(isequaln(previous,current),"Mismatch in %s. Final figure unchanged.",name);
end
F.source_export=source;
F.zone_directory=zoneDir;
F.preview_pdf=fullfile(F.output_directory,"experimental_quality_compact.pdf");
info=dir(F.preview_pdf);
assert(isscalar(info)&&info.bytes>0,"Missing or empty preview PDF.");
fprintf("Verified B-mode path, zone settings, retention and distribution summaries.\n");
if o.FinalFigureDirectory~=""
    assert(isfolder(o.FinalFigureDirectory),"Final figure folder does not exist.");
    F.final_pdf=fullfile(o.FinalFigureDirectory,"experimental_quality.pdf");
    [ok,msg]=copyfile(F.preview_pdf,F.final_pdf,"f");
    assert(ok,"Could not copy the final PDF: %s",msg);
    fprintf("Final figure: %s\n",F.final_pdf);
end
end

function hex=pdfDigest(filename)
fid=fopen(filename,'rb');
assert(fid>=0,"Cannot read %s",filename);
guard=onCleanup(@()fclose(fid)); %#ok<NASGU>
md=java.security.MessageDigest.getInstance('SHA-256');
md.update(fread(fid,Inf,'*int8'));
hex=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
