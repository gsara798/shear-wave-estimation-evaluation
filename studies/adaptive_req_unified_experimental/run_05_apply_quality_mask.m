function A=run_05_apply_quality_mask(o)
%RUN_05_APPLY_QUALITY_MASK Apply the frozen Unified V3 mask to saved SWS.
% No processing, FFT, regressor prediction, model fitting or TEST access.
% Saved mask is a sidecar next to each original reqml_result.mat.
% No ground truth is assumed: report descriptive ROI/FOV statistics only.
arguments
    o.DataRoot (1,1) string = ""
    o.ReqMLCodeRoot (1,1) string = ""
    o.ModelFile (1,1) string = ""
    o.CampaignDirectory (1,1) string = ""
    o.SelectedCaseIDs (1,:) string = strings(1,0)
    o.FrequenciesHz (1,:) double = [300 400 500 600]
    o.MValues (1,:) double = 2
    o.StepPixels (1,1) double {mustBePositive,mustBeInteger} = 3
    o.Mode (1,1) string = "plan"
    o.PredictBatchRows (1,1) double {mustBePositive,mustBeInteger} = 50000
    o.ContinueOnError (1,1) logical = true
end
assert(ismember(o.Mode,["plan","run"]));
C=unified_experimental_config(DataRoot=o.DataRoot,ReqMLCodeRoot=o.ReqMLCodeRoot, ...
    ModelFile=o.ModelFile,SelectedCaseIDs=o.SelectedCaseIDs,FrequenciesHz=o.FrequenciesHz, ...
    MValues=o.MValues,StepPixels=o.StepPixels);

%% 1. Use exactly the independent VALIDATION operating policy.
campaign=o.CampaignDirectory;
if campaign=="",campaign=string(fileparts(fileparts(fileparts(C.model_file))));end
policyFile=fullfile(campaign,"quality_mask_v1","operating_policy_v1","mask_operating_contract.mat");
assert(isfile(policyFile),"Frozen VALIDATION policy not found: %s",policyFile);
L=load(policyFile,"contract");P=L.contract;
names=string(P.predictor_names(:));
assert(P.version=="unified_mask_operating_contract_v1"&&P.cutoff_frozen&& ...
    P.id=="adaptive_req_unified_mask_target85_v1"&&P.validation_target_retention==.85&& ...
    P.validation_used&&~P.test_used&&~P.training_models_modified&& ...
    P.risk_class==1&&P.risk_threshold_pct==10&& ...
    P.hard_reject_invalid_sws&&P.hard_reject_nonfinite_predictors&& ...
    P.retention_rule=="valid_sws_and_finite_predictors_and_score_le_cutoff"&& ...
    P.coverage_denominator=="all_observations"&& ...
    P.regression_model_id==C.model_label&&P.regressor_file==C.model_file&& ...
    P.classifier_model_id=="adaptive_req_unified_mask_t160_leaf02_v1"&& ...
    P.extractor_version=="v3_circular72_stable_radial"&&P.filter_arm=="unfiltered"&& ...
    numel(names)==22&&names(end)=="reqml_q_pred"&& ...
    isfinite(P.risk_threshold)&&P.risk_threshold>=0&&P.risk_threshold<=1, ...
    "Unexpected policy or model mismatch.");
check_identity(P.regressor_file,P.regressor_bytes,P.regressor_stamp);
check_identity(P.classifier_file,P.classifier_bytes,P.classifier_stamp);
check_identity(P.mask_info_file,P.mask_info_bytes,P.mask_info_stamp);
check_identity(P.validation_file,P.validation_bytes,P.validation_stamp);
L=load(P.mask_info_file,"mask_info","predictor_names");mi=L.mask_info;
assert(string(mi.model_id)==P.classifier_model_id&& ...
    string(mi.regressor_model_id)==P.regression_model_id&& ...
    isequal(string(L.predictor_names(:)),names)&& ...
    mi.num_learning_cycles==160&&mi.min_leaf_size==2);

%% 2. Inventory original estimates and sidecars; V1 is not required.
J=C.Jobs;
J.mask_file=strings(height(J),1);
for i=1:height(J)
    J.mask_file(i)=fullfile(fileparts(J.unified_file(i)),"quality_mask_target85_v1.mat");
