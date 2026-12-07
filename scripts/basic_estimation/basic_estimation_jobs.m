function J=basic_estimation_jobs(C)
%BASIC_ESTIMATION_JOBS Shared job inventory; preserve adaptive paths exactly.
assert(isfolder(C.experiment_root),"Experiment root not found.");
assert(isvarname(char(replace(C.processed_run,"-","_")))&&isvarname(char(replace(C.estimation_run,"-","_"))),"Use simple named runs.");
validateattributes(C.M_values,{'numeric'},{'vector','nonempty','finite','positive'});
validateattributes(C.step_pixels,{'numeric'},{'scalar','integer','positive'});
processed=fullfile(C.experiment_root,"processed",C.processed_run);
assert(isfolder(processed),"Processed run missing.");
freq=C.frequencies;
if ischar(freq)||isstring(freq)
    assert(isequal(string(freq),"all"));d=dir(fullfile(processed,"*Hz"));d=d([d.isdir]);freq=[];
    for k=1:numel(d)
        t=regexp(d(k).name,'^([0-9]+(?:\.[0-9]+)?)Hz$','tokens','once');
        if ~isempty(t),freq(end+1)=str2double(t{1});end %#ok<AGROW>
    end
end
validateattributes(freq,{'numeric'},{'vector','nonempty','finite','positive'});
J=table();
root=fullfile(C.experiment_root,"estimates",C.estimation_run);
for hz=unique(freq(:)',"stable")
    for M=unique(C.M_values(:)',"stable")
        input=fullfile(processed,sprintf("%gHz",hz));
        for estimator=["adaptive_req","req_directional","req_diffuse","aia"]
            switch estimator
                case "adaptive_req"
                    base=fullfile(root,"REQ-ML","adaptive_req_full21_unified_pilot_t160_leaf2_v1");file="reqml_result.mat";
                case "req_directional"
                    base=fullfile(root,"REQ","directional");file="result.mat";
                case "req_diffuse"
                    base=fullfile(root,"REQ","diffuse");file="result.mat";
                case "aia"
                    base=fullfile(root,"AIA","aia_xz_boxcar_v1");file="result.mat";
            end
            out=fullfile(base,sprintf("%gHz",hz),"M"+string(M),"step"+string(C.step_pixels));
            J=[J;table(estimator,hz,M,C.step_pixels,fullfile(input,"wavefield_sample.mat"), ...
                fullfile(input,"processing_manifest.json"),fullfile(processed,"run_config.json"), ...
                out,fullfile(out,file),fullfile(out,"quality_mask_target85_v1.mat"), ...
                'VariableNames',["estimator","frequency_hz","M","step_pixels","sample_file","manifest_file","config_file","output_dir","estimate_file","mask_file"])]; %#ok<AGROW>
        end
    end
end
end
