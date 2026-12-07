function tests=test_signal_quality_zone_reference
tests=functiontests(localfunctions);
end
function testAutoAndExplicit(t)
root=string(tempname);mkdir(root);guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
s300=fullfile(root,"sample300.mat");s400=fullfile(root,"sample400.mat");
wavefield_sample=struct("wavefield",struct("frequency_hz",300));save(s300,"wavefield_sample");
wavefield_sample.wavefield.frequency_hz=400;save(s400,"wavefield_sample");
J=table(["adaptive_req";"adaptive_req";"adaptive_req"],["completed";"completed";"completed"], ...
    [400;300;300],[s400;s300;s300],'VariableNames',["estimator","status","frequency_hz","sample_file"]);
writetable(J,fullfile(root,"summary.csv"));T=table([300;400],'VariableNames',"frequency_hz");
[s,hz]=basic_signal_quality_zone_reference(root,T,"");
verifyEqual(t,s,s300);verifyEqual(t,hz,300);
[s,hz]=basic_signal_quality_zone_reference(root,T,s400);
verifyEqual(t,s,s400);verifyEqual(t,hz,400);
end
function testRejectForeignSample(t)
root=string(tempname);mkdir(root);guard=onCleanup(@()rmdir(root,"s")); %#ok<NASGU>
J=table("adaptive_req","completed",300,fullfile(root,"known.mat"), ...
    'VariableNames',["estimator","status","frequency_hz","sample_file"]);
writetable(J,fullfile(root,"summary.csv"));T=table(300,'VariableNames',"frequency_hz");
try
    basic_signal_quality_zone_reference(root,T,fullfile(root,"foreign.mat"));
    error("test:NoError","Expected rejection");
catch e
    verifyTrue(t,contains(e.message,"does not match"));
end
end