end
J.mask_ready=isfile(J.mask_file);
J.ready=J.unified_ready&J.sample_ready;
A=C;A.Jobs=J;A.contract=P;A.status="planned";
A.role="preinspected_experimental_development";A.test_used=false;
fprintf("\nUnified V3 experimental mask | fixed cutoff %.17g\n",P.risk_threshold);
disp(J(:,["case_id","frequency_hz","M","unified_ready","sample_ready","mask_ready"]));
fprintf("Ready %d/%d | saved masks %d | policy %s\n",nnz(J.ready),height(J),nnz(J.mask_ready),policyFile);
if o.Mode=="plan",return;end
assert(any(J.ready),"No ready saved Unified V3 estimates.");
% Only the existing frozen ROI helper is needed from the earlier study.
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(C.old_study,"-begin");
assert(string(which("adaptive_req_final_case_rois"))== ...
    fullfile(C.old_study,"adaptive_req_final_case_rois.m"));

%% 3. Score the stored 21 features + stored q, using one client model.
mdl=[];rows=cell(height(J),1);
J.status=repmat("missing_input",height(J),1);J.message=strings(height(J),1);
J.elapsed_s=nan(height(J),1);J.retained_pct=nan(height(J),1);
for i=find(J.ready)'
    j=J(i,:);t=tic;
    try
        L=load(j.unified_file,"result","inference_identity");
        R=L.result;I=jsondecode(L.inference_identity);m=R.metadata;
        assert(string(I.version)=="unified_experimental_inference_v1"&& ...
            string(I.case_id)==j.case_id&&I.frequency_hz==j.frequency_hz&& ...
            I.M==j.M&&I.step_pixels==j.step_pixels&&I.cs_guess==3&& ...
            string(I.release_id)==P.regression_model_id+"_development"&& ...
            string(I.extractor)==P.extractor_version&& ...
            string(m.model_provenance_id)==P.regression_model_id&& ...
            string(m.model_file)==P.regressor_file&& ...
            string(m.release_id)==string(I.release_id)&& ...
            string(m.feature_extractor_version)==P.extractor_version&& ...
            string(m.experimental_case_id)==j.case_id&& ...
            string(m.experimental_study_id)==C.study_id&& ...
            string(m.experimental_arm)==C.model_label&& ...
            string(m.experimental_processed_run)==C.processed_run&& ...
            ~m.experimental_mask_applied&&~m.input_has_truth&& ...
            string(m.sample_file)==j.sample_file&&m.frequency_hz==j.frequency_hz&& ...
            m.M==j.M&&m.step_pixels==j.step_pixels&&m.cs_guess_m_s==3&& ...
            isequal(string(m.predictor_names(:)),names(1:21)), ...
            "Saved inference provenance differs.");
        for key=["sample","config","manifest","model"]
            a=I.(key);
            if key=="model",expected=C.model_file;else,expected=j.(key+"_file");end
            assert(string(a.path)==expected,"Input path differs.");
            check_identity(string(a.path),a.bytes,a.datenum);
        end
        cfg=jsondecode(fileread(j.config_file));
        assert(string(cfg.spatial_filter_mode)=="none"&& ...
            ~logical(cfg.donut_enabled)&&double(cfg.remove_svd_modes)==0, ...
            "The input is not the original unfiltered/SVD=0 arm.");
        spec=adaptive_req_final_case_rois(j.case_id);
        x=double(R.x_mm(:)');z=double(R.z_mm(:));
        shape=[numel(z),numel(x)];
        assert(isequal(size(R.cs_map),size(R.q_map),size(R.valid_mask),shape)&& ...
            all(isfinite(x))&&all(isfinite(z))&&all(diff(x)>0)&&all(diff(z)>0));
        E=R.patch_examples;T=R.patch_predictions;
        assert(height(E)==height(T)&&all(ismember(names(1:21),string(E.Properties.VariableNames))));
        idx=sub2ind(shape,double(E.map_iz),double(E.map_ix));
        assert(numel(unique(idx))==height(E)&&numel(idx)==prod(shape), ...
            "Expected a complete regular grid of saved patch centers.");
        q=double(T.q_pred(:));cs=double(T.cs_pred_m_s(:));
        valid=logical(T.sws_valid(:))&isfinite(cs)&cs>0;
        assert(isequaln(cs,reshape(double(R.cs_map(idx)),[],1))&& ...
            isequaln(q,reshape(double(R.q_map(idx)),[],1))&& ...
            isequal(valid,reshape(logical(R.valid_mask(idx)),[],1)));
        X=[double(table2array(E(:,cellstr(names(1:21))))),q];
        scoreable=all(isfinite(X),2);
        assert(size(X,2)==22&&all(q(scoreable)>=.001&q(scoreable)<=.999));
        provenance=struct("version","unified_experimental_mask_v1", ...
            "source",file_id(j.unified_file),"inference_identity",string(L.inference_identity), ...
            "policy_file",policyFile,"policy",P,"roi_manifest",file_id(spec.roi_manifest), ...
            "roi_spec",spec,"case_id",j.case_id,"frequency_hz",j.frequency_hz, ...
            "M",j.M,"step_pixels",j.step_pixels);
        if isfile(j.mask_file)
            V=load(j.mask_file,"quality_result","provenance");
            assert(isequaln(V.provenance,provenance),"Saved mask provenance changed.");
            Q=V.quality_result;
            assert(isequaln(Q.original_sws_map,R.cs_map)&&isequaln(Q.q_map,R.q_map)&& ...
                Q.cutoff==P.risk_threshold);
            score=reshape(double(Q.risk_score_map(idx)),[],1);
            status="reused";
        else
            if any(scoreable)&&isempty(mdl)
                fprintf("Loading compact classifier on MATLAB client...\n");
                V=load(P.classifier_file,"mask_classifier");mdl=V.mask_classifier;clear V
                assert(isequal(double(mdl.ClassNames(:)),[0;1])&&numel(mdl.Trained)==160);
            end
            score=nan(height(E),1);
            for a=1:o.PredictBatchRows:height(E)
                b=min(a+o.PredictBatchRows-1,height(E));
                ix=find(scoreable(a:b))+a-1;
                if ~isempty(ix)
                    [~,s]=predict(mdl,X(ix,:));score(ix)=double(s(:,2));
                end
            end
            status="completed";
        end
        assert(isequal(isfinite(score),scoreable)&&all(score(scoreable)>=0&score(scoreable)<=1));
        keep=valid&scoreable&score<=P.risk_threshold;
        scoreMap=nan(shape);scoreMap(idx)=score;
        keepMap=false(shape);keepMap(idx)=keep;
        scoreableMap=false(shape);scoreableMap(idx)=scoreable;
        hardMap=false(shape);hardMap(idx)=~valid|~scoreable;
        masked=double(R.cs_map);masked(~keepMap)=NaN;
        if status=="reused"
            assert(isequal(Q.retained_mask,keepMap)&&isequal(Q.rejected_mask,~keepMap)&& ...
                isequaln(Q.masked_sws_map,masked),"Cached decisions differ.");
        else
            Q=struct("case_id",j.case_id,"frequency_hz",j.frequency_hz, ...
                "M",j.M,"step_pixels",j.step_pixels,"original_sws_map",R.cs_map, ...
                "masked_sws_map",masked,"q_map",R.q_map,"risk_score_map",scoreMap, ...
                "retained_mask",keepMap,"rejected_mask",~keepMap,"hard_rejected_mask",hardMap, ...
                "original_valid_mask",R.valid_mask,"scoreable_mask",scoreableMap, ...
                "x_mm",R.x_mm,"z_mm",R.z_mm,"rois",spec.rois,"phantom_type",spec.phantom_type, ...
                "policy_id",P.id,"cutoff",P.risk_threshold,"classifier_model_id",P.classifier_model_id, ...
                "regression_model_id",P.regression_model_id,"has_ground_truth",false);
            atomic(j.mask_file,struct("quality_result",Q,"provenance",provenance));
        end

        %% 4. Descriptive ROI statistics with unchanged physical support.
        rows{i}=roi_stats(j,spec,x,z,Q);
        J.retained_pct(i)=100*nnz(keep)/numel(keep);
        J.status(i)=status;
    catch e
        J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
        fprintf("FAILED %s %gHz M%g: %s\n",j.case_id,j.frequency_hz,j.M,e.message);
        if ~o.ContinueOnError,rethrow(e);end
    end
    J.elapsed_s(i)=toc(t);
    fprintf("[%d/%d] %s %gHz M%g | %s | retained %.2f%%\n", ...
        i,height(J),j.case_id,j.frequency_hz,j.M,J.status(i),J.retained_pct(i));
end
clear mdl

%% 5. Save reports, including missing/failed jobs.
out=fullfile(C.output_directory,"quality_mask_reports","target85_"+ ...
    string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(J,fullfile(out,"mask_summary.csv"));
A.Jobs=J;A.report_directory=out;A.status="completed";
if any(~ismember(J.status,["completed","reused"])),A.status="partial";end
rows=rows(~cellfun(@isempty,rows));
A.Statistics=table();
if ~isempty(rows)
    A.Statistics=vertcat(rows{:});
    writetable(A.Statistics,fullfile(out,"roi_statistics.csv"));
end
save(fullfile(out,"mask_analysis.mat"),"A","-v7.3");
disp(groupsummary(J,"status"));
fprintf("Saved experimental mask report: %s\n",out);
end

function T=roi_stats(j,spec,x,z,Q)
% ROI statistics use each model's own valid/retained support.
% Coverage denominator is the fixed original number of centers.
% Spatial SD/CV describe variability, not estimation accuracy.
rr=spec.rois;parts=cell(numel(rr)+1,1);
cs=double(Q.original_sws_map);valid=logical(Q.original_valid_mask)&isfinite(cs)&cs>0;
keep=logical(Q.retained_mask);score=double(Q.risk_score_map);
modality="sp";if endsWith(j.case_id,"_rswe"),modality="rswe";end
for k=1:numel(parts)
    material="mixed";
    if k<=numel(rr)
        R=rr(k);c=double(R.center_mm(:)');sz=double(R.size_mm(:)');
        use=(x>=c(1)-sz(1)/2&x<=c(1)+sz(1)/2)& ...
            (z>=c(2)-sz(2)/2&z<=c(2)+sz(2)/2);
        label=string(R.name);material="soft";
        if label=="hard"||label=="inclusion_core"||contains(j.case_id,"10perc"),material="hard";end
    else
        use=true(size(cs));label="full_fov";
    end
    n=nnz(use);assert(n>0,"Empty physical ROI: %s",label);
    v=use&valid;a=use&keep;b=v&~keep;
    s0=cs(v);s1=cs(a);s2=cs(b);
    parts{k}=table(j.case_id,spec.phantom_type,modality,label,material,j.frequency_hz,j.M,j.step_pixels, ...
        n,nnz(v),nnz(use&Q.scoreable_mask),nnz(a),nnz(use&~keep),nnz(use&Q.hard_rejected_mask), ...
        100*nnz(v)/n,100*nnz(a)/n,avg(s0),avg(s1),avg(s1)-avg(s0),avg(s2), ...
        med(s0),med(s1),sd(s0),sd(s1),100*sd(s0)/avg(s0),100*sd(s1)/avg(s1), ...
        pct(s0,75)-pct(s0,25),pct(s1,75)-pct(s1,25),med(score(use&isfinite(score))), ...
        'VariableNames',["case_id","phantom_type","modality","roi","material","frequency_hz","M","step_pixels", ...
        "n_rows","n_valid","n_scoreable","n_retained","n_rejected","n_hard_rejected", ...
        "valid_coverage_pct","retained_pct","mean_sws_before_m_s","mean_sws_after_m_s","delta_mean_sws_m_s", ...
        "mean_sws_rejected_valid_m_s","median_sws_before_m_s","median_sws_after_m_s", ...
        "std_sws_before_m_s","std_sws_after_m_s","cv_before_pct","cv_after_pct", ...
        "iqr_before_m_s","iqr_after_m_s","median_risk_score"]);
end
T=vertcat(parts{:});
end
function I=file_id(p)
d=dir(p);assert(isscalar(d)&&~d.isdir);I=struct("path",string(p),"bytes",d.bytes,"datenum",d.datenum);
end
function check_identity(p,bytes,stamp)
d=dir(p);assert(isscalar(d)&&~d.isdir&&d.bytes==bytes&&d.datenum==stamp,"File identity differs: %s",p);
end
function y=avg(x)
y=NaN;if ~isempty(x),y=mean(x);end
end
function y=med(x)
y=NaN;if ~isempty(x),y=median(x);end
end
function y=sd(x)
y=NaN;if numel(x)>1,y=std(x,0);end
end
function y=pct(x,p)
y=NaN;if ~isempty(x),y=prctile(x,p);end
end
function atomic(file,data)
tmp=string(tempname(char(fileparts(file))))+".mat";
guard=onCleanup(@()delete_if_present(tmp)); %#ok<NASGU>
save(tmp,"-struct","data","-v7.3");
assert(~isfile(file),"Refusing to overwrite saved mask.");
[ok,msg]=movefile(tmp,file);assert(ok,"%s",msg);
end
function delete_if_present(file)
if isfile(file),delete(file);end
end
