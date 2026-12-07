function [zone,d]=basic_signal_quality_radial_zones(x,z,center,radii,bounds)
%BASIC_SIGNAL_QUALITY_RADIAL_ZONES Classify patch centers, not patch purity.
% Fixed physical radii (mm), independent of frequency, M, SNR and risk.
% Inclusion: r <= inner. Interface: inner < r < outer.
% Background: r >= outer. Optional rectangular FOV exclusion.
arguments
    x double
    z double
    center (1,2) double {mustBeFinite}
    radii (1,2) double {mustBeFinite,mustBePositive}
    bounds (1,4) double = [-Inf Inf -Inf Inf]
end
assert(isequal(size(x),size(z))&&all(isfinite(x),"all")&&all(isfinite(z),"all"));
assert(radii(1)<radii(2),"Inner radius must be smaller than outer radius.");
assert(~any(isnan(bounds))&&bounds(1)<bounds(2)&&bounds(3)<bounds(4),"Invalid analysis bounds.");
d=hypot(x-center(1),z-center(2));
zone=repmat("interface",size(x));zone(d<=radii(1))="inclusion";
zone(d>=radii(2))="background";
zone(x<bounds(1)|x>bounds(2)|z<bounds(3)|z>bounds(4))="outside";
end
