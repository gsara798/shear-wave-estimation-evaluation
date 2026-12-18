function [R,id]=basic_estimation_read_result(j,C)
%BASIC_ESTIMATION_READ_RESULT Validate saved input identity and map geometry.
L=load(j.estimate_file,"result","identity");R=L.result;id=L.identity;
input=basic_estimation_input_id(j,C);
for f=string(fieldnames(input))'
    assert(isfield(id,f)&&isequaln(id.(f),input.(f)),"Saved inference identity changed; select a new estimationRun.");
end
if j.estimator=="adaptive_req"
    assert(id.version=="basic_release_inference_v1"&&R.metadata.release_id=="adaptive_req_v1"&& ...
        R.metadata.model_provenance_id=="adaptive_req_full21_unified_pilot_t160_leaf2_v1");
else
    assert(id.version=="basic_baseline_inference_v1"&&id.estimator==j.estimator);
    if j.estimator=="aia"
        assert(R.metadata.version=="aia_xz_boxcar_v1"&&R.metadata.num_angles==180);
        if isfield(R.metadata,"isotropization")
            A=R.metadata.isotropization;
            assert(isfield(id,"aia_isotropization")&&id.aia_isotropization=="native_center_linear_v1"&& ...
                A.policy==id.aia_isotropization&&A.applied&&A.center_grid=="native"&& ...
                A.isotropic_spacing_m==min(A.native_dx_m,A.native_dz_m)&& ...
                R.metadata.dx_m==A.isotropic_spacing_m&&R.metadata.dz_m==A.isotropic_spacing_m, ...
                "Saved AIA isotropization metadata mismatch.");
        else
            assert(~isfield(id,"aia_isotropization"),"Missing AIA isotropization metadata.");
        end
    else
        registry=basic_estimation_estimators();
        field=registry.field_type(registry.name==j.estimator);
        assert(isscalar(field)&&field~=""&&R.metadata.field_type==field&& ...
            R.metadata.quantile_source=="discrete_theory"&& ...
            isfinite(R.metadata.fixed_quantile)&&R.metadata.fixed_quantile>=0&&R.metadata.fixed_quantile<=1, ...
            "Saved fixed REQ metadata mismatch.");
    end
end
m=R.metadata;
assert(m.frequency_hz==j.frequency_hz&&m.M==j.M&&m.step_pixels==j.step_pixels&& ...
    m.cs_guess_m_s==3&&string(m.sample_file)==j.sample_file&&~m.input_has_truth,"Result metadata mismatch.");
assert(isequal(size(R.cs_map),size(R.valid_mask),[numel(R.z_mm),numel(R.x_mm)])&& ...
    all(isfinite(R.x_mm))&&all(isfinite(R.z_mm))&&all(diff(R.x_mm)>0)&&all(diff(R.z_mm)>0), ...
    "Invalid map geometry.");
assert(all(~R.valid_mask|isfinite(R.cs_map)&R.cs_map>0,"all"),"Invalid valid-mask values.");
end
