function B = paper_mechanical_bands(o)
%PAPER_MECHANICAL_BANDS Published REQ reference bands for the paper phantoms.
% December DAct is a different phantom: bands are nominal formulation
% references, not a direct mechanical measurement of that phantom.
% This is a campaign-specific reference, NOT a general gelatin material model.
% Source: Radial Energy-Quantile Estimation for Geometry-Aware Local
% Wavenumber Mapping in Harmonic Shear Wave Elastography,
% DOI 10.1088/1361-6560/ae99a8 (experimental phantom section).
% Six stress-relaxation samples per formulation, SLS-derived phase speeds.
%
% Default: rounded published ranges, constant over 300-600 Hz, adopted for this paper.
% Exact source: supply a CSV of original frequency-specific min/max values
% with columns gelatin_pct, frequency_hz, band_min_m_s, band_max_m_s.
% RequireExact=true is optional for analyses requiring original bounds.
%
% B = paper_mechanical_bands();
% B = paper_mechanical_bands(ExactBandFile="original_mts_bands.csv", ...
%     RequireExact=true);
% B = paper_mechanical_bands(OutputFile="mechanical_reference_bands.csv");
%
% Output: one row per case, ROI and frequency; no dependence on estimates.
arguments
    o.ExactBandFile (1,1) string = ""
    o.RequireExact (1,1) logical = false
    o.OutputFile (1,1) string = ""
    o.Overwrite (1,1) logical = false
end
freq = (300:100:600)';
formulation = [5;10];
expected = table(repelem(formulation,numel(freq)),repmat(freq,2,1), ...
    'VariableNames',["gelatin_pct","frequency_hz"]);
keys = ["gelatin_pct","frequency_hz"];
bounds = ["band_min_m_s","band_max_m_s"];
if o.ExactBandFile == ""
    assert(~o.RequireExact, ...
        "Original frequency-specific mechanical bands are required; the paper reports rounded intervals only.");
    R = expected;
    R.band_min_m_s = repelem([1.8;2.8],numel(freq));
    R.band_max_m_s = repelem([2.0;3.2],numel(freq));
    kind = "published_rounded_constant";
    source = "REQ paper, DOI 10.1088/1361-6560/ae99a8";
    warning("paper:RoundedMechanicalBands", ...
        "Using approximate published ranges, not original frequency-specific bounds. Report the rounded reference explicitly in figures and statistics.");
else
    assert(isfile(o.ExactBandFile),"Missing original mechanical reference CSV: %s",o.ExactBandFile);
    R = readtable(o.ExactBandFile,TextType="string");
    assert(all(ismember([keys bounds],string(R.Properties.VariableNames))), ...
        "Original CSV must contain gelatin_pct, frequency_hz, band_min_m_s and band_max_m_s.");
    R = R(:,[keys bounds]);
    for name = [keys bounds]
        assert(isnumeric(R.(name))&&all(isfinite(R.(name))),"Invalid numeric column: %s",name);
    end
    assert(height(R)==height(expected)&&height(unique(R(:,keys)))==height(R), ...
        "Provide one unique row for each of the eight formulation-frequency pairs.");
    [ok,ix] = ismember(expected(:,keys),R(:,keys),"rows");
    assert(all(ok),"Original CSV must cover 5%% and 10%% at 300, 400, 500 and 600 Hz.");
    R = R(ix,:);
    assert(all(R.band_min_m_s>0 & R.band_max_m_s>=R.band_min_m_s), ...
        "Invalid reference interval.");
    kind = "original_frequency_specific_user_supplied";
    source = string(o.ExactBandFile);
end

% Material reference, not a full-FoV reference. December DAct uses the
% February bands by formulation only; document this distinction explicitly.
C = paper_experimental_cases();
cases = C.case_id';
parts = cell(4,2);
for k = 1:4
    rois = C.roi_names{k};
    for j = 1:2
        T = R(R.gelatin_pct==formulation(j),:);
        n = height(T);
        T.case_id = repmat(cases(k),n,1);
        T.roi = repmat(rois(j),n,1);
        T.reference_kind = repmat(kind,n,1);
        T.reference_source = repmat(source,n,1);
        T.is_approximate = repmat(o.ExactBandFile=="",n,1);
        scope="original_REQ_phantom_reference";
        if cases(k)=="inc_dact",scope="nominal_formulation_reference_other_batch";end
        T.reference_scope=repmat(scope,n,1);
        parts{k,j} = T(:,["case_id","roi","frequency_hz","gelatin_pct",bounds, ...
            "is_approximate","reference_kind","reference_source","reference_scope"]);
    end
end
B = vertcat(parts{1,:},parts{2,:},parts{3,:},parts{4,:});
assert(height(B)==32&&height(unique(B(:,["case_id","roi","frequency_hz"])))==32);
if o.OutputFile ~= ""
    assert(o.Overwrite||~isfile(o.OutputFile), ...
        "Output exists; select another filename or explicitly set Overwrite=true.");
    if o.ExactBandFile~=""
        % Do not overwrite the input source, including through relative paths.
        [okIn,inInfo]=fileattrib(o.ExactBandFile);
        if isfile(o.OutputFile)
            [okOut,outInfo]=fileattrib(o.OutputFile);
            assert(~(okIn&&okOut&&strcmp(inInfo.Name,outInfo.Name)), ...
                "Output must not overwrite the original mechanical source.");
        end
    end
    parent = fileparts(o.OutputFile);
    if parent~=""&&~isfolder(parent),mkdir(parent);end
    writetable(B,o.OutputFile);
end
end
