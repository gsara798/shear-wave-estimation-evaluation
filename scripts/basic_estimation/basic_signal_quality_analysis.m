function S=basic_signal_quality_analysis(C)
%BASIC_SIGNAL_QUALITY_ANALYSIS Match sidecar powers to saved SWS patch grids.
% No model loading, mask scoring, or input changes.
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(C.code_root,"src"),"-begin");
J=basic_estimation_jobs(C);J=J(ismember(J.estimator,C.estimators),:);
root=fullfile(C.experiment_root,"analysis",C.estimation_run,"signal_quality", ...
    string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));mkdir(root);
names=string(C.roi_names(:));bounds=double(C.roi_bounds_mm);
assert(size(bounds,1)==numel(names)&&size(bounds,2)==4&&all(isfinite(bounds),"all")&& ...
    all(bounds(:,2)>bounds(:,1)&bounds(:,4)>bounds(:,3))&&numel(unique(names))==numel(names)&& ...
    ~any(names=="full_fov"),"Invalid ROI definitions.");
names=[names;"full_fov"];bounds=[bounds; -Inf Inf -Inf Inf];
% Explicit geometry only; no inference from SWS, risk, or ROI bounds.
o=C.signal_quality;
basic_signal_quality_interface(0,0,1,o.interface_type,o.interface_parameters_mm);
if o.interface_type=="none"
    fprintf("Interface diagnostics skipped: configure signalQualityInterfaceType and signalQualityInterfaceParametersMm.\n");
