function [sample,hz,referenceMode]=basic_signal_quality_zone_reference(reportDirectory,T,requested)
%BASIC_SIGNAL_QUALITY_ZONE_REFERENCE Resolve B-mode for a saved quality report.
% Prefer completed-job provenance. Legacy summaries without sample paths
% require an explicit reference in the same acquisition and unfiltered run.
% The legacy check verifies spatial compatibility, not historical file identity.
arguments
    reportDirectory {mustBeTextScalar}
    T table
    requested (1,1) string = ""
end
reportDirectory=string(reportDirectory);
summary=fullfile(reportDirectory,"summary.csv");
required=["estimator","status","frequency_hz","sample_file"];
J=table();hasProvenance=false;
if isfile(summary)
    J=readtable(summary,"TextType","string");
    hasProvenance=all(ismember(required,string(J.Properties.VariableNames)));
end
if hasProvenance
    J=J(string(J.estimator)=="adaptive_req"&string(J.status)=="completed"& ...
        ismember(J.frequency_hz,T.frequency_hz),:);
    if requested==""
        assert(~isempty(J),"No completed adaptive reference job in report summary.");
        J=J(J.frequency_hz==min(J.frequency_hz),:);
    else
        J=J(string(J.sample_file)==requested,:);
        assert(~isempty(J),"ReferenceSampleFile does not match a completed adaptive job in this report.");
    end
    paths=unique(string(J.sample_file));freq=unique(J.frequency_hz);
    assert(isscalar(paths)&&isscalar(freq),"Ambiguous reference sample in report.");
    sample=paths;hz=freq;referenceMode="completed_job_summary";
else
    % Old report formats may lack one or more provenance columns.
    % Never guess a reference, or bypass a contradictory complete summary.
    assert(requested~="","Legacy report lacks complete sample provenance; supply ReferenceSampleFile.");
    assert(isfile(fullfile(reportDirectory,"patch_signal_quality.csv")),"Missing source patch quality report.");
    sample=requested;hz=NaN;referenceMode="legacy_explicit_reference";
    [qualityDir,~]=fileparts(reportDirectory);
    [runDir,qualityName]=fileparts(qualityDir);
    [analysisDir,runName]=fileparts(runDir);
    [experimentRoot,analysisName]=fileparts(analysisDir);
    assert(qualityName=="signal_quality"&&analysisName=="analysis"&& ...
        ismember(runName,["not_filtered","not_filtered_concat"]), ...
        "Legacy reference requires a named unfiltered signal-quality report.");
    assert(isfile(sample),"Reference sample is unavailable: %s",sample);
    L=load(sample,"wavefield_sample");w=L.wavefield_sample;
    hz=double(w.wavefield.frequency_hz);
    assert(isscalar(hz)&&isfinite(hz)&&hz>0&&any(T.frequency_hz==hz),"Reference frequency not in report.");
    expected=fullfile(experimentRoot,"processed",runName,sprintf("%gHz",hz),"wavefield_sample.mat");
    assert(sample==expected,"Legacy reference must match the report acquisition and run: %s",expected);
    % Respect any available status/frequency metadata in the old summary.
    if ~isempty(J)&&ismember("frequency_hz",string(J.Properties.VariableNames))
        J=J(J.frequency_hz==hz,:);
        if ismember("estimator",string(J.Properties.VariableNames))
            J=J(string(J.estimator)=="adaptive_req",:);
        end
        if ismember("status",string(J.Properties.VariableNames))
            J=J(string(J.status)=="completed",:);
        end
        if ismember("sample_file",string(J.Properties.VariableNames))
            J=J(string(J.sample_file)==sample,:);
        end
        assert(~isempty(J),"Legacy summary contradicts the requested reference.");
    end
    % Verify the processed sample covers the saved patch centers.
    R=T(T.frequency_hz==hz,:);x=1000*double(w.coordinates.x_m(:));z=1000*double(w.coordinates.z_m(:));
    assert(~isempty(R)&&all(isfinite(x))&&all(isfinite(z))&& ...
        all(R.x_mm>=min(x)-1e-6&R.x_mm<=max(x)+1e-6& ...
            R.z_mm>=min(z)-1e-6&R.z_mm<=max(z)+1e-6), ...
        "Legacy patch centers lie outside the reference wavefield.");
    warning("Using explicit legacy B-mode reference; historical sample identity is not recorded: %s",sample);
end
assert(isfile(sample),"Reference sample is unavailable: %s",sample);
L=load(sample,"wavefield_sample");w=L.wavefield_sample;
f=double(w.wavefield.frequency_hz);
assert(isscalar(f)&&isfinite(f)&&any(T.frequency_hz==f),"Reference frequency not in report.");
if isfinite(hz),assert(hz==f,"Reference sample frequency disagrees with report.");end
hz=f;
end
