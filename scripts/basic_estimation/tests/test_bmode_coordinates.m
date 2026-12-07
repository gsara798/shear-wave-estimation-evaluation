function tests=test_bmode_coordinates
tests=functiontests(localfunctions);
end
function testLegacyNativeAxes(t)
[root,sample,raw,w]=fixture("verasonics_legacy");
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
IQData1=complex(ones(8,6,3));IQBmodeData=ones(8,6);dinf=struct("dx",.0004,"dz",.0002);
save(raw,"IQData1","IQBmodeData","dinf");
wavefield_sample=w;save(sample,"wavefield_sample");
[b,x,z,fmt]=basic_estimation_load_bmode(sample);
verifyEqual(t,b,IQBmodeData);verifyEqual(t,x,(0:5)*.4,"AbsTol",1e-12);
verifyEqual(t,z,(0:7)'*.2,"AbsTol",1e-12);verifyEqual(t,fmt,"verasonics_legacy");
end
function testLegacyMismatch(t)
[root,sample,raw,w]=fixture("verasonics_legacy");
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
IQData1=ones(8,6,3);IQBmodeData=ones(9,6);dinf=struct("dx",.0004,"dz",.0002);
save(raw,"IQData1","IQBmodeData","dinf");wavefield_sample=w;save(sample,"wavefield_sample");
try
    basic_estimation_load_bmode(sample);error("test:NoError","Expected mismatch");
catch e
    verifyTrue(t,contains(e.message,"dimensions differ"));
end
end
function testLegacyOutside(t)
[root,sample,raw,w]=fixture("verasonics_legacy");
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
IQData1=ones(8,6,3);IQBmodeData=ones(8,6);dinf=struct("dx",.0004,"dz",.0002);
save(raw,"IQData1","IQBmodeData","dinf");w.coordinates.z_m=[.002;.003];
wavefield_sample=w;save(sample,"wavefield_sample");
try
    basic_estimation_load_bmode(sample);error("test:NoError","Expected mismatch");
catch e
    verifyTrue(t,contains(e.message,"outside legacy"));
end
end
function testLabExplicitAxes(t)
[root,sample,raw,w]=fixture("verasonics_lab");
guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
IQBmodeData=ones(8,6);metadata=struct("map",struct("bmodeXmm",-1:.4:1,"bmodeZmm",(10:.2:11.4)'));
save(raw,"IQBmodeData","metadata");wavefield_sample=w;save(sample,"wavefield_sample");
[~,x,z]=basic_estimation_load_bmode(sample);
verifyEqual(t,x,metadata.map.bmodeXmm);verifyEqual(t,z,metadata.map.bmodeZmm);
end
function [root,sample,raw,w]=fixture(format)
root=string(tempname);mkdir(root);sample=fullfile(root,"sample.mat");raw=fullfile(root,"raw.mat");
w=struct("acquisition",struct("acquisition_format",format,"bmode_available",true, ...
    "bmode_variable","IQBmodeData","iq_variables","IQData1","x_origin_m",0,"z_origin_m",0), ...
    "provenance",struct("source_file",raw), ...
    "coordinates",struct("x_m",[0 .0008 .0016],"z_m",[.0004;.0008;.0012]));
end
