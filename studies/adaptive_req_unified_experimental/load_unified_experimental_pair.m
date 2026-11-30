function D=load_unified_experimental_pair(j)
% Paired saved estimates, never require identical historical features.
L=load(j.v1_file,"result","inference_identity");V=L.result;
assert(isfield(L,"inference_identity"),"Historical V1 lacks stage-02 inference identity.");
validate_unified_experimental_v1(V.metadata,L.inference_identity,j);
L=load(j.unified_file,"result","inference_identity");U=L.result;
I=jsondecode(L.inference_identity);
assert(string(I.version)=="unified_experimental_inference_v1"&&string(I.case_id)==j.case_id);
for k=["sample","config","manifest"]
 s=I.(k);d=dir(string(s.path));assert(isscalar(d)&&d.bytes==s.bytes&&d.datenum==s.datenum,"Input changed since inference.");
end
assert(string(I.sample.path)==j.sample_file);
R={V,U};
for k=1:2
 a=R{k};m=a.metadata;
 assert(string(m.sample_file)==j.sample_file&&m.frequency_hz==j.frequency_hz&&m.M==j.M&&m.step_pixels==j.step_pixels&&m.cs_guess_m_s==3);
 if isfield(m,"experimental_mask_applied"),assert(~m.experimental_mask_applied);end
 assert(isequal(size(a.cs_map),size(a.q_map),size(a.valid_mask),[numel(a.z_mm) numel(a.x_mm)]));
end
assert(string(U.metadata.release_id)=="adaptive_req_full21_unified_pilot_t160_leaf2_v1_development");
assert(string(U.metadata.feature_extractor_version)=="v3_circular72_stable_radial");
assert(isequaln(V.x_mm,U.x_mm)&&isequaln(V.z_mm,U.z_mm)&&V.metadata.patch_width_pixels==U.metadata.patch_width_pixels);
cols=["cx","cz","map_ix","map_iz"];
a=sortrows(double(table2array(V.patch_examples(:,cellstr(cols)))),[4 3]);b=sortrows(double(table2array(U.patch_examples(:,cellstr(cols)))),[4 3]);
assert(isequal(a,b)&&size(unique(a(:,3:4),"rows"),1)==size(a,1),"Patch centers differ.");
x=double(V.x_mm(:)');z=double(V.z_mm(:));assert(all(diff(x)>0)&&all(diff(z)>0));
cs=cat(3,double(V.cs_map),double(U.cs_map));q=cat(3,double(V.q_map),double(U.q_map));
valid=cat(3,logical(V.valid_mask),logical(U.valid_mask))&isfinite(cs)&cs>0;
common=all(valid,3);commonQ=common&all(isfinite(q),3);
spec=adaptive_req_final_case_rois(j.case_id);
D=struct("x",x,"z",z,"cs",cs,"q",q,"valid",valid,"common",common,"commonQ",commonQ,"spec",spec,"v1",V,"unified",U);
end
