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
validateattributes(C.cs_guess,{'numeric'},{'scalar','finite','positive'});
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
P=[];B=[];classifier=[];
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
if action=="estimate"||action=="mask"
    P=readPolicy(C.policy_file,modelID,extractor,policyID);
end
if action=="estimate"||action=="visualize"
    assert(isfolder(fullfile(C.code_root,"src")),"REQ-ML code root not found.");
    addpath(fullfile(C.code_root,"src"),"-begin");
    assert(startsWith(string(which("reqml.predictSWS")),C.code_root+filesep),"Wrong active REQ-ML code.");
end
if action=="estimate"
    % The exact reviewed inference source must remain unchanged during refactoring.
    reviewed="5c0e63d3dab9b996b9cbd7d05df899bb57794bff";
    [status,~]=system(sprintf('git -C "%s" diff --quiet %s -- src training/adaptive_req_unified/load_unified_regressor_pilot.m',C.code_root,reviewed));
    assert(status==0,"REQ-ML inference source differs from reviewed V3. Use an unchanged worktree.");
    addpath(fullfile(C.code_root,"training","adaptive_req_unified"),"-begin");
    assert(startsWith(string(which("load_unified_regressor_pilot")),C.code_root+filesep));
    B=load_unified_regressor_pilot(ModelFile=string(P.regressor_file));
    assert(string(B.manifest.model_id)==modelID&& ...
        isequal(string(B.req_predictor_names(:)),reshape(string(P.predictor_names(1:21)),[],1)));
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
                "Unified V3 requires an unfiltered, SVD=0 input.");
            identity=struct("version","basic_unified_inference_v1","processed_run",C.processed_run, ...
                "sample",fileID(j.sample_file),"manifest",fileID(j.manifest_file),"config",fileID(j.config_file), ...
                "model",fileID(string(P.regressor_file)),"code_root",C.code_root,"reviewed_source",reviewed, ...
                "frequency_hz",j.frequency_hz,"M",j.M,"step_pixels",j.step_pixels,"cs_guess",C.cs_guess);
            if isfile(j.estimate_file)
                assert(C.resume,"Estimate exists; select a new estimationRun.");
                L=load(j.estimate_file,"result","identity");assert(isequaln(L.identity,identity),"Saved inference identity changed.");
                R=L.result;J.status(i)="reused";
            else
                result=reqml.predictSWS(j.sample_file,Estimator="adaptive_req_full21",ReleaseBundle=B, ...
                    M=j.M,StepPixels=j.step_pixels,CsGuessMPerS=C.cs_guess,RequireTruth=false,UseParallel=C.use_parallel);
                result.metadata.feature_extractor_version=extractor;
                result.metadata.experimental_processed_run=C.processed_run;
                result.metadata.experimental_mask_applied=false;
                verifyResult(result,j,P,C);
                atomic(j.estimate_file,struct("result",result,"identity",identity));
                R=result;J.status(i)="completed";
            end
            verifyResult(R,j,P,C);
        elseif action=="mask"
            L=load(j.estimate_file,"result","identity");R=L.result;
            verifyResult(R,j,P,C);
            id=L.identity;
            assert(id.version=="basic_unified_inference_v1"&&id.processed_run==C.processed_run&& ...
                isequaln(id.sample,fileID(j.sample_file))&&isequaln(id.manifest,fileID(j.manifest_file))&& ...
                isequaln(id.config,fileID(j.config_file))&&isequaln(id.model,fileID(string(P.regressor_file))), ...
                "Inference inputs changed.");
            provenance=struct("version","basic_unified_mask_v1","estimate",fileID(j.estimate_file), ...
                "identity",id,"policy_file",fileID(C.policy_file),"policy",P);
            [X,idx,valid]=patchRows(R,string(P.predictor_names(:)));
            scoreable=all(isfinite(X),2);shape=size(R.cs_map);
            if isfile(j.mask_file)
                assert(C.resume,"Mask exists; select a new estimationRun.");
                V=load(j.mask_file,"quality_result","provenance");
                assert(isequaln(V.provenance,provenance),"Saved mask provenance changed.");
                Q=V.quality_result;score=reshape(Q.risk_score_map(idx),[],1);J.status(i)="reused";
            else
                if isempty(classifier)&&any(scoreable)
                    V=load(P.classifier_file,"mask_classifier");classifier=V.mask_classifier;clear V
                    assert(isequal(double(classifier.ClassNames(:)),[0;1])&&numel(classifier.Trained)==160);
                end
                score=nan(size(valid));
                for a=1:50000:numel(score)
                    b=min(a+49999,numel(score));ix=find(scoreable(a:b))+a-1;
                    if ~isempty(ix),[~,s]=predict(classifier,X(ix,:));score(ix)=double(s(:,2));end
                end
                J.status(i)="completed";
            end
            assert(isequal(isfinite(score),scoreable)&&all(score(scoreable)>=0&score(scoreable)<=1));
            keep=valid&scoreable&score<=P.risk_threshold;
            scoreMap=nan(shape);scoreMap(idx)=score;
            keepMap=false(shape);keepMap(idx)=keep;
            scoreableMap=false(shape);scoreableMap(idx)=scoreable;
            hardMap=false(shape);hardMap(idx)=~valid|~scoreable;
            masked=double(R.cs_map);masked(~keepMap)=NaN;
            quality_result=struct("original_sws_map",R.cs_map,"masked_sws_map",masked,"q_map",R.q_map, ...
                "risk_score_map",scoreMap,"retained_mask",keepMap,"rejected_mask",~keepMap, ...
                "hard_rejected_mask",hardMap,"scoreable_mask",scoreableMap,"original_valid_mask",R.valid_mask, ...
                "x_mm",R.x_mm,"z_mm",R.z_mm,"frequency_hz",j.frequency_hz,"M",j.M,"step_pixels",j.step_pixels, ...
                "policy_id",P.id,"cutoff",P.risk_threshold,"regression_model_id",P.regression_model_id, ...
                "classifier_model_id",P.classifier_model_id,"has_ground_truth",false);
            if J.status(i)=="reused"
                assert(isequaln(Q,quality_result),"Saved mask differs from frozen decision rule.");
            else
                atomic(j.mask_file,struct("quality_result",quality_result,"provenance",provenance));
            end
            J.retained_pct(i)=100*nnz(keepMap)/numel(keepMap);
        else
            V=load(j.mask_file,"quality_result","provenance");Q=V.quality_result;
            assert(Q.policy_id==policyID&&Q.regression_model_id==modelID&& ...
                Q.frequency_hz==j.frequency_hz&&Q.M==j.M&&Q.step_pixels==j.step_pixels&& ...
                V.provenance.identity.processed_run==C.processed_run&& ...
                isequaln(V.provenance.estimate,fileID(j.estimate_file)), "Saved mask identity mismatch.");
            assert(isequal(Q.retained_mask,logical(Q.original_valid_mask)&isfinite(Q.original_sws_map)& ...
                Q.original_sws_map>0&Q.scoreable_mask&Q.risk_score_map<=Q.cutoff));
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

