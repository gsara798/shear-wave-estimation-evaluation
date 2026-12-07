function I=basic_estimation_file_id(p)
d=dir(p);assert(isscalar(d)&&~d.isdir,"File missing: %s",p);
I=struct("path",string(p),"bytes",d.bytes,"datenum",d.datenum);
end
