function [sample,hz]=basic_signal_quality_zone_reference(reportDirectory,T,requested)
%BASIC_SIGNAL_QUALITY_ZONE_REFERENCE Find the reference in the same saved report.
% The default is the lowest reported frequency, not an SWS-selected image.
% Explicit overrides must match a completed adaptive job if summary exists.
arguments
    reportDirectory {mustBeTextScalar}
    T table
    requested (1,1) string = ""
end
summary=fullfile(string(reportDirectory),"summary.csv");
if isfile(summary)
    J=readtable(summary,"TextType","string");
    required=["estimator","status","frequency_hz","sample_file"];
    assert(all(ismember(required,string(J.Properties.VariableNames))),"Report summary lacks sample provenance.");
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
    sample=paths;hz=freq;
else
    assert(requested~="","Report has no summary.csv; supply ReferenceSampleFile.");
    sample=requested;hz=NaN;
end
assert(isfile(sample),"Reference sample is unavailable: %s",sample);
L=load(sample,"wavefield_sample");w=L.wavefield_sample;
f=double(w.wavefield.frequency_hz);
assert(isscalar(f)&&isfinite(f)&&any(T.frequency_hz==f),"Reference frequency not in report.");
if isfinite(hz),assert(hz==f,"Reference sample frequency disagrees with report.");end
hz=f;
end