end
signal_quality_settings=o;save(fullfile(root,"signal_quality_settings.mat"),"signal_quality_settings");
parts={};roiParts={};binParts={};nativeParts={};
J.status=repmat("pending",height(J),1);J.message=strings(height(J),1);
lastHz=NaN;Q=[];w=[];P=[];lastM=NaN;lastX=[];lastZ=[];
for i=1:height(J)
    j=J(i,:);
    try
        if j.frequency_hz~=lastHz
            file=fullfile(fileparts(j.sample_file),"signal_quality.mat");
            L=load(file,"signal_quality","identity");candidate=L.signal_quality;
            assert(L.identity.version=="unfiltered_harmonic_ols_v1"&& ...
                isequaln(L.identity.sample,basic_estimation_file_id(j.sample_file))&& ...
                isequaln(L.identity.manifest,basic_estimation_file_id(j.manifest_file))&& ...
                candidate.frequency_hz==j.frequency_hz,"Signal quality sidecar identity mismatch.");
            V=load(j.sample_file,"wavefield_sample");w=V.wavefield_sample;
            assert(string(candidate.source_raw)==string(w.provenance.source_file)&& ...
                isequaln(L.identity.raw,basic_estimation_file_id(candidate.source_raw)), ...
                "Raw acquisition identity changed.");
            Q=candidate;
            nativeParts{end+1}=nativeRois(Q,names,bounds); %#ok<AGROW>
            basic_signal_quality_figures(Q,[],[],C,fullfile(root,sprintf("%gHz",j.frequency_hz),"native"));
            lastHz=j.frequency_hz;lastM=NaN;
        end
        V=basic_estimation_view(j,C);
        x=reshape(double(V.x_mm),1,[])*1e-3;z=reshape(double(V.z_mm),[],1)*1e-3;
        % The same nominal REQ box is used even for AIA (including its
        % optional inscribed-window fallback). This is an input-quality
        % diagnostic, not the estimator's exact spatial weighting.
        G=reqml.quantile.computePatchGeometry(j.frequency_hz,w.coordinates.dx_m,w.coordinates.dz_m,M=j.M,CsGuessMPerS=3);
        h=(G.patch_width_px-1)/2;
        if j.M~=lastM||~isequal(x,lastX)||~isequal(z,lastZ)
            P=basic_signal_quality_patch_maps(Q,x,z,h*w.coordinates.dx_m,h*w.coordinates.dz_m);
            lastM=j.M;lastX=x;lastZ=z;
        end
        [X,Z]=meshgrid(V.x_mm,V.z_mm);n=numel(X);
        keep=logical(V.original_valid_mask);retained=nan(size(keep));risk=retained;scoreable=retained;
        if V.has_quality_mask
            retained=double(V.retained_mask);risk=V.risk_score_map;scoreable=double(V.scoreable_mask);
        end
        T=table(repmat(j.estimator,n,1),repmat(j.frequency_hz,n,1),repmat(j.M,n,1), ...
            repmat(j.step_pixels,n,1),X(:),Z(:),V.original_sws_map(:),keep(:),retained(:),risk(:),scoreable(:), ...
            P.n_native(:),P.n_fit_valid(:),P.n_repeatability_valid(:),P.fit_valid_pct(:), ...
            P.signal_power_m2(:),P.residual_power_m2(:),P.harmonic_snr_db(:),1e6*P.amplitude_rms_m(:), ...
            1e6*P.residual_rms_m(:),P.complex_mean_power_m2(:),P.complex_variability_m2(:),P.complex_repeatability_db(:), ...
            'VariableNames',["estimator","frequency_hz","M","step_pixels","x_mm","z_mm","sws_m_s", ...
            "sws_valid","retained","risk","scoreable","n_native","n_fit_valid","n_repeatability_valid","fit_valid_pct", ...
            "signal_power_m2","residual_power_m2","harmonic_snr_db","amplitude_rms_um","residual_rms_um", ...
            "complex_mean_power_m2","complex_variability_m2","complex_repeatability_db"]);
        % Circular Hann's positive support radius (gamma=1 in release).
        % The nominal quality pooling itself remains rectangular.
        F=reqml.config.default_feature_config("M",j.M,"cs_guess",3);
        radius=1e3*F.gamma_win*h*min(w.coordinates.dx_m,w.coordinates.dz_m);
        [distance,crosses]=basic_signal_quality_interface(X,Z,radius,o.interface_type,o.interface_parameters_mm);
        T.interface_signed_distance_mm=distance(:);
        T.interface_abs_distance_mm=abs(distance(:));
        T.nominal_req_support_radius_mm=repmat(radius,n,1);
        T.nominal_req_interface_crosses=crosses(:);
        T.mask_cutoff=nan(n,1);
        if V.has_quality_mask,T.mask_cutoff(:)=V.cutoff;end
        parts{end+1}=T; %#ok<AGROW>
        [A,B]=patchRois(T,names,bounds,V.has_quality_mask);
        roiParts{end+1}=A; %#ok<AGROW>
        if ~isempty(B),binParts{end+1}=B;end %#ok<AGROW>
        % Only one shared quality map set per frequency/M/grid. Add
        % separate retention/risk diagnostics for the adaptive mask.
        if V.has_quality_mask||~isfolder(fullfile(root,sprintf("%gHz",j.frequency_hz),"M"+string(j.M),"step"+string(j.step_pixels)))
            basic_signal_quality_figures(Q,P,V,C,fullfile(root,sprintf("%gHz",j.frequency_hz),"M"+string(j.M),"step"+string(j.step_pixels)));
        end
        J.status(i)="completed";
    catch e
        J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
        fprintf("Signal quality FAILED %s %g Hz: %s\n",j.estimator,j.frequency_hz,e.message);
    end
end
writetable(J,fullfile(root,"summary.csv"));
patchTable=table();
if ~isempty(parts)
    patchTable=vertcat(parts{:});
    writetable(patchTable,fullfile(root,"patch_signal_quality.csv"));
end
if ~isempty(nativeParts),writetable(vertcat(nativeParts{:}),fullfile(root,"native_roi_signal_quality.csv"));end
if ~isempty(roiParts)
    A=vertcat(roiParts{:});writetable(A,fullfile(root,"roi_signal_quality.csv"));
else,A=table();end
if ~isempty(binParts)
    B=vertcat(binParts{:});writetable(B,fullfile(root,"retention_by_snr.csv"));
