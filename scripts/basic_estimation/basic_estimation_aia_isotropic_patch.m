function [Piso,d]=basic_estimation_aia_isotropic_patch(P,dx,dz)
%BASIC_ESTIMATION_AIA_ISOTROPIC_PATCH Center-preserving complex interpolation.
% The square physical support is inscribed in the native rectangular patch.
% Use the finer native sampling interval, so no axis is downsampled.
% Interpolation does not create new independent spatial information.
arguments
    P (:,:) double
    dx (1,1) double {mustBePositive,mustBeFinite}
    dz (1,1) double {mustBePositive,mustBeFinite}
end
w=size(P,1);assert(w==size(P,2)&&w>=3&&mod(w,2)==1&&all(isfinite(P),"all"));
if abs(dx-dz)<=1e-9*max(dx,dz)
    Piso=P;d=dx;return
end
d=min(dx,dz);h=(w-1)/2;
x=(-h:h)*dx;z=(-h:h)*dz;t=(-h:h)*d;
[Xq,Zq]=meshgrid(t,t);
% Interpolate real and imaginary parts, not magnitude or wrapped phase.
Piso=complex(interp2(x,z,real(P),Xq,Zq,"linear"), ...
    interp2(x,z,imag(P),Xq,Zq,"linear"));
assert(all(isfinite(Piso),"all"),"AIA interpolation outside native support.");
end
