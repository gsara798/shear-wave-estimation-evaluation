function S=basic_estimation_multi(C,action)
%BASIC_ESTIMATION_MULTI Shared dispatcher. Jobs are sequential; APIs parallelize internally.
arguments
    C (1,1) struct
    action (1,1) string {mustBeMember(action,["estimate","mask","visualize","roi","roi_plot"])}
end
allJobs=basic_estimation_jobs(C);
J=allJobs(ismember(allJobs.estimator,C.estimators),:);
J.status=repmat("pending",height(J),1);J.message=strings(height(J),1);
J.coverage_pct=nan(height(J),1);J.retained_pct=nan(height(J),1);
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(C.code_root,"src"),"-begin");
root=fullfile(C.experiment_root,"analysis",C.estimation_run);
if action=="roi_plot"
    S=basic_estimation_comparison_plots(J,C,root);return
end
if action=="mask"
    if ~C.apply_quality_mask||~any(C.estimators=="adaptive_req")
        fprintf("Quality mask skipped (disabled or Adaptive REQ not selected).\n");S=J([],:);return
    end
    S=basic_estimation_execute(C,"mask",false);
    S.estimator=repmat("adaptive_req",height(S),1);
    out=fullfile(root,"multi_mask_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
    mkdir(out);writetable(S,fullfile(out,"summary.csv"));
    assert(~any(S.status=="failed"),"Some mask jobs failed. Inspect summary.csv.");return
end
if action=="estimate"
    % Keep the existing adaptive checkpoint contract byte-for-byte.
    adaptive=J.estimator=="adaptive_req";
    if any(adaptive)
        try
            A=basic_estimation_execute(C,"estimate",false);
            for i=find(adaptive)'
                ix=A.frequency_hz==J.frequency_hz(i)&A.M==J.M(i)&A.step_pixels==J.step_pixels(i);
                assert(nnz(ix)==1);
                J.status(i)=A.status(ix);J.message(i)=A.message(ix);J.coverage_pct(i)=A.coverage_pct(ix);
            end
        catch e
            J.status(adaptive)="failed";J.message(adaptive)=string(getReport(e,"extended","hyperlinks","off"));
        end
    end
    tree="";
    if any(~adaptive)
        [st,t]=system(sprintf('git -C "%s" rev-parse HEAD:src',C.code_root));
        assert(st==0,"Cannot identify published REQ-ML source tree.");tree=strtrim(string(t));
        [st,~]=system(sprintf('git -C "%s" diff --quiet HEAD -- src',C.code_root));
        assert(st==0,"REQ-ML src has uncommitted changes.");
    end
    previous=[NaN NaN];reuse=struct();
    for i=1:height(J)
        j=J(i,:);
        if j.estimator=="adaptive_req",continue;end
        key=[j.frequency_hz j.M];
        if ~isequal(key,previous)
            reuse=struct();previous=key;
            % Reuse existing compatible Adaptive REQ mappings even when adaptive
            % is not selected. Incompatible results are never used or overwritten.
            ref=allJobs(allJobs.estimator=="adaptive_req"&allJobs.frequency_hz==j.frequency_hz&allJobs.M==j.M,:);
            if isfile(ref.estimate_file)&&j.estimator~="aia"
                try
                    [R,id]=basic_estimation_read_result(ref,C);
                    % The fixed API independently verifies the saved sample, geometry,
                    % and mapping contract. Theory-only source edits do not invalidate CDFs.
                    if isfield(R,"patch_examples")&&isfield(R.metadata,"req_mapping_contract")
                        reuse=R;
                    end
                    clear R
                catch e
                    fprintf("  No adaptive mapping reuse: %s\n",e.message);
                end
            end
        end
        fprintf("[%d/%d] estimate | %s | %g Hz | M=%g\n",i,height(J),j.estimator,j.frequency_hz,j.M);
        try
            api="reqml.predictFixedSWS";if j.estimator=="aia",api="reqml.predictAiaSWS";end
            assert(startsWith(string(which(api)),string(C.code_root)+filesep),"Missing or wrong published API: %s",api);
            [status,R,reuse]=basic_estimation_baseline(j,C,tree,reuse);
            J.status(i)=status;J.coverage_pct(i)=100*nnz(R.valid_mask)/numel(R.valid_mask);
            clear R
        catch e
            J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
            fprintf("  FAILED: %s\n",e.message);
        end
    end
else
    views=cell(height(J),1);
    for i=1:height(J)
        j=J(i,:);
        fprintf("[%d/%d] %s | %s | %g Hz | M=%g\n",i,height(J),action,j.estimator,j.frequency_hz,j.M);
        try
            Q=basic_estimation_view(j,C);
            J.coverage_pct(i)=100*nnz(Q.original_valid_mask)/numel(Q.original_valid_mask);
            if Q.has_quality_mask,J.retained_pct(i)=100*nnz(Q.retained_mask)/numel(Q.retained_mask);end
            if action=="visualize"
                basic_estimation_render(Q,j,C);
            else
                views{i}=Q;
            end
            J.status(i)="completed";
        catch e
            J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
            fprintf("  FAILED: %s\n",e.message);
        end
    end
end
% Keep the original adaptive-only reports, and publish one unified report.
out=fullfile(root,"multi_"+action+"_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);
if action=="roi"
    parts={};
    combos=unique(J(:,["frequency_hz","M","step_pixels"]),"rows","stable");
    for k=1:height(combos)
        ix=find(J.frequency_hz==combos.frequency_hz(k)&J.M==combos.M(k)&J.step_pixels==combos.step_pixels(k));
        good=ix(J.status(ix)=="completed");
        if isempty(good),continue;end
        try
            complete=numel(good)==numel(ix);
            T=basic_estimation_comparison_roi(views(good),C,complete);
            parts{end+1}=T; %#ok<AGROW>
        catch e
            J.status(good)="failed";J.message(good)=string(getReport(e,"extended","hyperlinks","off"));
        end
    end
    if ~isempty(parts)
        T=vertcat(parts{:});writetable(T,fullfile(out,"roi_statistics.csv"));
    end
    if all(J.status=="completed")
        signature=basic_estimation_roi_signature(J,C);save(fullfile(out,"roi_signature.mat"),"signature");
    end
end
writetable(J,fullfile(out,"summary.csv"));
fprintf("Multi-estimator report: %s\n",out);
disp(J(:,["estimator","frequency_hz","M","status","coverage_pct","retained_pct","message"]));
S=J;
assert(~any(J.status=="failed"),"Some jobs failed. Inspect the multi-estimator summary.csv.");
end
