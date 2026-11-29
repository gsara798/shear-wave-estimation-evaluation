function A=run_01_estimate_sws(o)
% Infer ONLY Unified on original unfiltered EWP samples; resume safely.
arguments
 o.DataRoot (1,1) string = ""
 o.ReqMLCodeRoot (1,1) string = ""
 o.ModelFile (1,1) string = ""
 o.SelectedCaseIDs (1,:) string = strings(1,0)
 o.FrequenciesHz (1,:) double = [300 400 500 600]
 o.MValues (1,:) double = 2
 o.StepPixels (1,1) double {mustBePositive,mustBeInteger} = 3
 o.Mode (1,1) string = "plan"
 o.UseParallel (1,1) logical = true
 o.Verbose (1,1) logical = false
 o.ContinueOnError (1,1) logical = true
end
assert(ismember(o.Mode,["plan","run"]));
C=unified_experimental_config(DataRoot=o.DataRoot,ReqMLCodeRoot=o.ReqMLCodeRoot,ModelFile=o.ModelFile, ...
 SelectedCaseIDs=o.SelectedCaseIDs,FrequenciesHz=o.FrequenciesHz,MValues=o.MValues,StepPixels=o.StepPixels);
J=C.Jobs;A=C;A.status="planned";
disp(J(:,["case_id","frequency_hz","M","sample_ready","v1_ready","unified_ready"]));
fprintf("Samples ready %d/%d | V1 ready %d | Unified ready %d | model %d\n",nnz(J.sample_ready),height(J),nnz(J.v1_ready),nnz(J.unified_ready),C.model_ready);
if o.Mode=="plan",return;end
assert(C.model_ready,"Unified pilot model missing.");
guard=unified_experimental_paths(C); %#ok<NASGU>
B=load_unified_regressor_pilot(ModelFile=C.model_file);
J.status=repmat("pending",height(J),1);J.message=strings(height(J),1);J.elapsed_s=nan(height(J),1);J.coverage_pct=J.elapsed_s;
for i=1:height(J)
 j=J(i,:);t=tic;
 if ~j.sample_ready,J.status(i)="missing_sample";continue;end
 try
  P=jsondecode(fileread(j.config_file));
  assert(string(P.spatial_filter_mode)=="none"&&~logical(P.donut_enabled)&&double(P.remove_svd_modes)==0,"Input not unfiltered/SVD=0.");
  identity=struct("version","unified_experimental_inference_v1","case_id",j.case_id, ...
   "frequency_hz",j.frequency_hz,"M",j.M,"step_pixels",j.step_pixels,"cs_guess",3, ...
   "sample",file_id(j.sample_file),"config",file_id(j.config_file),"manifest",file_id(j.manifest_file), ...
   "model",file_id(C.model_file),"release_id",B.release_id,"extractor","v3_circular72_stable_radial");
  inference_identity=string(jsonencode(identity));
  if isfile(j.unified_file)
   L=load(j.unified_file,"inference_identity","result");
   assert(string(L.inference_identity)==inference_identity,"Existing output has different provenance.");
   result=L.result;J.status(i)="reused";
  else
   result=reqml.predictSWS(j.sample_file,Estimator="adaptive_req_full21",ReleaseBundle=B, ...
    M=j.M,StepPixels=j.step_pixels,CsGuessMPerS=3,RequireTruth=false,UseParallel=o.UseParallel,Verbose=o.Verbose);
   result.metadata.experimental_case_id=j.case_id;
   result.metadata.experimental_study_id=C.study_id;
   result.metadata.experimental_arm=C.model_label;
   result.metadata.experimental_processed_run=C.processed_run;
   result.metadata.experimental_mask_applied=false;
   result.metadata.feature_extractor_version=identity.extractor;
   result.metadata.experimental_inference_identity=inference_identity;
   check_result(result,j,B.release_id);
   folder=fileparts(j.unified_file);if ~isfolder(folder),mkdir(folder);end
   tmp=string(tempname(folder))+".mat";save(tmp,"result","inference_identity","-v7.3");
   assert(~isfile(j.unified_file)&&movefile(tmp,j.unified_file));J.status(i)="completed";
  end
  check_result(result,j,B.release_id);
  valid=logical(result.valid_mask)&isfinite(result.cs_map)&result.cs_map>0;
  J.coverage_pct(i)=100*nnz(valid)/numel(valid);
 catch e
  J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
  if ~o.ContinueOnError,rethrow(e);end
 end
 J.elapsed_s(i)=toc(t);fprintf("[%d/%d] %s %gHz M%g: %s (%.1fs)\n",i,height(J),j.case_id,j.frequency_hz,j.M,J.status(i),J.elapsed_s(i));
end
A.Jobs=J;A.status="finished";if any(J.status=="failed"),A.status="partial_failed";end
folder=fullfile(C.output_directory,"estimation_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(folder);writetable(J,fullfile(folder,"estimation_summary.csv"));A.report_directory=folder;
disp(groupsummary(J,"status"));
end
function I=file_id(p)
d=dir(p);assert(isscalar(d));I=struct("path",p,"bytes",d.bytes,"datenum",d.datenum);
end
function check_result(R,j,release)
m=R.metadata;assert(string(m.release_id)==release&&string(m.sample_file)==j.sample_file&& ...
 m.frequency_hz==j.frequency_hz&&m.M==j.M&&m.step_pixels==j.step_pixels&&m.cs_guess_m_s==3&& ...
 ~m.experimental_mask_applied&&string(m.feature_extractor_version)=="v3_circular72_stable_radial");
assert(isequal(size(R.cs_map),size(R.q_map),size(R.valid_mask),[numel(R.z_mm) numel(R.x_mm)]));
end