function P=readPolicy(file,modelID,extractor,policyID)
assert(isfile(file),"Frozen VALIDATION policy missing: %s",file);
L=load(file,"contract");P=L.contract;names=string(P.predictor_names(:));
assert(P.version=="unified_mask_operating_contract_v1"&&P.cutoff_frozen&& ...
    P.id==policyID&&P.validation_target_retention==.85&&P.validation_used&&~P.test_used&& ...
    ~P.training_models_modified&&P.risk_class==1&&P.risk_threshold_pct==10&& ...
    P.hard_reject_invalid_sws&&P.hard_reject_nonfinite_predictors&& ...
    P.retention_rule=="valid_sws_and_finite_predictors_and_score_le_cutoff"&& ...
    P.coverage_denominator=="all_observations"&&P.regression_model_id==modelID&& ...
    P.classifier_model_id=="adaptive_req_unified_mask_t160_leaf02_v1"&& ...
    P.extractor_version==extractor&&P.filter_arm=="unfiltered"&& ...
    numel(names)==22&&names(end)=="reqml_q_pred"&&isfinite(P.risk_threshold)&& ...
    P.risk_threshold>=0&&P.risk_threshold<=1,"Unexpected frozen policy.");
for key=["regressor","classifier","mask_info","validation"]
    I=fileID(string(P.(key+"_file")));
    assert(I.bytes==P.(key+"_bytes")&&I.datenum==P.(key+"_stamp"),"Frozen artifact identity changed: %s",key);
end
L=load(P.mask_info_file,"mask_info","predictor_names");mi=L.mask_info;
assert(string(mi.model_id)==P.classifier_model_id&&string(mi.regressor_model_id)==P.regression_model_id&& ...
    isequal(string(L.predictor_names(:)),names)&&mi.num_learning_cycles==160&&mi.min_leaf_size==2);
fprintf("Frozen policy %s | cutoff %.17g\n",P.id,P.risk_threshold);
end

function verifyResult(R,j,P,C)
m=R.metadata;names=string(P.predictor_names(:));
assert(string(m.model_provenance_id)==P.regression_model_id&&string(m.model_file)==P.regressor_file&& ...
    string(m.release_id)==P.regression_model_id+"_development"&&m.frequency_hz==j.frequency_hz&& ...
    m.M==j.M&&m.step_pixels==j.step_pixels&&m.cs_guess_m_s==C.cs_guess&& ...
    string(m.sample_file)==j.sample_file&&~m.input_has_truth&& ...
    string(m.feature_extractor_version)==P.extractor_version&& ...
    isequal(string(m.predictor_names(:)),names(1:21)),"Inference metadata mismatch.");
assert(isequal(size(R.cs_map),size(R.q_map),size(R.valid_mask),[numel(R.z_mm),numel(R.x_mm)])&& ...
    all(isfinite(R.x_mm))&&all(isfinite(R.z_mm))&&all(diff(R.x_mm)>0)&&all(diff(R.z_mm)>0));
patchRows(R,names);
end

function [X,idx,valid]=patchRows(R,names)
E=R.patch_examples;T=R.patch_predictions;
assert(height(E)==height(T)&&all(ismember(names(1:21),string(E.Properties.VariableNames))));
idx=sub2ind(size(R.cs_map),double(E.map_iz),double(E.map_ix));
assert(numel(unique(idx))==height(E)&&numel(idx)==numel(R.cs_map),"Incomplete or duplicate patch-center grid.");
q=double(T.q_pred(:));cs=double(T.cs_pred_m_s(:));valid=logical(T.sws_valid(:))&isfinite(cs)&cs>0;
assert(isequaln(cs,reshape(double(R.cs_map(idx)),[],1))&& ...
    isequaln(q,reshape(double(R.q_map(idx)),[],1))&& ...
    isequal(valid,reshape(logical(R.valid_mask(idx)),[],1)),"Patch/map mismatch.");
X=[double(table2array(E(:,cellstr(names(1:21))))),q];
scoreable=all(isfinite(X),2);
assert(size(X,2)==22&&all(q(scoreable)>=.001&q(scoreable)<=.999));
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
