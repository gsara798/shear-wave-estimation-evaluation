function validate_unified_experimental_v1(m,identity,j)
% Validate BOTH the historical stage-02 ModelBundle and release schemas.
% ModelBundle predates metadata.release_id; it records the actual frozen
% model_id, model_file and model_resolution. Never accept an arbitrary
% model merely because release_id is absent.
required=["model_provenance_id","model_file","experimental_case_id", ...
    "experimental_arm","experimental_processed_run","experimental_study_id","experimental_mask_applied"];
missing=required(~isfield(m,cellstr(required)));
assert(isempty(missing),"V1 experimental provenance missing: %s",strjoin(missing,", "));
assert(string(m.model_provenance_id)=="adaptive_req_full21_unfiltered_final_v1", ...
    "V1 frozen regressor identity differs.");
assert(endsWith(string(m.model_file),fullfile("models","adaptive_req_full21_v1","req_model.mat")), ...
    "V1 model file is not from the published Full21 release.");
if isfield(m,"release_id")
    assert(string(m.release_id)=="adaptive_req_full21_v1","V1 release identity differs.");
else
    assert(isfield(m,"model_resolution")&&string(m.model_resolution)=="adaptive_req_full21_v1_release", ...
        "V1 historical ModelBundle provenance differs.");
end
% The Nov-06 predictSWS implementation records neither predictor_names
% nor release_id. The frozen model loader already verified the Full21
% predictor order before inference; the recorded model ID and release
% file fingerprint are the independent historical identity checks.
if isfield(m,"predictor_names")
    names=string(m.predictor_names(:));assert(numel(names)==21&&numel(unique(names))==21);
end
assert(string(m.experimental_case_id)==j.case_id&& ...
    string(m.experimental_arm)=="adaptive_req_full21_unfiltered_v1"&& ...
    string(m.experimental_study_id)=="adaptive_req_final_experimental_v1"&& ...
    string(m.experimental_processed_run)=="adaptive_req_final_unfiltered_v1"&& ...
    ~logical(m.experimental_mask_applied),"V1 experimental arm differs.");
if isfield(m,"experimental_inference_identity")
    assert(string(m.experimental_inference_identity)==string(identity),"V1 embedded inference identity differs.");
end
I=jsondecode(identity);
assert(string(I.study_id)=="adaptive_req_final_experimental_v1"&& ...
    string(I.case_id)==j.case_id&&string(I.model_label)=="adaptive_req_full21_unfiltered_v1"&& ...
    string(I.processed_run)=="adaptive_req_final_unfiltered_v1"&&string(I.filter_arm)=="unfiltered"&& ...
    I.frequency_hz==j.frequency_hz&&I.M==j.M&&I.step_pixels==j.step_pixels, ...
    "V1 stage-02 identity differs.");
% The three input fingerprints must match the current source, not merely
% the acquisition name. No need to reload the historical ensemble.
keys=["sample","processing_config","processing_manifest"];
paths=[j.sample_file,j.config_file,j.manifest_file];
for k=1:numel(keys)
    s=I.(keys(k));assert(string(s.path)==paths(k),"V1 source path differs.");
    d=dir(paths(k));
    assert(isscalar(d)&&d.bytes==s.bytes&&abs(d.datenum-s.datenum)<=eps(double(d.datenum)), ...
        "V1 source changed since inference: %s",paths(k));
end
% Historical stage-02 release identity is a JSON array of file records.
% Do not require the current model/quality-mask files to exist: only the
% saved estimates are being compared.
release=I.release;
if iscell(release),release=[release{:}];end
assert(isstruct(release)&&any(string({release.path})==string(m.model_file)), ...
    "V1 recorded release does not contain its regressor file.");
end
