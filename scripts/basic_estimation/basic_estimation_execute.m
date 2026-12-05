function J=basic_estimation_execute(C,action)
%BASIC_ESTIMATION_EXECUTE Generic experimental orchestration; REQ-ML is read-only.
% No training, calibration, reprocessing or assumptions about tissue truth.
arguments
    C (1,1) struct
    action (1,1) string {mustBeMember(action,["estimate","mask","visualize","roi"])}
end
modelID="adaptive_req_full21_unified_pilot_t160_leaf2_v1";
extractor="v3_circular72_stable_radial";
policyID="adaptive_req_unified_mask_target85_v1";
assert(isfolder(C.experiment_root),"Experiment root not found.");
assert(isvarname(char(replace(C.processed_run,"-","_")))&& ...
    isvarname(char(replace(C.estimation_run,"-","_"))),"Use simple named runs.");
validateattributes(C.M_values,{'numeric'},{'vector','nonempty','finite','positive'});
validateattributes(C.step_pixels,{'numeric'},{'scalar','integer','positive'});

processed=fullfile(C.experiment_root,"processed",C.processed_run);
assert(isfolder(processed),"Processed run missing: %s",processed);
freq=C.frequencies;
if ischar(freq)||isstring(freq)
    assert(isequal(string(freq),"all"),"Frequencies must be numeric or all.");
    d=dir(fullfile(processed,"*Hz"));d=d([d.isdir]);freq=[];
    for i=1:numel(d)
        token=regexp(d(i).name,'^([0-9]+(?:\.[0-9]+)?)Hz$','tokens','once');
        if ~isempty(token),freq(end+1)=str2double(token{1});end %#ok<AGROW>
    end
