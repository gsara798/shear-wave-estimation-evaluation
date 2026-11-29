function C=unified_experimental_config(o)
% Shared read-only inventory. Keep original V1 results and EWP fields.
arguments
 o.DataRoot (1,1) string = ""
 o.ReqMLCodeRoot (1,1) string = ""
 o.ModelFile (1,1) string = ""
 o.SelectedCaseIDs (1,:) string = strings(1,0)
 o.FrequenciesHz (1,:) double = [300 400 500 600]
 o.MValues (1,:) double = 2
 o.StepPixels (1,1) double {mustBePositive,mustBeInteger} = 3
end
here=string(fileparts(mfilename("fullpath")));evalRoot=string(fileparts(fileparts(here)));
local=string(fileparts(evalRoot));data=o.DataRoot;code=o.ReqMLCodeRoot;model=o.ModelFile;
if data=="",data=fullfile(local,"experimental-data-reorganized");end
if code=="",code=fullfile(local,"req-ml-face-normal");end
if model==""
 model=fullfile(local,"req-ml","dataset","adaptive_req_unified","outputs","campaign_v1", ...
 "training_regressor_v2","pilot_t160_leaf2_v1","model_bundle.mat");
end
assert(~isempty(o.FrequenciesHz)&&all(ismember(o.FrequenciesHz,[300 400 500 600]))&&numel(unique(o.FrequenciesHz))==numel(o.FrequenciesHz));
assert(~isempty(o.MValues)&&all(ismember(o.MValues,[1 2 3]))&&numel(unique(o.MValues))==numel(o.MValues));
ids=["2026Feb27_homo_10perc_sp","2026Feb27_homo_10perc_rswe","2026Feb27_homo_5perc_sp", ...
 "2026Feb27_homo_5perc_rswe","2026Feb27_dl_sp","2026Feb27_dl_rswe","2026Feb19_inc_sp","2026Feb19_inc_rswe"];
dates=[repmat("2026-02-27",1,6),repmat("2026-02-19",1,2)];
chosen=o.SelectedCaseIDs;if isempty(chosen),chosen=ids;end
assert(all(ismember(chosen,ids))&&numel(unique(chosen))==numel(chosen));
processed="adaptive_req_final_unfiltered_v1";study="adaptive_req_unified_experimental_v1";
label="adaptive_req_full21_unified_pilot_t160_leaf2_v1";
J=table();
for i=find(ismember(ids,chosen))
 root=fullfile(data,dates(i),ids(i));
 for hz=o.FrequenciesHz
  input=fullfile(root,"processed",processed,string(hz)+"Hz");
  sample=fullfile(input,"wavefield_sample.mat");manifest=fullfile(input,"processing_manifest.json");
  config=fullfile(fileparts(input),"run_config.json");
  for m=o.MValues
   tail=fullfile(string(hz)+"Hz","M"+string(m),"step"+string(o.StepPixels),"reqml_result.mat");
   v1=fullfile(root,"estimates","adaptive_req_final_experimental_v1","REQ-ML","adaptive_req_full21_unfiltered_v1",tail);
   unified=fullfile(root,"estimates",study,"REQ-ML",label,tail);
   J=[J;table(ids(i),hz,m,o.StepPixels,sample,manifest,config,v1,unified, ...
    isfile(sample)&&isfile(manifest)&&isfile(config),isfile(v1),isfile(unified), ...
    'VariableNames',["case_id","frequency_hz","M","step_pixels","sample_file","manifest_file","config_file", ...
    "v1_file","unified_file","sample_ready","v1_ready","unified_ready"])];
  end
 end
end
C=struct("Jobs",J,"data_root",data,"code_root",code,"model_file",model,"model_ready",isfile(model), ...
 "study_id",study,"processed_run",processed,"model_label",label,"output_directory",fullfile(data,"analysis",study), ...
 "old_study",fullfile(evalRoot,"studies","adaptive_req_final_experimental"),"eval_root",evalRoot);
end
