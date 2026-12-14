function [b,x,z,format]=basic_estimation_load_bmode(sampleFile)
%BASIC_ESTIMATION_LOAD_BMODE Load native B-mode with physical axes in mm.
% For lab acquisitions use explicit metadata.map axes. For legacy EWP
% acquisitions use the same raw-IQ grid contract as renderBmodeAcquisition:
% native IQ dimensions + dinf spacing + legacy zero origin. Processed
% wavefield axes retain original physical coordinates after Loupas/resampling.
% Never load the large IQ movie, infer a grid from the SWS image, or stretch B-mode.
S=load(sampleFile,"wavefield_sample");w=S.wavefield_sample;
% Derived spatial crops keep the original raw acquisition metadata intact.
% Read the original native B-mode, then apply the recorded crop/translation.
if isfield(w.provenance,"spatial_crop")
    p=w.provenance.spatial_crop;
    assert(string(p.version)=="dact_spatial_crop_v1","Unknown crop contract.");
    parent=string(p.parent_sample.path);
    assert(parent~=string(sampleFile)&&isequaln(p.parent_sample,basic_estimation_file_id(parent)), ...
        "Original wavefield identity changed.");
    [b,x,z,format]=basic_estimation_load_bmode(parent);
    x=x+p.shift_mm(1);z=z+p.shift_mm(2);
    e=p.display_extent_mm;tol=1e-7;
    ix=x>=e(1)-tol&x<=e(2)+tol;iz=z>=e(3)-tol&z<=e(4)+tol;
    b=b(iz,ix);x=x(ix);z=z(iz);
    assert(numel(x)>1&&numel(z)>1&&max(b(:))>0,"Empty derived B-mode.");
    return
end
a=w.acquisition;
assert(isfield(a,"bmode_available")&&a.bmode_available&& ...
    isfield(a,"bmode_variable")&&strlength(string(a.bmode_variable))>0, ...
    "No B-mode recorded in processed sample.");
assert(isfield(a,"acquisition_format"),"Acquisition format is not recorded.");
format=string(a.acquisition_format);
source=string(w.provenance.source_file);name=string(a.bmode_variable);
assert(isfile(source),"Raw acquisition unavailable: %s",source);
assert(isscalar(name)&&isvarname(char(name)),"Invalid recorded B-mode variable.");
switch format
    case "verasonics_lab"
        V=load(source,char(name),"metadata");
        assert(isfield(V,"metadata")&&isfield(V.metadata,"map")&& ...
            isfield(V.metadata.map,"bmodeXmm")&&isfield(V.metadata.map,"bmodeZmm"), ...
            "Lab B-mode physical axes are missing.");
        x=double(V.metadata.map.bmodeXmm(:)');z=double(V.metadata.map.bmodeZmm(:));
    case "verasonics_legacy"
        V=load(source,char(name),"dinf");
        assert(isfield(V,"dinf")&&isfield(V.dinf,"dx")&&isfield(V.dinf,"dz"), ...
            "Legacy dinf.dx/dz are missing.");
        assert(isfield(V,char(name)),"Recorded B-mode variable is absent.");
        dx=double(V.dinf.dx);dz=double(V.dinf.dz);
        validateattributes(dx,{'double'},{'scalar','finite','positive'});
        validateattributes(dz,{'double'},{'scalar','finite','positive'});
        % EWP legacy loader defines the raw grid origin as (0,0) m.
        % Require consistency with any explicit origins in the sample.
        for key=["x_origin_m","z_origin_m"]
            if isfield(a,key)
                assert(isscalar(a.(key))&&a.(key)==0,"Unexpected legacy IQ origin.");
            end
        end
        assert(isfield(a,"iq_variables")&&~isempty(a.iq_variables), ...
            "Recorded legacy IQ variable names are missing.");
        [nz,nx]=size(V.(char(name)));
        iqNames=string(a.iq_variables(:));
        for k=1:numel(iqNames)
            q=whos("-file",source,char(iqNames(k)));
            assert(isscalar(q)&&numel(q.size)>=3&&isequal(q.size(1:2),[nz nx]), ...
                "Legacy B-mode and native IQ dimensions differ (%s). Physical axes cannot be verified.",iqNames(k));
        end
        x=(0:nx-1)*dx*1e3;z=((0:nz-1)*dz*1e3)';
        % A processed field may be cropped/decimated but must remain
        % inside the original native B-mode coordinates.
        assert(isfield(w,"coordinates"),"Processed physical coordinates missing.");
        xx=double(w.coordinates.x_m(:))*1e3;zz=double(w.coordinates.z_m(:))*1e3;
        tol=1e-6*max([1;abs(x(:));abs(z(:))]);
        assert(~isempty(xx)&&~isempty(zz)&&all(isfinite(xx))&&all(isfinite(zz))&& ...
            all(diff(xx)>0)&&all(diff(zz)>0)&& ...
            min(xx)>=x(1)-tol&&max(xx)<=x(end)+tol&& ...
            min(zz)>=z(1)-tol&&max(zz)<=z(end)+tol, ...
            "Processed field coordinates fall outside legacy native IQ grid.");
    otherwise
        error("Unsupported acquisition format: %s",format);
end
assert(isfield(V,char(name)),"Recorded B-mode variable is absent.");
B=V.(char(name));
assert(isnumeric(B)&&ismatrix(B)&&~isempty(B),"B-mode is not a numeric 2-D image.");
b=abs(double(B));
assert(isequal(size(b),[numel(z),numel(x)])&&numel(x)>1&&numel(z)>1&& ...
    all(isfinite(x))&&all(isfinite(z))&&all(diff(x)>0)&&all(diff(z)>0)&& ...
    all(isfinite(b(:)))&&max(b(:))>0,"Invalid B-mode image or physical axes.");
end