end
validateattributes(freq,{'numeric'},{'vector','nonempty','finite','positive'});
freq=unique(freq,"stable");
root=fullfile(C.experiment_root,"estimates",C.estimation_run,"REQ-ML",modelID);
analysisRoot=fullfile(C.experiment_root,"analysis",C.estimation_run);
J=table();
for hz=freq(:)'
    for M=unique(C.M_values(:)',"stable")
        input=fullfile(processed,sprintf("%gHz",hz));
        output=fullfile(root,sprintf("%gHz",hz),"M"+string(M),"step"+string(C.step_pixels));
        J=[J;table(hz,M,C.step_pixels,fullfile(input,"wavefield_sample.mat"), ...
            fullfile(input,"processing_manifest.json"),fullfile(processed,"run_config.json"), ...
            output,fullfile(output,"reqml_result.mat"),fullfile(output,"quality_mask_target85_v1.mat"), ...
            'VariableNames',["frequency_hz","M","step_pixels","sample_file","manifest_file", ...
            "config_file","output_dir","estimate_file","mask_file"])]; %#ok<AGROW>
    end
end
disp(J(:,["frequency_hz","M","step_pixels","sample_file"]));
B=[];bundleID=[];sourceTree="";
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
if action~="roi"
    assert(isfolder(fullfile(C.code_root,"src")),"REQ-ML code root not found: %s",C.code_root);
    addpath(fullfile(C.code_root,"src"),"-begin");
    for name=["reqml.models.loadAdaptiveREQ","reqml.predictAdaptiveSWS","reqml.applyQualityMask","reqml.viz.figureTheme"]
        assert(startsWith(string(which(name)),C.code_root+filesep), ...
            "Wrong or missing published REQ-ML function: %s",name);
    end
end
if action=="estimate"||action=="mask"
    % Record the active published source, not a historical development commit.
    [status,tree]=system(sprintf('git -C "%s" rev-parse HEAD:src',C.code_root));
    assert(status==0,"Cannot identify REQ-ML source tree.");
    sourceTree=strtrim(string(tree));
    [status,~]=system(sprintf('git -C "%s" diff --quiet HEAD -- src',C.code_root));
    assert(status==0,"REQ-ML src has uncommitted changes; use a clean release worktree.");
    B=reqml.models.loadAdaptiveREQ(ModelDirectory=C.model_directory, ...
        LoadQualityMask=action=="mask",VerifyHashes=C.verify_hashes);
    assert(B.release_id=="adaptive_req_v1"&&B.spec.regression_model_id==modelID&& ...
        B.spec.extractor_version==extractor&&B.spec.policy_id==policyID);
    bundleID=struct("release_id",B.release_id,"regressor",fileID(B.model_file), ...
        "spec",fileID(fullfile(C.model_directory,"operating_spec.mat")), ...
        "manifest",fileID(fullfile(C.model_directory,"manifest.json")));
    fprintf("Published release %s | frozen cutoff %.17g\n",B.release_id,B.risk_threshold);
end
J.status=repmat("pending",height(J),1);J.message=strings(height(J),1);
J.retained_pct=nan(height(J),1);
roiParts=cell(height(J),1);
for i=1:height(J)
    j=J(i,:);
    fprintf("[%d/%d] %s | %g Hz | M=%g\n",i,height(J),action,j.frequency_hz,j.M);
    try
        if action=="estimate"
            assert(isfile(j.sample_file)&&isfile(j.manifest_file)&&isfile(j.config_file),"Missing EWP input.");
            cfg=jsondecode(fileread(j.config_file));man=jsondecode(fileread(j.manifest_file));
            % Effective manifest controls filtering: EWP may retain donut_enabled=true
            % even when spatial_filter_mode=none. Do not mistake that for filtering.
            assert(string(cfg.spatial_filter_mode)=="none"&&cfg.remove_svd_modes==0&& ...
                ~man.processing.spatial_filter.enabled&&string(man.processing.spatial_filter.type)=="none"&& ...
                man.processing.svd.removed_leading_modes==0&&man.frequency_hz==j.frequency_hz, ...
                "Adaptive REQ release requires an unfiltered, SVD=0 input.");
            identity=inferenceIdentity(j,C,bundleID,sourceTree);
            if isfile(j.estimate_file)
                assert(C.resume,"Estimate exists; select a new estimationRun.");
                L=load(j.estimate_file,"result","identity");
                assert(isequaln(L.identity,identity),"Saved inference identity changed; select a new estimationRun.");
                R=L.result;J.status(i)="reused";
            else
                result=reqml.predictAdaptiveSWS(j.sample_file,Bundle=B, ...
                    M=j.M,StepPixels=j.step_pixels,UseParallel=C.use_parallel,Verbose=true);
                result.metadata.experimental_processed_run=C.processed_run;
                verifyResult(result,j,B);
                atomic(j.estimate_file,struct("result",result,"identity",identity));
                R=result;J.status(i)="completed";
            end
            verifyResult(R,j,B);
        elseif action=="mask"
            L=load(j.estimate_file,"result","identity");R=L.result;
            verifyResult(R,j,B);
            id=L.identity;
            assert(isequaln(id,inferenceIdentity(j,C,bundleID,sourceTree)), ...
                "Inference inputs or release changed; select a new estimationRun.");
            provenance=struct("version","basic_release_mask_v1","estimate",fileID(j.estimate_file), ...
                "identity",id,"classifier",fileID(B.mask_file), ...
                "policy_id",B.spec.policy_id,"cutoff",B.risk_threshold);
            if isfile(j.mask_file)
                assert(C.resume,"Mask exists; select a new estimationRun.");
                V=load(j.mask_file,"quality_result","provenance");
                assert(isequaln(V.provenance,provenance),"Saved mask provenance changed.");
                Q=V.quality_result;J.status(i)="reused";
            else
                % Public API owns the quality decision. Adapter preserves saved-map
                % fields expected by the existing renderer and ROI statistics.
                scored=reqml.applyQualityMask(R,Bundle=B);
                Q=basic_estimation_quality_view(R,scored);
                verifyMask(Q,j,policyID,modelID);
                atomic(j.mask_file,struct("quality_result",Q,"provenance",provenance));
                J.status(i)="completed";
            end
            verifyMask(Q,j,policyID,modelID);
            J.retained_pct(i)=100*nnz(Q.retained_mask)/numel(Q.retained_mask);
        else
            V=load(j.mask_file,"quality_result","provenance");Q=V.quality_result;
            verifyMask(Q,j,policyID,modelID);
            id=V.provenance.identity;
            assert(V.provenance.version=="basic_release_mask_v1"&& ...
                id.version=="basic_release_inference_v1"&&id.processed_run==C.processed_run&& ...
                isequaln(id.sample,fileID(j.sample_file))&& ...
                isequaln(id.manifest,fileID(j.manifest_file))&&isequaln(id.config,fileID(j.config_file))&& ...
                isequaln(V.provenance.estimate,fileID(j.estimate_file)), "Saved mask identity mismatch.");
            J.retained_pct(i)=100*nnz(Q.retained_mask)/numel(Q.retained_mask);
            if action=="visualize"
                basic_estimation_render(Q,j,C);
            else
                roiParts{i}=basic_estimation_roi_stats(Q,C);
            end
            J.status(i)="completed";
        end
        fprintf("  %s | retained %.2f%%\n",J.status(i),J.retained_pct(i));
    catch e
        J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
        fprintf("  FAILED: %s\n",e.message);
    end
end
out=fullfile(analysisRoot,action+"_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(J,fullfile(out,"summary.csv"));
if action=="roi"
    roiParts=roiParts(~cellfun(@isempty,roiParts));
    if ~isempty(roiParts),writetable(vertcat(roiParts{:}),fullfile(out,"roi_statistics.csv"));end
end
fprintf("Report: %s\n",out);disp(J(:,["frequency_hz","M","status","retained_pct","message"]));
assert(~any(J.status=="failed"),"Some jobs failed. Inspect summary.csv.");
end

function id=inferenceIdentity(j,C,bundleID,sourceTree)
id=struct("version","basic_release_inference_v1","processed_run",C.processed_run, ...
    "sample",fileID(j.sample_file),"manifest",fileID(j.manifest_file),"config",fileID(j.config_file), ...
    "bundle",bundleID,"source_tree",sourceTree,"frequency_hz",j.frequency_hz, ...
    "M",j.M,"step_pixels",j.step_pixels);
end

function verifyResult(R,j,B)
m=R.metadata;
assert(string(m.model_provenance_id)==B.spec.regression_model_id&& ...
    string(m.model_file)==B.model_file&&string(m.release_id)==B.release_id&& ...
    m.frequency_hz==j.frequency_hz&&m.M==j.M&&m.step_pixels==j.step_pixels&& ...
    m.cs_guess_m_s==3&&string(m.sample_file)==j.sample_file&&~m.input_has_truth&& ...
    string(m.feature_extractor_version)==B.spec.extractor_version&& ...
    isequal(string(m.predictor_names(:)),string(B.req_predictor_names(:))),"Inference metadata mismatch.");
assert(isequal(size(R.cs_map),size(R.q_map),size(R.valid_mask),[numel(R.z_mm),numel(R.x_mm)])&& ...
    all(isfinite(R.x_mm))&&all(isfinite(R.z_mm))&&all(diff(R.x_mm)>0)&&all(diff(R.z_mm)>0));
E=R.patch_examples;T=R.patch_predictions;
assert(height(E)==height(T));
idx=sub2ind(size(R.cs_map),double(E.map_iz),double(E.map_ix));
assert(numel(unique(idx))==height(E)&&numel(idx)==numel(R.cs_map),"Incomplete or duplicate patch-center grid.");
q=double(T.q_pred(:));cs=double(T.cs_pred_m_s(:));valid=logical(T.sws_valid(:))&isfinite(cs)&cs>0;
assert(isequaln(cs,reshape(double(R.cs_map(idx)),[],1))&& ...
    isequaln(q,reshape(double(R.q_map(idx)),[],1))&& ...
    isequal(valid,reshape(logical(R.valid_mask(idx)),[],1)),"Patch/map mismatch.");
end

function verifyMask(Q,j,policyID,modelID)
assert(Q.policy_id==policyID&&Q.regression_model_id==modelID&& ...
    Q.release_id=="adaptive_req_v1"&&Q.cutoff==0.35090525793650784&& ...
    Q.frequency_hz==j.frequency_hz&&Q.M==j.M&&Q.step_pixels==j.step_pixels&& ...
    isequal(Q.retained_mask,logical(Q.original_valid_mask)&isfinite(Q.original_sws_map)& ...
    Q.original_sws_map>0&Q.scoreable_mask&Q.risk_score_map<=Q.cutoff), ...
    "Saved mask identity or decision mismatch.");
expected=Q.original_sws_map;expected(~Q.retained_mask)=NaN;
assert(isequaln(expected,Q.masked_sws_map),"Saved masked SWS mismatch.");
end

function I=fileID(p)
d=dir(p);assert(isscalar(d)&&~d.isdir,"File missing: %s",p);
I=struct("path",string(p),"bytes",d.bytes,"datenum",d.datenum);
end
function atomic(file,data)
folder=fileparts(file);if ~isfolder(folder),mkdir(folder);end
tmp=string(tempname(char(folder)))+".mat";
guard=onCleanup(@()deleteIfPresent(tmp)); %#ok<NASGU>
save(tmp,"-struct","data","-v7.3");
assert(~isfile(file),"Refusing to overwrite %s",file);
[ok,msg]=movefile(tmp,file);assert(ok,"%s",msg);
end
function deleteIfPresent(file)
if isfile(file),delete(file);end
end
