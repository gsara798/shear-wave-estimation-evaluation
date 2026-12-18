function paper_experimental_validate_roi_signature(csv,registry,frequencies)
%PAPER_EXPERIMENTAL_VALIDATE_ROI_SIGNATURE Reject old baselines/stale files.
% Does not load any estimator maps; checks the saved ROI file identities.
sigFile=fullfile(fileparts(csv),"roi_signature.mat");
assert(isfile(sigFile),"ROI report lacks provenance: %s",csv);
L=load(sigFile,"signature");Q=L.signature;
methods=registry.name(registry.inference);
assert(numel(Q.ids)==numel(frequencies)*numel(methods),"Unexpected ROI report size.");
keys=strings(numel(Q.ids),1);
for i=1:numel(Q.ids)
    id=Q.ids{i};ix=find(registry.name==id.estimator&registry.inference);
    assert(isscalar(ix),"Unexpected estimator in ROI signature.");
    % In particular, this includes the corrected fixed-theory subdirectory.
    expected=filesep+registry.relative_directory(ix)+filesep;
    assert(contains(id.estimate.path,expected), ...
        "Saved ROI report predates the active estimator calibration: %s. Regenerate ROI statistics.",csv);
    assert(isequaln(id.estimate,basic_estimation_file_id(id.estimate.path)), ...
        "Saved ROI estimate was changed: %s",id.estimate.path);
    if isfield(id,"mask")
        assert(isequaln(id.mask,basic_estimation_file_id(id.mask.path)),"Saved mask changed.");
    end
    for key=["sample","manifest","config"]
        v=id.input.(key);assert(isequaln(v,basic_estimation_file_id(v.path)), ...
            "ROI input changed: %s",v.path);
    end
    assert(ismember(id.input.frequency_hz,frequencies)&&id.input.M==2&&id.input.step_pixels==2);
    keys(i)=id.estimator+"__"+string(id.input.frequency_hz);
end
assert(numel(unique(keys))==numel(keys)&&all(ismember(methods,extractBefore(unique(keys),"__"))), ...
    "Incomplete or duplicated ROI signature.");
end
