function R=basic_estimation_predict_aia(sampleFile,M,step,useParallel)
%BASIC_ESTIMATION_PREDICT_AIA Native-grid AIA with an anisotropy fallback.
% The published isotropic path is unchanged. On anisotropic input, use
% the same native REQ centers/window pixel count, interpolate each complex
% patch onto its inscribed physical square, then use the published AIA
% correlation and fitting kernels. No output SWS interpolation.
identity=reqml.internal.sampleIdentity(sampleFile);
data=reqml.io.load_wavefield_sample(sampleFile);
dx=data.dx_m;dz=data.dz_m;f=data.frequency_hz;
if abs(dx-dz)<=1e-9*max(dx,dz)
    clear data
    R=reqml.predictAiaSWS(sampleFile,M=M,StepPixels=step,UseParallel=useParallel,NumAngles=180);
    return
end
assert(~data.has_truth,"Experimental AIA expects a truth-free sample.");
assert(exist("fit","file")~=0&&exist("fittype","file")~=0&&license("test","Curve_Fitting_Toolbox"), ...
    "Curve Fitting Toolbox is required for AIA.");
G=reqml.quantile.computePatchGeometry(f,dx,dz,M=M,CsGuessMPerS=3);
w=G.patch_width_px;h=(w-1)/2;U=double(data.wavefield_zx);
[nz,nx]=size(U);
cx=(h+1):step:(nx-h);cz=(h+1):step:(nz-h);
assert(~isempty(cx)&&~isempty(cz),"No complete native AIA windows.");
centers=[repmat(cx(:),numel(cz),1),repelem(cz(:),numel(cx),1)];
n=size(centers,1);k=nan(n,1);info=cell(n,1);k0=2*pi*f/3;d=min(dx,dz);
fprintf("  AIA isotropic fallback: dx=%.6g mm, dz=%.6g mm -> %.6g mm | %d native centers\n", ...
    1000*dx,1000*dz,1000*d,n);
if useParallel
    parfor i=1:n
        [k(i),info{i}]=onePatch(U,centers(i,:),h,dx,dz,k0);
    end
else
    for i=1:n
        [k(i),info{i}]=onePatch(U,centers(i,:),h,dx,dz,k0);
    end
end
D=struct2table(vertcat(info{:}));cs=2*pi*f./k;
valid=isfinite(k)&k>0&isfinite(cs)&cs>0;cs(~valid)=NaN;k(~valid)=NaN;
[~,~,ix]=unique(centers(:,1));[~,~,iz]=unique(centers(:,2));
shape=[numel(cz),numel(cx)];idx=sub2ind(shape,iz,ix);
csMap=nan(shape);kMap=nan(shape);validMap=false(shape);
csMap(idx)=cs;kMap(idx)=k;validMap(idx)=valid;
x_mm=reshape(1000*data.axes.x_m(cx),1,[]);z_mm=reshape(1000*data.axes.z_m(cz),[],1);
patches=table(centers(:,1),centers(:,2),ix,iz,cs,k,valid, ...
    'VariableNames',["cx","cz","map_ix","map_iz","cs_pred_m_s","k_pred_rad_m","sws_valid"]);
patches=[patches D];
resampling=struct("policy","native_center_linear_v1","applied",true,"native_dx_m",dx, ...
    "native_dz_m",dz,"isotropic_spacing_m",d,"native_window_span_m",[(w-1)*dx (w-1)*dz], ...
    "isotropic_window_span_m",(w-1)*d,"center_grid","native","method","linear_complex_components");
meta=struct("estimator","aia","version","aia_xz_boxcar_v1","sample_file",string(sampleFile), ...
    "sample_identity",identity,"sample_schema_version",data.sample_schema_version, ...
    "sample_provenance",data.provenance,"M",M,"step_pixels",step, ...
    "patch_width_pixels",w,"cs_guess_m_s",3,"frequency_hz",f, ...
    "dx_m",d,"dz_m",d,"window","square_boxcar", ...
    "correlation","linear_fft_overlap_corrected","angular_method","bilinear_radial_sampling", ...
    "num_angles",180,"smooth_sigma",0,"fit_lower_k_rad_m",50, ...
    "fit_exclude_nonzero_lag_profile_ge_one",true,"fit_require_convergence",true, ...
    "use_parallel",useParallel,"require_truth",false,"input_has_truth",data.has_truth, ...
    "patch_count",n,"valid_patch_count",nnz(valid),"isotropization",resampling);
assert(isequaln(identity,reqml.internal.sampleIdentity(sampleFile)),"Sample changed during AIA inference.");
R=struct("cs_map",csMap,"k_map",kMap,"valid_mask",validMap,"x_mm",x_mm,"z_mm",z_mm, ...
    "patch_predictions",patches,"metadata",meta);
end
function [k,diag]=onePatch(U,center,h,dx,dz,k0)
cx=center(1);cz=center(2);
P=U(cz-h:cz+h,cx-h:cx+h);
[P,d]=basic_estimation_aia_isotropic_patch(P,dx,dz);
[lag,profile]=reqml.baselines.aiaRadialCorrelation(P,180);
if all(P==P(1),"all"),profile(:)=NaN;end
[k,diag]=reqml.baselines.fitAiaProfile(lag*d,profile,k0);
end
