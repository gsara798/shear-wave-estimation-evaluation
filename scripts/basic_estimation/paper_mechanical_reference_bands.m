function [B,R]=paper_mechanical_reference_bands(o)
%PAPER_MECHANICAL_REFERENCE_BANDS Mechanical reference for REQ Feb 2026 phantoms.
% Only the four original inclusion/bilayer SAct/RSWE cases are covered.
% DOI: 10.1088/1361-6560/ae99a8, Sec. 4.3 and supplementary Eqs. 81-85.
% B: one row per gelatin formulation and frequency (8 rows).
% R: same reference mapped to each case/ROI (32 rows); join on case_id,
% roi and frequency_hz. No reference is assigned to the mixed full FoV.
%
% Default: published rounded ranges, for preliminary plots ONLY.
% BandFile: original numeric bounds CSV with columns:
%   gelatin_pct, frequency_hz, band_min_m_s, band_max_m_s
% SLSFile: original fitted sample CSV with columns:
%   gelatin_pct, sample_id, E0_pa, E1_pa, tau_s, density_kg_m3
%   exactly six unique samples per formulation; moduli in Pa, tau in s.
% RequireExact=true prevents use of the rounded published approximation.
% OutputDirectory optionally exports both tables; no files are written by default.
arguments
    o.BandFile (1,1) string = ""
    o.SLSFile (1,1) string = ""
    o.RequireExact (1,1) logical = false
    o.OutputDirectory (1,1) string = ""
end
assert(o.BandFile==""||o.SLSFile=="","Supply BandFile or SLSFile, not both.");
f=(300:100:600)';
g=[repmat(5,4,1);repmat(10,4,1)];
hz=repmat(f,2,1);
keys=table(g,hz,'VariableNames',["gelatin_pct","frequency_hz"]);
cols=["gelatin_pct","frequency_hz","band_min_m_s","band_max_m_s"];
if o.BandFile~=""
    assert(isfile(o.BandFile),"Mechanical band file not found.");
    T=readtable(o.BandFile,TextType="string");
    assert(all(ismember(cols,string(T.Properties.VariableNames))),"Band CSV columns missing.");
    T=T(:,cols);
    T=T(ismember(T.gelatin_pct,[5 10])&ismember(T.frequency_hz,f),:);
    assert(height(T)==8&&height(unique(T(:,cols(1:2)),"rows"))==8, ...
        "Expected one original band for each material/frequency.");
    B=sortrows(T,cols(1:2));
    assert(isequal(B(:,cols(1:2)),keys),"Unexpected mechanical reference keys.");
    status="original_bounds";source=o.BandFile;
elseif o.SLSFile~=""
    assert(isfile(o.SLSFile),"SLS fit file not found.");
    T=readtable(o.SLSFile,TextType="string");
    required=["gelatin_pct","sample_id","E0_pa","E1_pa","tau_s","density_kg_m3"];
    assert(all(ismember(required,string(T.Properties.VariableNames))),"SLS CSV columns missing.");
    assert(height(T)==12&&all(ismember(T.gelatin_pct,[5 10])), ...
        "Expected original six samples per formulation.");
    a=T{:,required(3:end)};
    assert(all(isfinite(a),"all")&&all(a(:,1)>0&a(:,2)>=0&a(:,3)>0&a(:,4)>0), ...
        "Invalid SLS parameters; check SI units.");
    lo=nan(8,1);hi=lo;
    for material=[5 10]
        A=T(T.gelatin_pct==material,:);
        assert(height(A)==6&&numel(unique(A.sample_id))==6&& ...
            all(~ismissing(A.sample_id)),"Expected six distinct sample IDs.");
        % E*(omega)=E0+E1*i*omega*tau/(1+i*omega*tau), nu=0.5.
        w=2*pi*f;z=1i*w.*A.tau_s';
        E=A.E0_pa'+A.E1_pa'.*z./(1+z);
        G=E/3;
        c=sqrt(2*abs(G).^2./(A.density_kg_m3'.*(abs(G)+real(G))));
        ix=g==material;lo(ix)=min(c,[],2);hi(ix)=max(c,[],2);
    end
    B=keys;B.band_min_m_s=lo;B.band_max_m_s=hi;
    status="reconstructed_original_sls";source=o.SLSFile;
else
    assert(~o.RequireExact,"Exact mechanical bands unavailable. Supply original BandFile or SLSFile.");
    B=keys;
    B.band_min_m_s=[repmat(1.8,4,1);repmat(2.8,4,1)];
    B.band_max_m_s=[repmat(2.0,4,1);repmat(3.2,4,1)];
    status="published_rounded_approximation";
    source="doi:10.1088/1361-6560/ae99a8; Sec. 4.3 (approximate ranges)";
    warning("paper:ApproximateMechanicalBands", ...
        "Using rounded published ranges for preliminary figures; not the original frequency-specific bounds.");
end
assert(all(isfinite(B.band_min_m_s)&isfinite(B.band_max_m_s)& ...
    B.band_min_m_s>0&B.band_max_m_s>=B.band_min_m_s),"Invalid mechanical band bounds.");
B.reference_status=repmat(status,height(B),1);
B.reference_source=repmat(source,height(B),1);
B.is_approximate=repmat(status=="published_rounded_approximation",height(B),1);
caseIds=["inc_sact","inc_rswe","bil_sact","bil_rswe"];
roiNames={["background","inclusion"],["background","inclusion"],["soft","hard"],["soft","hard"]};
parts=cell(8,1);k=0;
for i=1:4
    for j=1:2
        k=k+1;
        Q=B(B.gelatin_pct==5*j,:);
        Q.case_id=repmat(caseIds(i),height(Q),1);
        Q.roi=repmat(roiNames{i}(j),height(Q),1);
        parts{k}=movevars(Q,["case_id","roi"],"Before","gelatin_pct");
    end
end
R=vertcat(parts{:});
if o.OutputDirectory~=""
    if ~isfolder(o.OutputDirectory),mkdir(o.OutputDirectory);end
    suffix="";if any(B.is_approximate),suffix="_approximate";end
    writetable(B,fullfile(o.OutputDirectory,"mechanical_reference_bands"+suffix+".csv"));
    writetable(R,fullfile(o.OutputDirectory,"mechanical_reference_by_case_roi"+suffix+".csv"));
end
end
