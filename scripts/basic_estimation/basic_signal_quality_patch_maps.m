function P=basic_signal_quality_patch_maps(Q,x,z,hx,hz)
%BASIC_SIGNAL_QUALITY_PATCH_MAPS Pool native powers in a fixed physical box.
% x,z,hx,hz in meters. Common nominal REQ support, independent of method.
% No smoothing/interpolation of dB or SWS. Invalid native traces are excluded.
arguments
    Q (1,1) struct
    x (1,:) double
    z (:,1) double
    hx (1,1) double {mustBeNonnegative}
    hz (1,1) double {mustBeNonnegative}
end
xx=double(Q.x_m(:)');zz=double(Q.z_m(:));
assert(all(diff(xx)>0)&&all(diff(zz)>0)&&all(isfinite(xx))&&all(isfinite(zz)));
assert(all(diff(x)>0)&&all(diff(z)>0));
shape=[numel(zz),numel(xx)];
for f=["signal_power_m2","residual_power_m2","amplitude_m","complex_mean_power_m2","complex_variability_m2","fit_valid","repeatability_valid"]
    assert(isequal(size(Q.(f)),shape),"Native quality map shape mismatch.");
end
tol=1e-10;assert(min(x)-hx>=xx(1)-tol&&max(x)+hx<=xx(end)+tol&& ...
    min(z)-hz>=zz(1)-tol&&max(z)+hz<=zz(end)+tol,"Patch support exceeds native quality field.");
% Bounds on actual native sample centers. Indexing never extrapolates.
xl=zeros(size(x));xr=xl;zl=zeros(size(z));zr=zl;
for k=1:numel(x),xl(k)=find(xx>=x(k)-hx-tol,1,"first");xr(k)=find(xx<=x(k)+hx+tol,1,"last");end
for k=1:numel(z),zl(k)=find(zz>=z(k)-hz-tol,1,"first");zr(k)=find(zz<=z(k)+hz+tol,1,"last");end
assert(all(xr>=xl)&&all(zr>=zl),"Empty native patch.");
[LX,LZ]=meshgrid(xl,zl);[RX,RZ]=meshgrid(xr,zr);
n=(RX-LX+1).*(RZ-LZ+1);
v=logical(Q.fit_valid)&isfinite(Q.signal_power_m2)&isfinite(Q.residual_power_m2)& ...
    Q.signal_power_m2>=0&Q.residual_power_m2>=0&isfinite(Q.amplitude_m);
rv=logical(Q.repeatability_valid)&isfinite(Q.complex_mean_power_m2)&isfinite(Q.complex_variability_m2)& ...
    Q.complex_mean_power_m2>=0&Q.complex_variability_m2>=0;
nv=pool(double(v));nr=pool(double(rv));
P=struct("n_native",n,"n_fit_valid",nv,"n_repeatability_valid",nr, ...
    "fit_valid_pct",100*nv./n,"repeatability_valid_pct",100*nr./n);
P.signal_power_m2=average(Q.signal_power_m2,v,nv);
P.residual_power_m2=average(Q.residual_power_m2,v,nv);
P.amplitude_rms_m=sqrt(average(Q.amplitude_m.^2,v,nv));
P.residual_rms_m=sqrt(P.residual_power_m2);
P.harmonic_snr_db=10*log10(P.signal_power_m2./P.residual_power_m2);
P.complex_mean_power_m2=average(Q.complex_mean_power_m2,rv,nr);
P.complex_variability_m2=average(Q.complex_variability_m2,rv,nr);
P.complex_repeatability_db=10*log10(P.complex_mean_power_m2./P.complex_variability_m2);
    function s=pool(a)
        A=zeros(shape+1);A(2:end,2:end)=cumsum(cumsum(double(a),1),2);
        sz=size(A);s=A(sub2ind(sz,RZ+1,RX+1))-A(sub2ind(sz,LZ,RX+1))- ...
            A(sub2ind(sz,RZ+1,LX))+A(sub2ind(sz,LZ,LX));
        % All input quantities are nonnegative; remove cancellation roundoff.
        s=max(s,0);
    end
    function a=average(a,keep,count)
        a(~keep)=0;a=pool(a)./count;a(count==0)=NaN;
    end
end
