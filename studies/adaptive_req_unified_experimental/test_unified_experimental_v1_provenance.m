function tests=test_unified_experimental_v1_provenance
tests=functiontests(localfunctions);
end
function testHistoricalModelBundle(t)
[m,I,j,g]=fixture(); %#ok<ASGLU>
m=rmfield(m,"predictor_names"); % exact pre-ReleaseBundle schema
validate_unified_experimental_v1(m,I,j);
verifyFalse(t,isfield(m,"release_id"));
verifyFalse(t,isfield(m,"predictor_names"));
end
function testNewReleaseBundle(t)
[m,I,j,g]=fixture(); %#ok<ASGLU>
m.release_id="adaptive_req_full21_v1";m.model_resolution="published_release";
validate_unified_experimental_v1(m,I,j);
verifyTrue(t,isfield(m,"release_id"));
end
function testWrongModelRejected(t)
[m,I,j,g]=fixture(); %#ok<ASGLU>
m.model_provenance_id="another_model";
rejected=false;try,validate_unified_experimental_v1(m,I,j);catch,rejected=true;end
verifyTrue(t,rejected);
end
function testMaskedResultRejected(t)
[m,I,j,g]=fixture(); %#ok<ASGLU>
m.experimental_mask_applied=true;
rejected=false;try,validate_unified_experimental_v1(m,I,j);catch,rejected=true;end
verifyTrue(t,rejected);
end
function [m,identity,j,guard]=fixture()
folder=string(tempname);mkdir(folder);guard=onCleanup(@()rmdir(folder,"s"));
paths=fullfile(folder,["wavefield_sample.mat","run_config.json","processing_manifest.json"]);
for k=1:numel(paths),fid=fopen(paths(k),"w");assert(fid>=0);fprintf(fid,"test");fclose(fid);end
j=struct("case_id","test_case","frequency_hz",500,"M",2,"step_pixels",3, ...
 "sample_file",paths(1),"config_file",paths(2),"manifest_file",paths(3));
model=fullfile(folder,"models","adaptive_req_full21_v1","req_model.mat");
m=struct("model_provenance_id","adaptive_req_full21_unfiltered_final_v1", ...
 "model_file",model,"predictor_names",compose("p%d",1:21), ...
 "model_resolution","adaptive_req_full21_v1_release", ...
 "experimental_case_id",j.case_id,"experimental_arm","adaptive_req_full21_unfiltered_v1", ...
 "experimental_study_id","adaptive_req_final_experimental_v1", ...
 "experimental_processed_run","adaptive_req_final_unfiltered_v1","experimental_mask_applied",false);
I=struct("study_id",m.experimental_study_id,"case_id",j.case_id,"frequency_hz",500, ...
 "M",2,"step_pixels",3,"processed_run",m.experimental_processed_run, ...
 "model_label",m.experimental_arm,"filter_arm","unfiltered", ...
 "sample",file_id(paths(1)),"processing_config",file_id(paths(2)),"processing_manifest",file_id(paths(3)), ...
 "release",{{struct("path",model,"bytes",1,"datenum",1)}});
identity=string(jsonencode(I));m.experimental_inference_identity=identity;
end
function I=file_id(p)
d=dir(p);I=struct("path",p,"bytes",d.bytes,"datenum",d.datenum);
end