else,B=table();end
if ~isempty(A),basic_signal_quality_summary_plots(A,B,C,root);end
if ~isempty(patchTable),basic_signal_quality_scatter_plots(patchTable,C,root);end
S=struct("output_directory",root,"Jobs",J,"ROI",A,"RetentionBySNR",B);
fprintf("Signal quality analysis: %s\n",root);
assert(~any(J.status=="failed"),"Some signal quality jobs failed. Inspect summary.csv.");
end
function T=nativeRois(Q,names,bounds)
[X,Z]=meshgrid(Q.x_m*1e3,Q.z_m*1e3);T=table();
for k=1:numel(names)
    b=bounds(k,:);u=X>=b(1)&X<=b(2)&Z>=b(3)&Z<=b(4);
    v=u&Q.fit_valid;r=u&Q.repeatability_valid;
    a=Q.harmonic_snr_db(v);c=Q.complex_repeatability_db(r);
    T=[T;table(Q.frequency_hz,names(k),nnz(u),nnz(v),nnz(r), ...
        pooled(Q.signal_power_m2(v),Q.residual_power_m2(v)),med(a), ...
        1e6*med(Q.amplitude_m(v)),1e6*med(Q.residual_rms_m(v)), ...
        pooled(Q.complex_mean_power_m2(r),Q.complex_variability_m2(r)),med(c), ...
        nnz(isinf(a)),nnz(isinf(c)), ...
        'VariableNames',["frequency_hz","roi","n_native","n_fit_valid","n_repeatability_valid", ...
        "pooled_harmonic_snr_db","median_harmonic_snr_db","median_amplitude_um","median_residual_rms_um", ...
        "pooled_complex_repeatability_db","median_complex_repeatability_db","n_infinite_snr","n_infinite_repeatability"])]; %#ok<AGROW>
end
end
function [A,B]=patchRois(T,names,bounds,hasMask)
A=table();B=table();edges=[-Inf -10 0 5 10 15 20 30 Inf];
for k=1:numel(names)
    b=bounds(k,:);u=T.x_mm>=b(1)&T.x_mm<=b(2)&T.z_mm>=b(3)&T.z_mm<=b(4);
    groups=["all","valid","invalid"];masks={u,u&T.sws_valid,u&~T.sws_valid};
    if hasMask
        groups=[groups,"retained","rejected_valid"];
        masks=[masks,{u&T.retained==1,u&T.sws_valid&T.retained==0}];
    end
    for g=1:numel(groups)
        R=T(masks{g},:);q=R.n_fit_valid>0;r=R.n_repeatability_valid>0;
        a=R.harmonic_snr_db(q);c=R.complex_repeatability_db(r);
        A=[A;table(T.estimator(1),T.frequency_hz(1),T.M(1),T.step_pixels(1),names(k),groups(g), ...
            height(R),nnz(q),nnz(r),med(a),pooled(R.signal_power_m2(q),R.residual_power_m2(q)), ...
            med(R.amplitude_rms_um(q)),med(R.residual_rms_um(q)),med(c), ...
            pooled(R.complex_mean_power_m2(r),R.complex_variability_m2(r)),nnz(isinf(a)),nnz(isinf(c)), ...
            'VariableNames',["estimator","frequency_hz","M","step_pixels","roi","group","n_centers","n_quality", ...
            "n_repeatability","median_harmonic_snr_db","pooled_harmonic_snr_db","median_amplitude_rms_um", ...
            "median_residual_rms_um","median_complex_repeatability_db","pooled_complex_repeatability_db", ...
            "n_infinite_snr","n_infinite_repeatability"])]; %#ok<AGROW>
    end
    if hasMask
        % Retention conditional on an originally valid adaptive estimate.
        % Explicit denominator; nonfinite SNR is not assigned to bins.
        for h=1:numel(edges)-1
            v=u&T.sws_valid&isfinite(T.harmonic_snr_db)&T.harmonic_snr_db>=edges(h)&T.harmonic_snr_db<edges(h+1);
            n=nnz(v);nr=nnz(v&T.retained==1);pct=NaN;if n>0,pct=100*nr/n;end
            B=[B;table(T.frequency_hz(1),T.M(1),T.step_pixels(1),names(k),edges(h),edges(h+1), ...
                n,nr,pct,'VariableNames',["frequency_hz","M","step_pixels","roi","snr_lower_db","snr_upper_db", ...
                "n_original_valid","n_retained","retention_of_original_valid_pct"])]; %#ok<AGROW>
        end
    end
end
end
function y=med(v)
v=v(isfinite(v));y=NaN;if ~isempty(v),y=median(v);end
end
function y=pooled(a,b)
v=isfinite(a)&isfinite(b)&a>=0&b>=0;y=NaN;if any(v),y=10*log10(sum(a(v))/sum(b(v)));end
end
