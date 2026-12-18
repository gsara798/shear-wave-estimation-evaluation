function [status,R,reuse]=basic_estimation_baseline(j,C,sourceTree,reuse)
%BASIC_ESTIMATION_BASELINE Run one truth-free baseline and save compact maps.
% reuse is a full in-memory REQ result from the same frequency/M/step only.
id=basic_estimation_input_id(j,C);
id.version="basic_baseline_inference_v1";id.estimator=j.estimator;id.source_tree=sourceTree;
if j.estimator~="aia"
    id.fixed_theory_contract=basic_estimation_fixed_theory_contract();
    assert(reqml.theory.fixedQuantileContract()==id.fixed_theory_contract, ...
        "Update the REQ-ML source to the matched theoretical calibration.");
end
if isfile(j.estimate_file)
    assert(C.resume,"Estimate exists; select a new estimationRun.");
    [R,old]=basic_estimation_read_result(j,C);
    if j.estimator=="aia"&&isfield(R.metadata,"isotropization")
        id.aia_isotropization="native_center_linear_v1";
    end
    assert(isequaln(old,id),"Saved baseline identity changed; select a new estimationRun.");
    status="reused";return
end
switch j.estimator
    case "aia"
        R=basic_estimation_predict_aia(j.sample_file,j.M,j.step_pixels,C.use_parallel);
        if isfield(R.metadata,"isotropization")
            id.aia_isotropization="native_center_linear_v1";
        end
        % Keep fit diagnostics, not spectra (AIA has none).
    otherwise
        registry=basic_estimation_estimators();
        field=registry.field_type(registry.name==j.estimator);
        assert(isscalar(field)&&field~="","Unknown fixed REQ estimator.");
        if isempty(fieldnames(reuse))
            R=reqml.predictFixedSWS(j.sample_file,FieldType=field,M=j.M,StepPixels=j.step_pixels,UseParallel=C.use_parallel,Verbose=true);
        else
            try
                R=reqml.predictFixedSWS(j.sample_file,FieldType=field,M=j.M,StepPixels=j.step_pixels,ReuseFrom=reuse,UseParallel=C.use_parallel,Verbose=true);
            catch err
                if ~strcmp(err.identifier,"reqml:InvalidMappingReuse"),rethrow(err);end
                fprintf("  Mapping contract changed; extracting once for this geometry.\n");
                R=reqml.predictFixedSWS(j.sample_file,FieldType=field,M=j.M,StepPixels=j.step_pixels,UseParallel=C.use_parallel,Verbose=true);
            end
        end
        assert(R.metadata.fixed_theory_contract==id.fixed_theory_contract);
        reuse=R; % Only one full mapping in memory; never save a duplicate.
        R=rmfield(R,intersect(fieldnames(R),{'patch_examples','patch_predictions'}));
end
assert(R.metadata.M==j.M&&R.metadata.step_pixels==j.step_pixels&& ...
    R.metadata.frequency_hz==j.frequency_hz&&~R.metadata.input_has_truth);
assert(isequal(size(R.cs_map),size(R.valid_mask),[numel(R.z_mm),numel(R.x_mm)])&& ...
    all(~R.valid_mask|isfinite(R.cs_map)&R.cs_map>0,"all"),"Invalid baseline map.");
if j.estimator=="aia"&&~any(R.valid_mask,"all")
    error("All AIA fits invalid. First diagnostic: %s",R.patch_predictions.status(1));
end
current=basic_estimation_input_id(j,C);
for f=string(fieldnames(current))'
    assert(isequaln(id.(f),current.(f)),"Input changed during estimation.");
end
folder=j.output_dir;if ~isfolder(folder),mkdir(folder);end
tmp=string(tempname(char(folder)))+".mat";guard=onCleanup(@()cleanup(tmp)); %#ok<NASGU>
result=R;identity=id; %#ok<NASGU>
save(tmp,"result","identity","-v7.3");
assert(~isfile(j.estimate_file),"Refusing to overwrite result.");
[ok,msg]=movefile(tmp,j.estimate_file);assert(ok,"%s",msg);
status="completed";
end
function cleanup(p)
if isfile(p),delete(p);end
end
