function [d,crosses]=basic_signal_quality_interface(x,z,radius,type,p)
%BASIC_SIGNAL_QUALITY_INTERFACE Signed distance to independently defined interface.
% All lengths in mm. Circle: [cx cz r], negative inside. Line: [x1 z1 x2 z2],
% signed perpendicular distance, positive to left of directed line in x/z
% coordinates (not screen orientation). Infinite line, not segment.
% crosses=1 if the open nominal circular Hann support intersects interface.
% Tangency at the zero-weight outer boundary is not counted.
arguments
    x double
    z double
    radius (1,1) double {mustBePositive,mustBeFinite}
    type (1,1) string {mustBeMember(type,["none","circle","line"])}
    p double
end
assert(isequal(size(x),size(z))&&all(isfinite(x),"all")&&all(isfinite(z),"all"));
assert(all(isfinite(p),"all"));
switch type
    case "none"
        assert(isempty(p),"Interface parameters require circle or line.");
        d=nan(size(x));crosses=d;return
    case "circle"
        assert(numel(p)==3&&p(3)>0,"Circle requires [cx cz radius] in mm.");
        d=hypot(x-p(1),z-p(2))-p(3);
    case "line"
        assert(numel(p)==4,"Line requires [x1 z1 x2 z2] in mm.");
        dx=p(3)-p(1);dz=p(4)-p(2);L=hypot(dx,dz);
        assert(L>0,"Line points must differ.");
        d=(dx*(z-p(2))-dz*(x-p(1)))/L;
end
crosses=double(abs(d)<radius);
end
