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
R=basic_estimation_estimators();R=sortrows(R(R.inference,:),"execution_order");
root=fullfile(C.experiment_root,"estimates",C.estimation_run);
for hz=unique(freq(:)',"stable")
    for M=unique(C.M_values(:)',"stable")
        input=fullfile(processed,sprintf("%gHz",hz));
        for e=1:height(R)
            estimator=R.name(e);
            base=fullfile(root,R.relative_directory(e));file=R.file_name(e);
            out=fullfile(base,sprintf("%gHz",hz),"M"+string(M),"step"+string(C.step_pixels));
            J=[J;table(estimator,hz,M,C.step_pixels,fullfile(input,"wavefield_sample.mat"), ...
                fullfile(input,"processing_manifest.json"),fullfile(processed,"run_config.json"), ...
                out,fullfile(out,file),fullfile(out,"quality_mask_target85_v1.mat"), ...
                'VariableNames',["estimator","frequency_hz","M","step_pixels","sample_file","manifest_file","config_file","output_dir","estimate_file","mask_file"])]; %#ok<AGROW>
        end
    end
end
end
